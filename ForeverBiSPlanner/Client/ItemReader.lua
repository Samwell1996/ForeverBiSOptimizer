local _, NS = ...
-- Items by link or ID: from the database, or from the game's tooltip if they are missing there or have random stats.
local ItemDatabase, LearnedSets, TooltipParser, Util = NS.ItemDatabase, NS.LearnedSets, NS.TooltipParser, NS.Util
local ItemReader = {}
NS.ItemReader = ItemReader

local EQUIP_SLOTS = {
    INVTYPE_HEAD = "Head",
    INVTYPE_NECK = "Neck",
    INVTYPE_SHOULDER = "Shoulders",
    INVTYPE_CLOAK = "Back",
    INVTYPE_CHEST = "Chest",
    INVTYPE_ROBE = "Chest",
    INVTYPE_WRIST = "Wrists",
    INVTYPE_HAND = "Hands",
    INVTYPE_WAIST = "Waist",
    INVTYPE_LEGS = "Legs",
    INVTYPE_FEET = "Feet",
    INVTYPE_FINGER = "Ring",
    INVTYPE_TRINKET = "Trinket",
    INVTYPE_WEAPON = "Main hand",
    INVTYPE_WEAPONMAINHAND = "Main hand",
    INVTYPE_2HWEAPON = "Main hand",
    INVTYPE_WEAPONOFFHAND = "Off hand",
    INVTYPE_HOLDABLE = "Off hand",
    INVTYPE_SHIELD = "Off hand",
    INVTYPE_RELIC = "Relic",
    INVTYPE_RANGED = "Relic",
    INVTYPE_RANGEDRIGHT = "Relic",
}
local ENGLISH = { enUS = true, enGB = true }
local SCANNER = "ForeverBiSPlannerScanTooltip"
-- Tooltip text can arrive late, so results are only reused briefly.
local KEEP_SECONDS = 5

-- The item ID in a number, a link or a text with only digits.
function ItemReader.id(value)
    if type(value) == "number" then return value end
    if type(value) ~= "string" then return nil end
    return tonumber(value:match("item:(%d+)") or value:match("^%s*(%d+)%s*$"))
end

-- The ID of the enchant in an item link, or nil.
function ItemReader.enchant(link)
    local id = tonumber(link:match("item:%d+:(%d+)"))
    return id ~= 0 and id or nil
end

-- The link of the same item without its enchant, whose stats are counted apart.
local function withoutEnchant(link) return (link:gsub("(item:%d+:)%d+", "%1")) end

function ItemReader.slotGroup(id)
    local known = ItemDatabase.get(id)
    if known then return known.slot end
    if not (C_Item and C_Item.GetItemInfoInstant) then return nil end
    return EQUIP_SLOTS[select(4, C_Item.GetItemInfoInstant(id))]
end

-- Asking the game -----------------------------------------------------------------------------------------------------

local function nameAndType(link)
    local name, equipType
    if C_Item and C_Item.GetItemInfo then
        local ok, found, _, _, _, _, _, _, _, foundType = pcall(C_Item.GetItemInfo, link)
        if ok then
            name, equipType = found, foundType
        end
    end
    if not name and GetItemInfo then
        name, equipType = GetItemInfo(link), select(9, GetItemInfo(link))
    end
    return name, equipType
end

local scanner
-- For clients without C_TooltipInfo: fills a hidden tooltip and reads its texts.
local function scanTooltip(link)
    scanner = scanner or CreateFrame("GameTooltip", SCANNER, UIParent, "GameTooltipTemplate")
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:ClearLines()
    local lines = {}
    if pcall(scanner.SetHyperlink, scanner, link) then
        for i = 1, scanner:NumLines() do
            local font = _G[SCANNER .. "TextLeft" .. i]
            if font then lines[#lines + 1] = font:GetText() end
        end
    end
    scanner:Hide()
    return #lines > 1 and lines or nil
end

local function tooltipLines(link)
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        return ok and data and data.lines or nil
    end
    return CreateFrame and scanTooltip(link)
end

-- Reading -------------------------------------------------------------------------------------------------------------

-- Fills in what only the lines of the tooltip tell.
local function readLines(item, lines, isKnown)
    local stats, dps = TooltipParser.stats(lines)
    item.stats, item.dps = stats or item.stats, dps or item.dps
    for _, text in ipairs(TooltipParser.texts(lines)) do
        if not isKnown and (text:find("^%s*Use:") or text:find("[Cc]hance on ")) then item.unknown = true end
        local group = text:match("Unique%-Equipped:%s*(.-)%s*%(%d+%)")
        if group then
            item.uniqueGroup = group
        elseif text == "Unique" or text == "Unique-Equipped" then
            item.unique = true
        end
    end
end

local function fromTooltip(id, known, lines, name, equipType)
    local item = known and Util.copy(known) or { id = id, name = "Item #" .. id, slot = EQUIP_SLOTS[equipType] }
    item.name = name or item.name
    if lines then readLines(item, lines, known ~= nil) end
    -- A loaded item without passive stats, such as a proc trinket, is worth its extra points only.
    if not item.stats and name and ENGLISH[GetLocale and GetLocale()] then item.stats = {} end
    if equipType == "INVTYPE_WEAPON" then item.oneHand = true end
    if equipType == "INVTYPE_SHIELD" then item.shield = true end
    if equipType == "INVTYPE_2HWEAPON" then item.twoHand = true end
    if not item.slot then return nil, "Item data not loaded or unsupported slot. Hover it in game and try again." end
    if not item.stats then
        return nil, "No supported stats found. Items missing from the database need an English client."
    end
    return item
end

-- Items whose tooltip was already read for its set.
local learned = {}

local function scan(value, lines)
    local id = ItemReader.id(value)
    if not id then return nil, "Enter an item ID or item link." end
    if ItemDatabase.cannotUse(id) then return nil, "Your class cannot use this item." end
    local known = ItemDatabase.get(id)
    -- The database is complete except for random suffixes. The tooltip is still read once for its set.
    local isComplete = known and not known.suffix
    if isComplete and (learned[id] or not lines and not C_TooltipInfo) then return known end
    local link = type(value) == "string" and value:find("item:", 1, true) and value or "item:" .. id
    if not isComplete and ItemReader.enchant(link) then
        link, lines = withoutEnchant(link), nil
    end
    lines = lines or tooltipLines(link)
    if lines then
        LearnedSets.learn(id, lines)
        learned[id] = learned[id] or #lines > 1
    end
    if isComplete then return known end
    return fromTooltip(id, known, lines, nameAndType(link))
end

local recent = {}

function ItemReader.clear() recent = {} end

-- An item from its ID or link, or nil and the reason. lines are those of its tooltip, if it is open.
function ItemReader.read(value, lines)
    local now, hit = GetTime(), recent[value]
    if hit and now - hit.time < KEEP_SECONDS then return hit.item end
    local item, reason = scan(value, lines)
    if item then recent[value] = { item = item, time = now } end
    return item, reason
end
