local _, NS = ...
-- The built-in item database: every item of the live game. It is read from ItemData.lua when it is first needed.
local Classes, Context, Slots = NS.Classes, NS.Context, NS.Slots
local ItemDatabase = {}
NS.ItemDatabase = ItemDatabase

-- Reading -------------------------------------------------------------------------------------------------------------

local COLUMNS = 15
local FIELD = "([^\t]*)"
local ROW = "^" .. FIELD .. ("\t" .. FIELD):rep(COLUMNS - 1) .. "$"
local OFF_HAND_WEAPONS = { W2 = true, W3 = true, W9 = true }
local DAGGER, SHIELD, THROWN, SWORD = "W2", "W7", "R4", "W9"
local STAFF = "W8"
local BLUNT = { W4 = true, W8 = true }
-- Bows, crossbows and guns.
local TAKES_SCOPE = { R1 = true, R2 = true, R3 = true }

-- "agility=5,hit=1" as a table, or nil for an empty text.
function ItemDatabase.readNumbers(text)
    if text == "" then return nil end
    local out = {}
    for key, n in text:gmatch("(%w+)=([%-%d%.]+)") do
        out[key] = tonumber(n)
    end
    return out
end

local function filled(text) return text ~= "" and text or nil end

local function readClasses(text)
    if text == "" then return nil end
    local out = {}
    for class in text:gmatch("%d+") do
        out[tonumber(class)] = true
    end
    return out
end

local function readItem(line)
    local id, name, quality, slot, kind, flags, level, classes, group, dps, stats, effect, source, note, speed =
        line:match(ROW)
    local function flag(letter) return flags:find(letter, 1, true) and true or nil end
    local twoHand = flag("2")
    return {
        id = tonumber(id),
        name = name,
        quality = tonumber(quality),
        slot = slot,
        level = tonumber(level),
        mask = Classes.wieldMask(kind, twoHand),
        classes = readClasses(classes),
        side = flag("a") and "a" or flag("h") and "h" or nil,
        source = filled(source),
        note = filled(note),
        unique = flag("u"),
        uniqueGroup = filled(group),
        -- Weapons.
        oneHand = flag("1"),
        twoHand = twoHand,
        needsDualWield = slot == "Off hand" and OFF_HAND_WEAPONS[kind],
        dagger = kind == DAGGER or nil,
        shield = kind == SHIELD or nil,
        thrown = kind == THROWN or nil,
        sword = kind == SWORD or nil,
        blunt = BLUNT[kind],
        staff = kind == STAFF or nil,
        takesScope = TAKES_SCOPE[kind],
        dps = tonumber(dps),
        speed = tonumber(speed),
        -- What it gives. "struck" effects need an attacker, and "unknown" ones have no number.
        stats = ItemDatabase.readNumbers(stats) or {},
        effect = ItemDatabase.readNumbers(effect),
        struck = flag("t"),
        unknown = flag("?") or false,
        suffix = flag("s") or false,
    }
end

local all, byName
local function load()
    all = {}
    for line in NS.itemData:gmatch("[^\n]+") do
        local item = readItem(line)
        all[item.id] = item
    end
    for line in NS.effectDps:gmatch("[^\n]+") do
        local id, dps = line:match("^(%d+)\t(.*)$")
        local item = all[tonumber(id)]
        if item then item.sim = ItemDatabase.readNumbers(dps) or {} end
    end
    -- The text is no longer needed.
    NS.itemData, NS.effectDps = nil, nil
end

-- Every item by its ID.
function ItemDatabase.all()
    if not all then load() end
    return all
end

-- Asking --------------------------------------------------------------------------------------------------------------

-- Any item of the game, whoever can use it.
function ItemDatabase.any(id) return ItemDatabase.all()[id] end

-- An item that the class can use, or nil.
function ItemDatabase.get(id)
    local item = Context.class and ItemDatabase.any(id)
    return item and Classes.canUse(Context.class, item) and item or nil
end

-- An item that the class cannot use, or nil.
function ItemDatabase.cannotUse(id)
    local item = Context.class and ItemDatabase.any(id)
    return item and not Classes.canUse(Context.class, item) and item or nil
end

-- Items without a known source, or of the other faction, are scored but not recommended.
function ItemDatabase.offered(item)
    return item.source ~= nil and (not item.side or not Context.side or item.side == Context.side)
end

local pools, poolsFor = {}, nil
-- Every recommended item that fits a slot and that the character can equip at this level.
function ItemDatabase.pool(slot)
    if not Context.class then return {} end
    local wearer = table.concat({ Context.class, Context.side or "", Context.level }, ":")
    if poolsFor ~= wearer then
        pools, poolsFor = { usable = {} }, wearer
        for _, item in pairs(ItemDatabase.all()) do
            if item.level <= Context.level and ItemDatabase.offered(item) and Classes.canUse(Context.class, item) then
                table.insert(pools.usable, item)
            end
        end
    end
    if not pools[slot] then
        local pool = {}
        for _, item in ipairs(pools.usable) do
            if Slots.fits(item, slot) then pool[#pool + 1] = item end
        end
        pools[slot] = pool
    end
    return pools[slot]
end

-- Items whose name contains the text, for any slot: {item=, at=position of the text} rows.
function ItemDatabase.search(text)
    local out = {}
    if not Context.class then return out end
    if not byName then
        byName = {}
        for id, item in pairs(ItemDatabase.all()) do
            byName[id] = item.name:lower()
        end
    end
    text = text:lower()
    for id, name in pairs(byName) do
        local at = name:find(text, 1, true)
        if at and ItemDatabase.get(id) then out[#out + 1] = { item = all[id], at = at } end
    end
    return out
end
