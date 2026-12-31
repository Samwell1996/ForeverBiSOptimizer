local _, NS = ...
-- What each class can wear and wield.
local Classes = {}
NS.Classes = Classes

Classes.order = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local ID =
    { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }

function Classes.id(class) return ID[class] end

-- The classes that can learn an item type, as the sum of their bits: 1 for warriors, 2 for paladins, 4 for hunters ...
-- The types are A for armor, W for weapons and R for ranged weapons and relics, numbered as in wowsims/forever.
local WIELD = {
    A1 = 1503,
    A2 = 1103,
    A3 = 71,
    A4 = 3,
    W1 = 79,
    W2 = 1501,
    W3 = 1101,
    W4 = 1115,
    W6 = 1031,
    W7 = 67,
    W8 = 1493,
    W9 = 399,
    R1 = 13,
    R2 = 13,
    R3 = 13,
    R4 = 13,
    R5 = 400,
    R6 = 1024,
    R7 = 2,
    R8 = 64,
}
local WIELD_TWO_HANDED = { W1 = 71, W4 = 1091, W9 = 7 }
local DUAL_WIELD = 13
local EVERY_CLASS = 1503

local function hasBit(mask, class) return math.floor(mask / 2 ^ (ID[class] - 1)) % 2 == 1 end

-- The bits of the classes that can learn an item type.
function Classes.wieldMask(kind, twoHand) return twoHand and WIELD_TWO_HANDED[kind] or WIELD[kind] or EVERY_CLASS end

function Classes.dualWield(class) return ID[class] ~= nil and hasBit(DUAL_WIELD, class) end

function Classes.canUse(class, item)
    return ID[class] ~= nil
        and hasBit(item.mask, class)
        and (not item.needsDualWield or Classes.dualWield(class))
        and (not item.classes or item.classes[ID[class]] == true)
end
