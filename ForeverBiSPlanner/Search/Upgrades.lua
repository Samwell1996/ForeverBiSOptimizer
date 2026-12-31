local _, NS = ...
-- What an item would change for the gear that is worn, set bonuses included. "gear" is described in Outfit.lua.
local Outfit, Ranking, Scoring, SetBonuses = NS.Outfit, NS.Ranking, NS.Scoring, NS.SetBonuses
local Slots, Suitability, Util = NS.Slots, NS.Suitability, NS.Util
local Upgrades = {}
NS.Upgrades = Upgrades

-- Items per rank group that are tried on.
local DEPTH = 40
local WORTH_IT = 0.05
local BETTER = 0.001
local OTHER_HAND = { ["Main hand"] = "Off hand", ["Off hand"] = "Main hand" }

-- Whoever holds a two-handed weapon needs both a one-handed one and an off hand instead. Returns the best other half for
-- an item, and its slot.
local function otherHalf(gear, slot, item)
    local other, held = OTHER_HAND[slot], gear.items[gear.plan["Main hand"]]
    if not other or not held or not held.twoHand or item.twoHand then return nil end
    for _, row in ipairs(Ranking.list(gear.profile, other == "Off hand" and other or "One-hand")) do
        if row.score <= WORTH_IT then return nil end
        if not Slots.clash(row.item, item) then return row.item, other end
    end
end

-- What Outfit.change says about putting an item on, and in "with" the other half that has to come with it. now is
-- Outfit.total(gear), if it is known already.
function Upgrades.evaluate(gear, slot, item, now)
    local half, otherSlot = otherHalf(gear, slot, item)
    local changes = { [slot] = item }
    if half then changes[otherSlot] = half end
    local result = Outfit.change(gear, changes, now)
    result.with = half
    return result
end

local function byGain(a, b)
    if (a.why == nil) ~= (b.why == nil) then return a.why == nil end
    if a.delta ~= b.delta then return a.delta > b.delta end
    return a.item.id < b.item.id
end

-- What would raise the total the most in a slot: {item=, score=, delta=, lost=, gained=, with=, why=} rows. After that
-- come the items that have a higher place than the one in the slot but would not help: they break a set, or are worn in
-- the other slot (why).
function Upgrades.list(gear, slot)
    local out, tried = {}, { [gear.plan[slot] or 0] = true }
    local now, own = Outfit.total(gear), gear.items[gear.plan[slot]]
    local ownScore = own and Scoring.rank(own, gear.profile, slot)

    local function isAhead(row)
        return ownScore ~= nil
            and row.score > ownScore + BETTER
            and (slot == "Off hand" or Slots.rankGroup(row.item) == Slots.rankGroup(own))
    end
    local function try(row)
        local item = row.item
        if tried[item.id] then return end
        tried[item.id] = true
        local result, ahead = Upgrades.evaluate(gear, slot, item, now), isAhead(row)
        if result.valid and (result.delta > WORTH_IT or ahead) then
            result.item, result.score = item, row.score
            out[#out + 1] = result
        elseif ahead and Util.contains(gear.plan, item.id) then
            out[#out + 1] = { item = item, score = row.score, delta = 0, why = result.invalid }
        end
    end

    -- A weaker piece can still win by completing a set.
    local wornSets = {}
    SetBonuses.each(function(name, set)
        if (now.counts[name] or 0) > 0 then wornSets[#wornSets + 1] = set end
    end)
    for _, group in ipairs(Slots.rankGroupsOf(slot)) do
        for i, row in ipairs(Ranking.list(gear.profile, group)) do
            local wanted = i <= DEPTH
            for _, set in ipairs(wornSets) do
                wanted = wanted or set.members[row.item.id]
            end
            if wanted then try(row) end
        end
    end
    table.sort(out, byGain)
    return out
end

-- The best change an item brings, and its slot. No change if it is worn already or cannot be compared.
function Upgrades.best(gear, item)
    for _, slot in ipairs(Slots.list) do
        if gear.plan[slot.name] == item.id then return nil, slot.name end
    end
    local best, bestSlot
    local now
    for _, slot in ipairs(Slots.list) do
        if Slots.fits(item, slot.name) and Suitability.check(gear, item, slot.name) then
            now = now or Outfit.total(gear)
            local result = Upgrades.evaluate(gear, slot.name, item, now)
            if result.valid and (not best or result.delta > best.delta) then
                best, bestSlot = result, slot.name
            end
        end
    end
    return best, bestSlot
end
