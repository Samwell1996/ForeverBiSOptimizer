local _, NS = ...
-- Reads stats from the lines of an English item tooltip. A line is a text, or the game's {leftText=}.
local TooltipParser = {}
NS.TooltipParser = TooltipParser

local BASE_STATS = {
    Intellect = "intellect",
    Spirit = "spirit",
    Stamina = "stamina",
    Strength = "strength",
    Agility = "agility",
    Armor = "armor",
}
local SCHOOLS = {
    Arcane = "arcaneDamage",
    Fire = "fireDamage",
    Frost = "frostDamage",
    Holy = "holyDamage",
    Nature = "natureDamage",
    Shadow = "shadowDamage",
}
-- Temporary, triggered and situational effects are not passive stats.
local IGNORED = {
    "^%s*Use:",
    "^%s*Chance on hit",
    "for %d[%d%.]* sec",
    "against ",
    "when fighting",
    " areas",
    "your pet",
    "[Cc]hance on ",
}
-- One number in the text, and the stat it is for.
local PATTERNS = {
    { "critical strike by ([%d%.]+)%%", "crit" },
    { "critical strike with spells by ([%d%.]+)%%", "spellCrit" },
    { "critical strike with melee attacks by ([%d%.]+)%%", "meleeCrit" },
    { "critical strike with ranged %a+ by ([%d%.]+)%%", "rangedCrit" },
    { "[Cc]hance to hit by ([%d%.]+)%%", "hit" },
    { "[Cc]hance to hit with spells by ([%d%.]+)%%", "spellHit" },
    { "[Cc]hance to hit with melee attacks by ([%d%.]+)%%", "meleeHit" },
    { "[Cc]hance to hit with ranged %a+ by ([%d%.]+)%%", "rangedHit" },
    { "[Hh]aste by ([%d%.]+)%%", "haste" },
    { "[Aa]ttack speed and casting speed by ([%d%.]+)%%", "haste" },
    { "[Aa]ttack and casting speed by ([%d%.]+)%%", "haste" },
    { "[Dd]odged or [Pp]arried by ([%d%.]+)%%", "expertise" },
    { "[Dd]odge an attack by ([%d%.]+)%%", "dodge" },
    { "[Pp]arry an attack by ([%d%.]+)%%", "parry" },
    { "[Bb]lock attacks with a shield by ([%d%.]+)%%", "block" },
    { "[Bb]lock value of your shield by (%d+)", "blockValue" },
    { "^%s*(%d+) Block%s*$", "blockValue" },
    { "^%s*(%d+) Armor", "armor" },
    { "[Rr]estores %+?(%d+) [Mm]ana per 5 sec", "mp5" },
    { "magical resistances of your spell targets by (%d+)", "spellPiercing" },
    { "%+(%d+) [Ss]pell [Pp]iercing", "spellPiercing" },
    { "[Ss]pell [Pp]iercing by (%d+)", "spellPiercing" },
    { "[Dd]efense %+(%d+)", "defense" },
    { "[Dd]efense by (%d+)", "defense" },
    { "%+(%d+) Ranged Attack Power", "rangedAttackPower" },
    { "[Ii]ncreases ranged attack power by (%d+)", "rangedAttackPower" },
    { "%+(%d+) Attack Power", "attackPower" },
    { "[Ii]ncreases attack power by (%d+)", "attackPower" },
}

-- Lines ---------------------------------------------------------------------------------------------------------------

-- The texts of the lines without colors and thousands separators. Lines the game keeps secret are left out.
function TooltipParser.texts(lines)
    local out = {}
    for _, line in ipairs(lines or {}) do
        local text = type(line) == "table" and line.leftText or line
        if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
            text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(",(%d%d%d)", "%1")
            out[#out + 1] = text
        end
    end
    return out
end

-- "Set Name" from "Set Name (1/8)", or nil.
function TooltipParser.setTitle(text) return text:match("^%s*(.-)%s*%(%d+/%d+%)%s*$") end

-- 2 and "Increases ..." from "(2) Set: Increases ...", or nil.
function TooltipParser.setBonus(text)
    local pieces, bonus = text:match("^%s*%((%d+)%)%s*[Ss]et%s*:%s*(.+)$")
    return tonumber(pieces), bonus
end

local function isIgnored(text)
    for _, pattern in ipairs(IGNORED) do
        if text:find(pattern) then return true end
    end
    return false
end

-- Stats ---------------------------------------------------------------------------------------------------------------

local function readBaseStat(text, add)
    local amount, stat = text:match("^%s*%+(%d+)%s+(%a+)%.?%s*$")
    if BASE_STATS[stat] then add(BASE_STATS[stat], amount) end
    stat, amount = text:match("^%a*:?%s*[Ii]ncreases (%a+) by (%d+)%.?%s*$")
    if BASE_STATS[stat] then add(BASE_STATS[stat], amount) end
end

local function readSpellPower(text, add)
    local both = text:match("[Dd]amage and healing done by magical spells and effects by up to (%d+)")
        or text:match("[Ss]pell damage and healing by up to (%d+)")
    if both then
        add("healing", both)
        add("spellDamage", both)
        return
    end
    local healing = text:match("[Hh]ealing done by up to (%d+)")
        or text:match("[Hh]ealing done by [%a ]*spells and effects by up to (%d+)")
    if healing then
        add("healing", healing)
        add("spellDamage", text:match("damage done by up to (%d+)"))
    end
end

local function readSchoolDamage(text, add)
    local school, amount = text:match("[Dd]amage done by (%a+) spells and effects by up to (%d+)")
    if SCHOOLS[school] then add(SCHOOLS[school], amount) end
    amount, school = text:match("%+(%d+) (%a+) Spell Damage")
    if SCHOOLS[school] then add(SCHOOLS[school], amount) end
end

local function readPatterns(text, add)
    for _, rule in ipairs(PATTERNS) do
        local amount = text:match(rule[1])
        if amount then add(rule[2], amount) end
    end
end

local READERS = { readBaseStat, readSpellPower, readSchoolDamage, readPatterns }

-- Returns the passive stats and the weapon DPS, or nil if no line was understood.
function TooltipParser.stats(lines)
    local stats, dps = {}, nil
    local function add(stat, amount)
        amount = tonumber(amount)
        if amount then stats[stat] = (stats[stat] or 0) + amount end
    end
    for _, text in ipairs(TooltipParser.texts(lines)) do
        -- Set bonuses are scored by the rules of the set, not per item.
        if TooltipParser.setTitle(text) or text:match("^%s*%(%d+%)%s*[Ss]et") then break end
        if not isIgnored(text) then
            dps = tonumber(text:match("%(([%d%.]+) damage per second%)")) or dps
            for _, read in ipairs(READERS) do
                read(text, add)
            end
        end
    end
    return (dps or not NS.Util.isEmpty(stats)) and stats or nil, dps
end
