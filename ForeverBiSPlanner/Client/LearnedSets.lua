local _, NS = ...
-- Learns the sets that are not built in from item tooltips.
local SetBonuses, SetCatalog, TooltipParser, Util = NS.SetBonuses, NS.SetCatalog, NS.TooltipParser, NS.Util
local LearnedSets = {}
NS.LearnedSets = LearnedSets

-- The name of the set in a tooltip and the texts of its bonuses by pieces, or nil.
local function readSet(lines)
    local name, bonuses = nil, {}
    for _, text in ipairs(TooltipParser.texts(lines)) do
        name = TooltipParser.setTitle(text) or name
        local pieces, bonus = TooltipParser.setBonus(text)
        if name and pieces then
            bonuses[pieces] = bonuses[pieces] or {}
            table.insert(bonuses[pieces], bonus)
        end
    end
    if name and not Util.isEmpty(bonuses) then return name, bonuses end
end

function LearnedSets.learn(itemID, lines)
    local name, bonuses = readSet(lines)
    local db = NS.SavedData.db
    if not name or not db or SetCatalog.byName[name] then return end
    local set = db.sets[name] or { members = {}, bonuses = {} }
    db.sets[name] = set
    set.members[itemID] = true
    SetBonuses.addKnownMembers(name, set)
    for pieces, texts in pairs(bonuses) do
        set.bonuses[pieces] = set.bonuses[pieces]
            or { label = table.concat(texts, "\n"), stats = TooltipParser.stats(texts) }
    end
end
