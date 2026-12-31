local _, NS = ...
-- Reads the talents from the game.
local Talents = {}
NS.Talents = Talents

local TREES = 3

-- The points in the three talent trees of a talent group, read like the game's own talent window does it: every class
-- has one trait tree, the talent trees are its groups. Trees without points can be missing in the answer.
local function readPoints(group)
    local config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(group)
    local info = config and C_Traits.GetConfigInfo(config)
    if not info then return nil end
    local trees = {}
    for _, tree in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(info.treeIDs[1])) do
        trees[#trees + 1] = tree
    end
    table.sort(trees, function(a, b) return a.orderIndex < b.orderIndex end)
    local ids, place, points = {}, {}, {}
    for i, tree in ipairs(trees) do
        ids[i], place[tree.groupID] = tree.groupID, i
    end
    for i = 1, TREES do
        points[i] = 0
    end
    for _, tree in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids)) do
        local i = place[tree.traitNodeGroupID]
        for _, currency in ipairs(tree.currencyInfos) do
            if points[i] then points[i] = math.max(points[i], currency.spent) end
        end
    end
    return points
end

local function treeWithMost(points)
    local tree, most = nil, 0
    for i, spent in ipairs(points) do
        if spent > most then
            tree, most = i, spent
        end
    end
    return tree
end

-- {trees={[group]=tree with the most points}, points={[group]={points per tree}}, active=group}. The groups are the
-- primary (1) and secondary (2) talents; one that does not exist or cannot be read has neither trees nor points.
function Talents.read()
    local out = { trees = {}, points = {}, active = 1 }
    local ok, active = pcall(function() return C_SpecializationInfo.GetActiveSpecGroup() end)
    if ok and active == 2 then out.active = 2 end
    for group = 1, 2 do
        local isRead, points = pcall(readPoints, group)
        if isRead and points then
            out.points[group], out.trees[group] = points, treeWithMost(points)
        end
    end
    return out
end

-- Whether the character has secondary talents.
function Talents.hasSecondary(talents)
    if talents.active == 2 or talents.points[2] then return true end
    local ok, count = pcall(function() return GetNumSpecGroups() end)
    return ok and type(count) == "number" and count > 1
end
