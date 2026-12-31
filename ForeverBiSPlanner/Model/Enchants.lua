local _, NS = ...
-- What enchants are worth to a profile, and the best one for an item.
local EnchantDatabase, Slots, Stats = NS.EnchantDatabase, NS.Slots, NS.Stats
local Enchants = {}
NS.Enchants = Enchants

-- An enchant that adds damage to a weapon counts with the usual speed of such weapons.
local SPEED = { ["Two-hand"] = 3.5, Weapon = 2.6, Ranged = 2.9 }
local DPS_WEIGHT = { ["Off hand"] = "offhandDps", Relic = "rangedDps" }
local DAMAGE_WEIGHT = { ["Main hand"] = "weaponDamage", Relic = "rangedDamage" }
local WORTH_IT = 0.05

-- What an item is to an enchanter: its slot, or for the hands what is held. nil if nothing goes on it.
function Enchants.kindOf(item, slot)
    if slot == "Relic" then return item.takesScope and "Ranged" or nil end
    if slot ~= "Main hand" and slot ~= "Off hand" then return not Slots.isPair(Slots.group(slot)) and slot or nil end
    if item.shield then return "Shield" end
    if (item.dps or 0) == 0 and slot == "Off hand" then return "Held" end
    return item.twoHand and "Two-hand" or "Weapon"
end

-- Two-handed weapons also take what goes on every weapon.
local function find(id, kind)
    return EnchantDatabase.get(id, kind) or kind == "Two-hand" and EnchantDatabase.get(id, "Weapon") or nil
end

local function effectPoints(enchant, profile, slot)
    if not (profile.sim and enchant.sim) then return Stats.score(enchant.effect, profile) end
    local inOffHand = slot == "Off hand" and enchant.sim[profile.sim .. "Off"]
    return (inOffHand or enchant.sim[profile.sim] or 0) * (profile.weights.effectDamage or 0)
end

function Enchants.points(enchant, profile, kind, slot)
    local points, weights = Stats.score(enchant.stats, profile) + effectPoints(enchant, profile, slot), profile.weights
    if enchant.damage and SPEED[kind] then
        points = points
            + enchant.damage / SPEED[kind] * (weights[DPS_WEIGHT[slot] or "weaponDps"] or 0)
            + enchant.damage * (weights[DAMAGE_WEIGHT[slot] or ""] or 0)
    end
    return points
end

local bestOf = NS.Cache.perProfile()

local function findBest(profile, kind, slot)
    local best = { points = 0 }
    for _, list in ipairs({ kind, kind == "Two-hand" and "Weapon" or nil }) do
        for _, enchant in ipairs(EnchantDatabase.list(list)) do
            local points = enchant.source and Enchants.points(enchant, profile, kind, slot) or 0
            if points > math.max(best.points, WORTH_IT) then best = { enchant = enchant, points = points } end
        end
    end
    return best
end

-- The best enchant for an item in a slot and its points, or nil and 0.
function Enchants.best(profile, item, slot)
    local kind = Enchants.kindOf(item, slot)
    if not kind then return nil, 0 end
    local known, key = bestOf(profile), kind .. slot
    known[key] = known[key] or findBest(profile, kind, slot)
    return known[key].enchant, known[key].points
end

-- The enchant with this ID on an item, and its points. An unknown one counts nothing.
function Enchants.worn(profile, item, slot, id)
    local kind = Enchants.kindOf(item, slot)
    if not id or not kind then return nil, 0 end
    local enchant = find(id, kind)
    if not enchant then return { id = id, name = "Unknown enchant", stats = {} }, 0 end
    return enchant, Enchants.points(enchant, profile, kind, slot)
end

-- How much more the best enchant of a two-handed weapon brings than those of a one-handed one and an off hand. Either
-- can be nil.
function Enchants.twoHandedLead(profile, main, off)
    local function points(item, slot) return item and select(2, Enchants.best(profile, item, slot)) or 0 end
    return points({ twoHand = true, dps = 1 }, "Main hand") - points(main, "Main hand") - points(off, "Off hand")
end
