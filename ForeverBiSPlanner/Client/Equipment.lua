local _, NS = ...
-- What the character wears and carries.
local ItemDatabase, ItemReader, Outfit, Slots, Util = NS.ItemDatabase, NS.ItemReader, NS.Outfit, NS.Slots, NS.Util
local Equipment = {}
NS.Equipment = Equipment

-- Item data can arrive late, so the answer is only reused briefly.
local KEEP_SECONDS = 5
local LAST_BAG = 4

local worn

function Equipment.forget() worn = nil end

-- Whether the last answer lacked items that the game had not loaded yet.
function Equipment.isIncomplete() return worn ~= nil and worn.missing > 0 end

-- {plan={[slot]=item ID}, items={[item ID]=item}, enchants={[slot]=enchant ID}, missing=items that could not be read}
function Equipment.worn()
    if worn and GetTime() - worn.time < KEEP_SECONDS then return worn end
    worn = { items = {}, plan = {}, enchants = {}, missing = 0, time = GetTime() }
    for _, slot in ipairs(Slots.list) do
        local link = GetInventoryItemLink("player", slot.id)
        if link then
            -- What is worn is usable, whatever the database says.
            local item = ItemReader.read(link) or ItemDatabase.cannotUse(ItemReader.id(link))
            if item then
                worn.items[item.id], worn.plan[slot.name] = item, item.id
                worn.enchants[slot.name] = ItemReader.enchant(link)
            else
                worn.missing = worn.missing + 1
            end
        end
    end
    return worn
end

-- The worn items as gear for a profile, see Outfit.lua. Each counts with its best enchant, to compare it with others.
function Equipment.gear(profile)
    local equipment = Equipment.worn()
    return Outfit.wear(profile, equipment.plan, equipment.items)
end

-- The same with the enchants that are really on it.
function Equipment.enchantedGear(profile)
    return Util.inherit({ enchants = Equipment.worn().enchants }, Equipment.gear(profile))
end

-- The IDs of all items in the bags: {[item ID]=true}.
function Equipment.inBags()
    local found = {}
    if not C_Container then return found end
    for bag = 0, LAST_BAG do
        for i = 1, C_Container.GetContainerNumSlots(bag) do
            local id = ItemReader.id(C_Container.GetContainerItemLink(bag, i))
            if id then found[id] = true end
        end
    end
    return found
end
