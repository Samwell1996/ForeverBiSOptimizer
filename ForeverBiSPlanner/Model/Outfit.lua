local _, NS = ...
-- The value of everything that is worn together: items, set bonuses and what is over a cap.
--
-- "gear" is a profile with something on: {profile=, plan={[slot]=item ID}, items={[item ID]=item}}, and every field of
-- the profile. With enchants={[slot]=enchant ID} only those count; without it every item has the best one, so that a new
-- item does not look bad for lacking an enchant.
local Caps, Enchants, ItemDatabase, Scoring, SetBonuses =
    NS.Caps, NS.Enchants, NS.ItemDatabase, NS.Scoring, NS.SetBonuses
local Slots, Util = NS.Slots, NS.Util
local Outfit = {}
NS.Outfit = Outfit

-- A set bonus or a minus below this many points is not mentioned.
local WORTH_A_WORD = 0.05
local WORTH_A_MINUS = 0.5

-- Items that are not given come from the database.
function Outfit.wear(profile, plan, items)
    items = items or {}
    return Util.inherit({
        profile = profile,
        plan = plan,
        items = setmetatable({}, { __index = function(_, id) return items[id] or ItemDatabase.get(id) end }),
    }, profile)
end

-- The enchant that counts for the item in a slot and its points, or nil and 0.
function Outfit.enchant(gear, slot)
    local item = gear.items[gear.plan[slot]]
    if not item then return nil, 0 end
    if gear.enchants then return Enchants.worn(gear.profile, item, slot, gear.enchants[slot]) end
    return Enchants.best(gear.profile, item, slot)
end

-- Total ---------------------------------------------------------------------------------------------------------------

local function isWeapon(item, slot) return (slot == "Main hand" or slot == "Off hand") and (item.dps or 0) > 0 end

local function addCapped(have, profile, stats)
    for _, stat in ipairs(Caps.stats) do
        have[stat] = have[stat] + Caps.amount(profile, stats, stat)
    end
end

local function addItem(out, gear, slot, item, seen, seenGroups)
    local value = Scoring.item(item, gear, slot)
    if value then
        out.raw = out.raw + value
    else
        out.unknown = out.unknown + 1
    end
    addCapped(out.have, gear, item.stats)
    local enchant, points = Outfit.enchant(gear, slot)
    if enchant then
        out.enchants = out.enchants + points
        addCapped(out.have, gear, enchant.stats)
    end
    if isWeapon(item, slot) then out.weapons = out.weapons + 1 end
    if item.unique and seen[item.id] then table.insert(out.invalid, "Duplicate unique item: " .. item.name) end
    if item.uniqueGroup then
        if seenGroups[item.uniqueGroup] then
            table.insert(out.invalid, "Unique-equipped conflict: " .. item.uniqueGroup)
        end
        seenGroups[item.uniqueGroup] = true
    end
    seen[item.id] = true
end

local function addItems(out, gear)
    local seen, seenGroups = {}, {}
    for slot, id in pairs(gear.plan) do
        local item = gear.items[id]
        if item and Slots.fits(item, slot) then
            addItem(out, gear, slot, item, seen, seenGroups)
        else
            table.insert(out.invalid, "Invalid item in " .. slot)
        end
    end
    local main = gear.items[gear.plan["Main hand"]]
    if main and main.twoHand and gear.plan["Off hand"] then
        table.insert(out.invalid, "Two-handed weapon conflicts with off hand")
    end
    return seen
end

-- A set piece counts once, even if the same item is worn twice.
local function countPieces(set, seen)
    local count = 0
    for id in pairs(seen) do
        if set.members[id] then count = count + 1 end
    end
    return count
end

local function addBonuses(out, gear, seen)
    SetBonuses.each(function(name, set)
        local count = countPieces(set, seen)
        out.counts[name] = count
        if count == 0 then return end
        for pieces, bonus in pairs(set.bonuses) do
            if count >= pieces then
                local points = SetBonuses.value(gear, name, pieces, bonus)
                out.bonus = out.bonus + points
                if not SetBonuses.userPoints(gear, name, pieces) then addCapped(out.have, gear, bonus.stats) end
                table.insert(out.active, {
                    set = name,
                    pieces = pieces,
                    points = points,
                    open = SetBonuses.needsPoints(gear, name, pieces, bonus),
                })
            end
        end
    end)
end

-- What is over a cap was counted with the items, and is taken off again.
local function takeOffExcess(out, gear)
    for _, stat in ipairs(Caps.stats) do
        local over, weight = Caps.beyond(gear, stat, out.have[stat], out.weapons == 2), gear.weights[stat]
        if over > 0 and Util.finite(weight) and weight > 0 then
            out.over[stat], out.loss[stat] = over, over * weight
            out.wasted = out.wasted + over * weight
        end
    end
end

-- {total=, raw=points of the items, bonus=points of the sets, enchants=points of the enchants, wasted=points over a cap,
--  counts={[set]=pieces}, active={{set=, pieces=, points=, open=needs points}}, have=, over= and loss={[stat]=},
--  unknown=items without stats, invalid={reasons why it cannot be worn}}
function Outfit.total(gear)
    local out = {
        raw = 0,
        bonus = 0,
        enchants = 0,
        wasted = 0,
        unknown = 0,
        weapons = 0,
        counts = {},
        active = {},
        invalid = {},
        have = { hit = 0, expertise = 0 },
        over = {},
        loss = {},
    }
    local seen = addItems(out, gear)
    addBonuses(out, gear, seen)
    takeOffExcess(out, gear)
    out.total = out.raw + out.bonus + out.enchants - out.wasted
    return out
end

-- Changes -------------------------------------------------------------------------------------------------------------

-- The bonuses that are active in one total and not in the other: {pieces..., points=, open=}, or nil.
local function missingBonuses(from, other)
    local has, out = {}, nil
    for _, bonus in ipairs(other.active) do
        has[bonus.set .. bonus.pieces] = true
    end
    for _, bonus in ipairs(from.active) do
        if not has[bonus.set .. bonus.pieces] and (bonus.open or math.abs(bonus.points) > WORTH_A_WORD) then
            out = out or { points = 0, open = false }
            table.insert(out, bonus.pieces)
            out.points, out.open = out.points + bonus.points, out.open or bonus.open
        end
    end
    if out then table.sort(out) end
    return out
end

-- What happens if items are put on, {[slot]=item}. now is Outfit.total(gear), if it is known already.
function Outfit.change(gear, changes, now)
    now = now or Outfit.total(gear)
    local plan, items = Util.copy(gear.plan), {}
    for slot, item in pairs(changes) do
        plan[slot], items[item.id] = item.id, item
    end
    if changes["Main hand"] and changes["Main hand"].twoHand then plan["Off hand"] = nil end
    local after = Outfit.total(Util.inherit({ plan = plan, items = Util.inherit(items, gear.items) }, gear))
    return {
        plan = plan,
        delta = after.total - now.total,
        bonusDelta = after.bonus - now.bonus,
        lost = missingBonuses(now, after),
        gained = missingBonuses(after, now),
        valid = #after.invalid == 0,
        invalid = after.invalid[1],
    }
end

local function excessLine(gear, stat, amount, lost, slot)
    return ("%s is over the cap: %.1f%%%s, and %g%% is enough. -%.0f points"):format(
        Caps.labels[stat],
        amount,
        slot and " with this item" or "",
        Caps.of(gear, stat),
        lost
    )
end

-- The points that are taken off, and one line for each stat over its cap. With a slot, only what the item in it adds to
-- the excess.
function Outfit.excess(gear, slot)
    local now, without, points, lines = Outfit.total(gear), nil, 0, {}
    if slot and now.wasted > 0 then
        local rest = Util.copy(gear.plan)
        rest[slot] = nil
        without = Outfit.total(Util.inherit({ plan = rest }, gear))
    end
    for _, stat in ipairs(Caps.stats) do
        local lost = (now.loss[stat] or 0) - (without and without.loss[stat] or 0)
        if lost >= WORTH_A_MINUS then
            points = points + lost
            table.insert(lines, excessLine(gear, stat, now.have[stat], lost, slot))
        end
    end
    return points, lines
end
