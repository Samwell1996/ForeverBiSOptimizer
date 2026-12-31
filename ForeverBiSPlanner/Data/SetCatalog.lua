local _, NS = ...
-- The built-in item sets, by name:
--   {tier=, class= or classes=, side=, order=, members={[item ID]=true}, bonuses={[pieces]=bonus},
--    shown={[role]={[slot]=item ID}}}
-- A bonus is {label=, stats=, effect=average stats of an effect set off by chance, sim={[specialization]=DPS}}.
-- The sets themselves are in TierSets.lua and PvpSets.lua.
local parseStats = NS.TooltipParser.stats
local SetCatalog = { byName = {} }
NS.SetCatalog = SetCatalog

local PIECES = {
    T1 = { "Head", "Shoulders", "Chest", "Hands", "Legs", "Feet" },
    other = { "Head", "Shoulders", "Chest", "Wrists", "Hands", "Waist", "Legs", "Feet" },
}
-- Average value of bonuses that are set off by chance, by part of their text. Rates are from wowsims/forever (MIT); a
-- chance per cast or hit assumes one every 2 seconds, as in the item database.
local AVERAGE = {
    ["5% chance to energize you for 200 mana"] = { mp5 = 25 },
    -- Once per minute.
    ["Chance on spellcast to restore 200 Mana"] = { mp5 = 16.7 },
    ["up to 65 for 10 sec"] = { healing = 10.8, spellDamage = 10.8 },
}

local function averageEffect(label)
    for part, stats in pairs(AVERAGE) do
        if label:find(part, 1, true) then return stats end
    end
end

-- What the simulator measured for bonuses that are no plain stats: [set][pieces][specialization] = DPS.
local measured = {}
for name, pieces, dps in NS.setDps:gmatch("([^\t\n]+)\t(%d+)\t([^\n]*)") do
    measured[name] = measured[name] or {}
    measured[name][tonumber(pieces)] = NS.ItemDatabase.readNumbers(dps) or {}
end
NS.setDps = nil

local function readBonus(name, threshold, lines)
    local label, stats = table.concat(lines, "\n"), parseStats(lines)
    local plain = not NS.Util.isEmpty(stats)
    return {
        label = label,
        stats = stats,
        effect = averageEffect(label),
        sim = not plain and measured[name] and measured[name][threshold] or nil,
    }
end

local count = 0
-- set: the fields above, with members as a list of item IDs and bonuses as {[pieces]={lines of text}}.
function SetCatalog.add(name, set)
    count = count + 1
    set.order = count
    local members, bonuses = {}, {}
    for _, id in ipairs(set.members) do
        members[id] = true
    end
    for threshold, lines in pairs(set.bonuses) do
        bonuses[threshold] = readBonus(name, threshold, lines)
    end
    set.members, set.bonuses = members, bonuses
    SetCatalog.byName[name] = set
end

-- The pieces to show for each role, listed in the order of PIECES, as slots.
function SetCatalog.bySlot(tier, shown)
    local out = {}
    for role, ids in pairs(shown) do
        out[role] = {}
        for i, id in ipairs(ids) do
            out[role][(PIECES[tier] or PIECES.other)[i]] = id
        end
    end
    return out
end
