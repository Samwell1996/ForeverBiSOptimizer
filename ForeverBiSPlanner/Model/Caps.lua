local _, NS = ...
-- Hit and expertise stop helping once nothing misses. All numbers are percent from gear against a raid boss (level 63),
-- from wowsims/forever.
local Stats = NS.Stats
local Caps = {}
NS.Caps = Caps

Caps.stats = { "hit", "expertise" }
Caps.labels = { hit = "Hit", expertise = "Expertise" }

-- The stats of items that add to a capped one.
local SOURCES = { hit = { "hit", "meleeHit", "rangedHit", "spellHit" }, expertise = { "expertise" } }
-- For profiles whose specialization has no caps of its own in Specs.lua.
local BY_ROLE = {
    RANGED = { hit = 8 },
    MELEE = { hit = 8, expertise = 6.5 },
    TANK = { hit = 8, expertise = 14 },
    CASTER = { hit = 17 },
    HEALER = { hit = 17 },
}
-- With two weapons hit goes on helping the automatic attacks for another 19%; that counts half.
local TWO_WEAPONS = 19
local TWO_WEAPONS_SHARE = 0.5
local CASTS = { CASTER = true, HEALER = true }

function Caps.of(profile, stat)
    if profile.caps and profile.caps[stat] then return profile.caps[stat] end
    return profile.role and BY_ROLE[profile.role][stat]
end

-- The amount after which more of a stat never helps.
function Caps.limit(profile, stat, dualWield)
    return (Caps.of(profile, stat) or math.huge) + (stat == "hit" and dualWield and TWO_WEAPONS or 0)
end

-- How much of the amount from gear does nothing.
function Caps.beyond(profile, stat, amount, twoWeapons)
    local cap = Caps.of(profile, stat)
    if not cap or amount <= cap then return 0 end
    local over = amount - cap
    if stat == "hit" and twoWeapons and not CASTS[profile.role] then
        return math.max(0, over - TWO_WEAPONS) + math.min(over, TWO_WEAPONS) * TWO_WEAPONS_SHARE
    end
    return over
end

-- How much of a capped stat the stats of an item or bonus give to the profile.
function Caps.amount(profile, stats, stat)
    local total = 0
    for _, key in ipairs(SOURCES[stat]) do
        if stats and stats[key] and Stats.weightOf(key, profile.role) then total = total + stats[key] end
    end
    return total
end
