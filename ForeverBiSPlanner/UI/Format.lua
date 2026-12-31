local _, NS = ...
-- How numbers, items and changes read.
local Enchants, ItemDatabase, Outfit, Scoring, Theme = NS.Enchants, NS.ItemDatabase, NS.Outfit, NS.Scoring, NS.Theme
local Format = {}
NS.Format = Format

Format.DOT = " · "
local WARN, BAD, GOOD = "|cffffb25e", "|cffff6b5e", "|cff6fdc6a"

function Format.warn(text) return WARN .. text .. "|r" end
function Format.good(text) return GOOD .. text .. "|r" end

function Format.points(n) return ("%.0f"):format(n or 0) end
function Format.change(n) return ("%+.0f"):format(n) end
-- Never rounds up: 100% is only for the best.
function Format.percent(n) return ("%d%%"):format(math.floor(n + 0.001)) end

-- "Stormrage - Boss" as "Stormrage · Boss".
function Format.source(source) return (source:gsub(" %- ", Format.DOT)) end

function Format.className(class)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class:sub(1, 1) .. class:sub(2):lower()
end

-- "Relic", or "Ranged" for classes that shoot or throw.
local HAS_RELIC = { DRUID = true, PALADIN = true, SHAMAN = true }
function Format.slotName(slot) return slot == "Relic" and not HAS_RELIC[NS.Context.class] and "Ranged" or slot end

function Format.talentGroup(group) return group == 1 and "Primary" or "Secondary" end

-- Items ---------------------------------------------------------------------------------------------------------------

-- The client's own name, so other languages see their translation.
function Format.itemName(item) return C_Item.GetItemNameByID and C_Item.GetItemNameByID(item.id) or item.name end

function Format.qualityColor(id)
    local known = ItemDatabase.get(id)
    local quality = known and known.quality or C_Item.GetItemQualityByID(id)
    if not quality and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return color and { color.r, color.g, color.b } or Theme.colors.white
end

-- Lighter, so that purple and blue names stay readable on the dark window.
function Format.nameColor(id) return Theme.mix(Format.qualityColor(id), Theme.colors.pureWhite, 0.35) end

-- "34 Healing · 14 Spirit"
function Format.statLine(profile, item, slot)
    local texts = {}
    for i, part in ipairs(Scoring.parts(item, profile, slot)) do
        texts[i] = part.text
    end
    return table.concat(texts, Format.DOT)
end

-- Where to get it, or that it is there already.
function Format.whereFrom(item, bags)
    if bags and bags[item.id] then return Format.good("In your bags") end
    return item.source and Format.source(item.source)
end

-- Enchants ------------------------------------------------------------------------------------------------------------

local function enchantText(enchant, points) return enchant.name .. " " .. Format.change(points) end

-- The enchant to put on an item: "Crusader +116 · Scarlet Spellbinder", or nil if none helps.
function Format.bestEnchant(profile, item, slot)
    local best, points = Enchants.best(profile, item, slot)
    return best and enchantText(best, points) .. Format.DOT .. Format.source(best.source)
end

-- What is on a worn item and what would be better, or nil if no enchant helps it. Also "best", "weaker" or "none".
-- gear has the enchants that are really on it.
function Format.wornEnchant(gear, slot)
    local item = gear.items[gear.plan[slot]]
    if not item then return nil end
    local worn, points = Outfit.enchant(gear, slot)
    local best, most = Enchants.best(gear.profile, item, slot)
    if not worn and not best then return nil end
    if worn and points >= most - 0.05 then return "Enchant: " .. Format.good(enchantText(worn, points)), "best" end
    local better = "best: " .. Format.bestEnchant(gear.profile, item, slot)
    if worn then return "Enchant: " .. enchantText(worn, points) .. Format.DOT .. Format.warn(better), "weaker" end
    return BAD .. "No enchant|r" .. Format.DOT .. Format.warn(better), "none"
end

-- Set bonuses ---------------------------------------------------------------------------------------------------------

local function bonusChange(change, verb, sign, color)
    if not change then return nil end
    local text = color .. verb .. " " .. table.concat(change, ", ") .. "-set"
    if change.points > 0.05 then text = text .. (" %s%.0f"):format(sign, change.points) end
    return text .. "|r" .. (change.open and " " .. Format.warn("(bonus has no points)") or "")
end

-- "Breaks 4, 5-set -26" for an item that changes which set bonuses are active, or nil.
function Format.setChange(change)
    local lost = bonusChange(change.lost, "Breaks", "-", BAD)
    local gained = bonusChange(change.gained, "Completes", "+", GOOD)
    return lost and gained and lost .. Format.DOT .. gained or lost or gained
end
