local _, NS = ...
-- What an item is worth to a profile, in points.
local Caps, Stats = NS.Caps, NS.Stats
local Scoring = {}
NS.Scoring = Scoring

-- Weapons -------------------------------------------------------------------------------------------------------------

local DPS_WEIGHT = { ["Main hand"] = "weaponDps", ["Off hand"] = "offhandDps", Relic = "rangedDps" }
-- Abilities hit with the whole weapon, so the damage of one swing or shot matters besides the damage per second.
local DAMAGE_WEIGHT = { ["Main hand"] = "weaponDamage", Relic = "rangedDamage" }

-- What the kind of a weapon means to the abilities of the specialization, see Specs.lua.
local function weaponKindScore(item, kinds, slot)
    if slot == "Main hand" then
        return (kinds[item.twoHand and "two" or "one"] or 0)
            + (item.dagger and kinds.dagger or 0)
            + (item.sword and kinds.sword or 0)
            + (item.blunt and kinds.blunt or 0)
            + (item.staff and kinds.staff or 0)
    end
    return slot == "Off hand" and item.dagger and kinds.offDagger or 0
end

-- What a weapon is worth, not counting its stats and effect.
local function weaponScore(item, profile, slot)
    if not item.dps then return 0 end
    slot = slot or item.slot
    local weights = profile.weights
    local score = item.dps * (weights[DPS_WEIGHT[slot] or "weaponDps"] or 0)
    if item.speed and DAMAGE_WEIGHT[slot] then
        score = score + item.dps * item.speed * (weights[DAMAGE_WEIGHT[slot]] or 0)
    end
    return profile.weapon and score + weaponKindScore(item, profile.weapon, slot) or score
end

-- Effects -------------------------------------------------------------------------------------------------------------

-- The DPS that the simulator measured for an item's effect with this specialization, or nil if it did not run one. In
-- the off hand a weapon hits less often, and so does its effect.
function Scoring.simulatedDps(item, profile, slot)
    if not profile.sim then return nil end
    if item.sim then return slot == "Off hand" and item.sim[profile.sim .. "Off"] or item.sim[profile.sim] or 0 end
    return item.slot == "Trinket" and not item.unknown and 0 or nil
end

-- What an effect is worth without a number from the user. Only tanks are struck in a fight.
function Scoring.calculatedEffect(item, profile, slot)
    local dps = Scoring.simulatedDps(item, profile, slot)
    if dps then return dps * (profile.weights.effectDamage or 0) end
    if item.struck and profile.role and profile.role ~= "TANK" then return 0 end
    return Stats.score(item.effect, profile)
end

-- The user's number for an effect replaces the calculated one.
function Scoring.effect(item, profile, slot)
    return profile.adjustments[item.id] or Scoring.calculatedEffect(item, profile, slot)
end

-- Nobody could turn the effect into a number, neither the database nor the simulator.
function Scoring.isUnvalued(item, profile) return item.unknown and not Scoring.simulatedDps(item, profile) or false end

-- The effect counts nothing until the user gives it points.
function Scoring.needsPoints(item, profile)
    return Scoring.isUnvalued(item, profile) and not profile.adjustments[item.id]
end

-- Items ---------------------------------------------------------------------------------------------------------------

-- A fit to the four Arcane weapon/trinket combinations in the 180-second, unenchanted raid comparison.
-- The full simulations put Soulrip about 0.25 DPS ahead of Key and Analyzer about 0.04 DPS ahead of Seal, averaged
-- over the other slot. These residuals correct the stat-weight estimates, independently of the items' own proc scores.
local ARCANE_RAID_DPS = { [228166] = -0.9, [18468] = -1.72 }

local function raidCalibration(item, profile)
    local dps = profile.sim == "MAGE1" and ARCANE_RAID_DPS[item.id]
    if not dps or next(profile.adjustments) then return 0 end
    local defaults = NS.specs.MAGE[1].weights
    for stat, weight in pairs(profile.weights) do
        if weight ~= (defaults[stat] or 0) then return 0 end
    end
    for stat, weight in pairs(defaults) do
        if profile.weights[stat] ~= weight then return 0 end
    end
    return dps * profile.weights.effectDamage
end

-- What an item adds to the total, or nil if its stats are unknown.
function Scoring.item(item, profile, slot)
    if not item or not item.stats then return nil end
    return Stats.score(item.stats, profile) + Scoring.effect(item, profile, slot) + weaponScore(item, profile, slot)
        + raidCalibration(item, profile)
end

-- What an item is worth when it is ranked among others: points for a stat with a cap count less, see Specs.lua.
function Scoring.rank(item, profile, slot)
    local score = Scoring.item(item, profile, slot)
    if not score or not profile.rankPrice then return score end
    for stat, price in pairs(profile.rankPrice) do
        score = score - Caps.amount(profile, item.stats, stat) * (profile.weights[stat] or 0) * (1 - price)
    end
    return score
end

local WORTH_A_WORD = 0.05

-- "Effect 23 DPS" or "Effect worth 12 (yours)".
local function effectText(item, profile, slot, points)
    local own = profile.adjustments[item.id]
    local dps = not own and Scoring.simulatedDps(item, profile, slot)
    if dps then return ("Effect %.0f DPS"):format(dps) end
    return (own and "Effect worth %.0f (yours)" or "Effect worth %.0f"):format(points)
end

local function weaponText(item)
    if item.speed then return ("%.4g DPS, speed %.1f"):format(item.dps, item.speed) end
    return ("%.4g DPS"):format(item.dps or 0)
end

-- What an item's score is made of, largest first: {text=, points=} rows. Stats read as on the item.
function Scoring.parts(item, profile, slot)
    local out, rest = {}, Scoring.rank(item, profile, slot)
    local function add(text, points)
        rest = rest - points
        if math.abs(points) >= WORTH_A_WORD then out[#out + 1] = { text = text, points = points } end
    end
    for key, amount in pairs(item.stats) do
        local name, percent = Stats.label(key):gsub(" %%$", "")
        local alone = { slot = item.slot, stats = { [key] = amount } }
        add(("%.4g%s %s"):format(amount, percent > 0 and "%" or "", name), Scoring.rank(alone, profile))
    end
    local effect = Scoring.effect(item, profile, slot)
    add(effectText(item, profile, slot, effect), effect)
    add("3-minute raid sim adjustment", raidCalibration(item, profile))
    add(weaponText(item), rest)
    table.sort(out, function(a, b)
        if a.points ~= b.points then return a.points > b.points end
        return a.text < b.text
    end)
    return out
end
