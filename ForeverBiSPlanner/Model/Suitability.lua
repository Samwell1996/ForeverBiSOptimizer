local _, NS = ...
-- Whether an item suits a profile at all, however many points it has. Every rule returns the reason if it does not.
local Context = NS.Context
local Suitability = {}
NS.Suitability = Suitability

local MAIN_STATS = { "strength", "agility", "intellect" }
local SHIELD_TANKS = { WARRIOR = true, PALADIN = true }

local function hunterWeapon(profile, item)
    if profile.role == "RANGED" and item.thrown then return "You cannot shoot with it" end
end

local function daggersOnly(profile, item)
    local needed = profile.weapon and profile.weapon.onlyDaggers
    local meleeWeapon = (item.dps or 0) > 0 and item.slot ~= "Relic"
    if needed and meleeWeapon and not item.dagger then return "You need daggers for Mutilate" end
end

-- Spell power instead of what a fighter can use: a healer's sword is no hunter's weapon.
local function isSpellPowerItem(stats, uses)
    if uses.healing or uses.spellDamage then return false end
    local forFighters = math.max(
        uses.strength and stats.strength or 0,
        uses.agility and stats.agility or 0,
        (stats.attackPower or 0) / 2
    )
    return math.max(stats.healing or 0, stats.spellDamage or 0) > forFighters
end

-- The main stat that makes most of an item although it is worth nothing to the profile: a ring with more strength than
-- agility goes to those who use strength, however good its hit is for a hunter.
local function foreignMainStat(stats, uses)
    local spells = uses.spellDamage or uses.healing
    local foreign, useful = nil, 0
    for _, stat in ipairs(MAIN_STATS) do
        local amount = stats[stat] or 0
        if uses[stat] or stat == "intellect" and spells then
            useful = math.max(useful, amount)
        elseif amount > 0 and (not foreign or amount > stats[foreign]) then
            foreign = stat
        end
    end
    local hasMainStat = uses.strength or uses.agility or uses.intellect
    if hasMainStat and foreign and stats[foreign] > useful then return foreign end
end

-- Which of the stats that matter here have a weight.
local function usedStats(weights)
    local uses = {}
    for _, stat in ipairs({ "strength", "agility", "intellect", "healing", "spellDamage" }) do
        uses[stat] = (weights[stat] or 0) > 0
    end
    return uses
end

-- Items of the class itself and ranged weapons are fine.
local function madeForOthers(profile, item)
    if not profile.weights or not item.stats or item.classes or item.slot == "Relic" then return nil end
    local uses = usedStats(profile.weights)
    local others = isSpellPowerItem(item.stats, uses) and "spell power" or foreignMainStat(item.stats, uses)
    if others then return "Made for " .. others .. " users" end
end

-- Tanks that can use a shield need one: no two-handed weapon, and nothing else in the off hand.
local function tankShield(profile, item, slot, class)
    if profile.role ~= "TANK" or not SHIELD_TANKS[class or ""] then return nil end
    if item.twoHand or (slot or item.slot) == "Off hand" and not item.shield then return "Tanks need a shield" end
end

local RULES = { hunterWeapon, daggersOnly, madeForOthers, tankShield }

-- true, or false and the reason. The class is the shown one by default.
function Suitability.check(profile, item, slot, class)
    for _, rule in ipairs(RULES) do
        local reason = rule(profile, item, slot, class or Context.class)
        if reason then return false, reason end
    end
    return true
end
