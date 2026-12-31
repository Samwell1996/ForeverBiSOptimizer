local _, NS = ...
-- The stats that have a weight, and what an amount of them is worth to a profile.
local finite = NS.Util.finite
local Stats = {}
NS.Stats = Stats

-- Crit, hit, haste, dodge, parry, block and expertise are per percentage point.
Stats.list = {
    { key = "healing", label = "Healing" },
    { key = "spellDamage", label = "Spell damage" },
    { key = "arcaneDamage", label = "Arcane damage" },
    { key = "fireDamage", label = "Fire damage" },
    { key = "frostDamage", label = "Frost damage" },
    { key = "holyDamage", label = "Holy damage" },
    { key = "natureDamage", label = "Nature damage" },
    { key = "shadowDamage", label = "Shadow damage" },
    { key = "spellPiercing", label = "Spell piercing" },
    { key = "strength", label = "Strength" },
    { key = "agility", label = "Agility" },
    { key = "stamina", label = "Stamina" },
    { key = "intellect", label = "Intellect" },
    { key = "spirit", label = "Spirit" },
    { key = "mp5", label = "Mana per 5 sec" },
    { key = "attackPower", label = "Attack power" },
    { key = "rangedAttackPower", label = "Ranged attack power" },
    { key = "crit", label = "Crit %" },
    { key = "hit", label = "Hit %" },
    { key = "haste", label = "Haste %" },
    { key = "expertise", label = "Expertise %" },
    { key = "weaponDps", label = "Weapon DPS" },
    { key = "weaponDamage", label = "Weapon damage" },
    { key = "offhandDps", label = "Off hand DPS" },
    { key = "rangedDps", label = "Ranged DPS" },
    { key = "rangedDamage", label = "Ranged damage" },
    { key = "armor", label = "Armor" },
    { key = "defense", label = "Defense" },
    { key = "dodge", label = "Dodge %" },
    { key = "parry", label = "Parry %" },
    { key = "block", label = "Block %" },
    { key = "blockValue", label = "Block value" },
    { key = "effectDamage", label = "Effect DPS" },
}

-- Stats that only help some roles, and the weight they use. A profile without a role counts them all.
local FIGHTERS = { MELEE = true, TANK = true }
local SHOOTERS = { RANGED = true }
local SPELLS = { HEALER = true, CASTER = true }
local LIMITED = {
    spellCrit = { weight = "crit", roles = SPELLS },
    meleeCrit = { weight = "crit", roles = FIGHTERS },
    rangedCrit = { weight = "crit", roles = SHOOTERS },
    spellHit = { weight = "hit", roles = SPELLS },
    meleeHit = { weight = "hit", roles = FIGHTERS },
    rangedHit = { weight = "hit", roles = SHOOTERS },
    spellHaste = { weight = "haste", roles = SPELLS },
    meleeHaste = { weight = "haste", roles = FIGHTERS },
    rangedHaste = { weight = "haste", roles = SHOOTERS },
    -- Mana from a damage spell.
    casterMp5 = { weight = "mp5", roles = { CASTER = true } },
    -- Damage of item effects, by what sets them off.
    meleeEffect = { weight = "effectDamage", roles = FIGHTERS },
    rangedEffect = { weight = "effectDamage", roles = SHOOTERS },
    attackEffect = { weight = "effectDamage", roles = { MELEE = true, TANK = true, RANGED = true } },
    spellEffect = { weight = "effectDamage", roles = SPELLS },
}

local labels = {}
for _, stat in ipairs(Stats.list) do
    labels[stat.key] = stat.label
end

function Stats.label(key)
    local limit = LIMITED[key]
    return labels[limit and limit.weight or key] or key
end

-- The name of the weight that a stat uses for a role, or nil if it does not help it.
function Stats.weightOf(key, role)
    local limit = LIMITED[key]
    if not limit then return key end
    if not role or limit.roles[role] then return limit.weight end
end

function Stats.score(stats, profile)
    local total, weights, role = 0, profile.weights, profile.role
    for key, amount in pairs(stats or {}) do
        local weight = weights[Stats.weightOf(key, role) or ""]
        if finite(amount) and finite(weight) then total = total + amount * weight end
    end
    return total
end
