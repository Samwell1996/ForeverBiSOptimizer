local _, NS = ...
-- The slots of the character. Rings and trinkets have two each, which share a group, and so do their items: item.slot
-- is a group. In rankings two-handed weapons are kept apart from one-handed ones, which gives the rank groups.
local Context = NS.Context
local Slots = {}
NS.Slots = Slots

Slots.list = {
    { name = "Head", id = 1 },
    { name = "Neck", id = 2 },
    { name = "Shoulders", id = 3 },
    { name = "Back", id = 15 },
    { name = "Chest", id = 5 },
    { name = "Wrists", id = 9 },
    { name = "Hands", id = 10 },
    { name = "Waist", id = 6 },
    { name = "Legs", id = 7 },
    { name = "Feet", id = 8 },
    { name = "Ring 1", id = 11, group = "Ring" },
    { name = "Ring 2", id = 12, group = "Ring" },
    { name = "Trinket 1", id = 13, group = "Trinket" },
    { name = "Trinket 2", id = 14, group = "Trinket" },
    { name = "Main hand", id = 16 },
    { name = "Off hand", id = 17 },
    { name = "Relic", id = 18 },
}

-- Places for one item, and groups with two places for the same kind of item.
Slots.singles = { "Head", "Neck", "Shoulders", "Back", "Chest", "Wrists", "Hands", "Waist", "Legs", "Feet", "Relic" }
Slots.pairs = { "Ring", "Trinket" }
Slots.rankGroups = {
    "Head",
    "Neck",
    "Shoulders",
    "Back",
    "Chest",
    "Wrists",
    "Hands",
    "Waist",
    "Legs",
    "Feet",
    "Ring",
    "Trinket",
    "One-hand",
    "Two-hand",
    "Off hand",
    "Relic",
}

local groupOf = {}
for _, slot in ipairs(Slots.list) do
    groupOf[slot.name] = slot.group or slot.name
end

function Slots.group(name) return groupOf[name] end

function Slots.isPair(group) return group == "Ring" or group == "Trinket" end

-- Whether a rank group is for weapons and off hands.
function Slots.isHand(group) return group == "One-hand" or group == "Two-hand" or group == "Off hand" end

function Slots.fits(item, name)
    return item.slot == groupOf[name] or name == "Off hand" and item.oneHand and Context.dualWield or false
end

function Slots.rankGroup(item)
    if item.slot == "Main hand" then return item.twoHand and "Two-hand" or "One-hand" end
    return item.slot
end

-- The slot whose rules apply to a rank group.
function Slots.ofRankGroup(group)
    if group == "Two-hand" or group == "One-hand" then return "Main hand" end
    return Slots.isPair(group) and group .. " 1" or group
end

-- The rank groups whose items go into a slot.
function Slots.rankGroupsOf(name)
    if name == "Main hand" then return { "One-hand", "Two-hand" } end
    return { groupOf[name] }
end

-- Whether two items cannot be worn together.
function Slots.clash(a, b)
    return a.id == b.id and a.unique or a.uniqueGroup ~= nil and a.uniqueGroup == b.uniqueGroup or false
end
