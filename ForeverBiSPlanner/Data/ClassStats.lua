local _, NS = ...
-- The stats that each class can use, for the Weights page.
local CASTER = { "spellDamage", "spellPiercing", "intellect", "spirit", "stamina", "mp5", "crit", "hit", "haste" }
local HEALER = { "healing" }
local MELEE = {
    "strength",
    "agility",
    "attackPower",
    "crit",
    "hit",
    "haste",
    "expertise",
    "weaponDps",
    "weaponDamage",
    "stamina",
}
local OFF_HAND = { "offhandDps" }
local TANK = { "armor", "defense", "dodge" }
local SHIELD = { "parry", "block", "blockValue" }
local HUNTER = {
    "agility",
    "intellect",
    "spirit",
    "stamina",
    "mp5",
    "attackPower",
    "rangedAttackPower",
    "crit",
    "hit",
    "haste",
    "rangedDps",
    "rangedDamage",
    "strength",
    "weaponDps",
}
local EVERYONE = { "effectDamage" }

local USED = {
    WARRIOR = { MELEE, OFF_HAND, TANK, SHIELD },
    PALADIN = { HEALER, CASTER, { "holyDamage" }, MELEE, TANK, SHIELD },
    HUNTER = { HUNTER },
    ROGUE = { MELEE, OFF_HAND },
    PRIEST = { HEALER, CASTER, { "shadowDamage", "holyDamage" } },
    SHAMAN = { HEALER, CASTER, { "natureDamage", "fireDamage", "frostDamage" }, MELEE, { "armor" } },
    MAGE = { CASTER, { "arcaneDamage", "fireDamage", "frostDamage" } },
    WARLOCK = { CASTER, { "shadowDamage", "fireDamage" } },
    DRUID = { HEALER, CASTER, { "arcaneDamage", "natureDamage" }, MELEE, TANK },
}

-- The rows of Stats.list that a class can use.
function NS.Stats.usedBy(class)
    local used = {}
    for _, group in ipairs({ EVERYONE, unpack(USED[class]) }) do
        for _, key in ipairs(group) do
            used[key] = true
        end
    end
    local out = {}
    for _, stat in ipairs(NS.Stats.list) do
        if used[stat.key] then out[#out + 1] = stat end
    end
    return out
end
