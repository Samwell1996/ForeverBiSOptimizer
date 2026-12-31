local _, NS = ...
-- Every enchant of the game, read from EnchantData.lua. One ID can stand for several enchants, on different slots.
local ItemDatabase = NS.ItemDatabase
local EnchantDatabase = {}
NS.EnchantDatabase = EnchantDatabase

local FIELD = "([^\t]*)"
local ROW = "^" .. FIELD .. ("\t" .. FIELD):rep(6) .. "$"

local bySlot, byID
local function load()
    bySlot, byID = {}, {}
    for line in NS.enchantData:gmatch("[^\n]+") do
        local id, name, slots, damage, stats, effect, source = line:match(ROW)
        local enchant = {
            id = tonumber(id),
            name = name,
            damage = tonumber(damage),
            stats = ItemDatabase.readNumbers(stats) or {},
            effect = ItemDatabase.readNumbers(effect),
            source = source ~= "" and source or nil,
        }
        for slot in slots:gmatch("[^,]+") do
            bySlot[slot], byID[enchant.id] = bySlot[slot] or {}, byID[enchant.id] or {}
            table.insert(bySlot[slot], enchant)
            byID[enchant.id][slot] = enchant
        end
    end
    for line in NS.enchantDps:gmatch("[^\n]+") do
        local id, dps = line:match("^(%d+)\t(.*)$")
        for _, enchant in pairs(byID[tonumber(id)]) do
            enchant.sim = ItemDatabase.readNumbers(dps) or {}
        end
    end
    NS.enchantData, NS.enchantDps = nil, nil
end

-- The enchants for a slot, or for a kind of weapon: "Weapon", "Two-hand", "Shield", "Held" or "Ranged".
function EnchantDatabase.list(slot)
    if not bySlot then load() end
    return bySlot[slot] or {}
end

function EnchantDatabase.get(id, slot)
    if not byID then load() end
    return byID[id] and byID[id][slot]
end
