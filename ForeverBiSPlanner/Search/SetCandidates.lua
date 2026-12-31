local _, NS = ...
-- The sets that a search for outfits has to think of.
local Caps, SetBonuses, Slots = NS.Caps, NS.SetBonuses, NS.Slots
local SetCandidates = {}
NS.SetCandidates = SetCandidates

-- How many pieces the character can wear at once: two rings, trinkets or weapons, one of anything else.
local function wearablePieces(set, available)
    local perSlot, count = {}, 0
    for id in pairs(set.members) do
        local item = available[id]
        if item then
            local n = (perSlot[item.slot] or 0) + 1
            if n <= (Slots.isPair(item.slot) and 2 or 1) then
                perSlot[item.slot], count = n, count + 1
            end
        end
    end
    return count
end

-- What so many pieces give: the points, and the hit and expertise in them.
local function bonusesUpTo(profile, name, set, count)
    local points, capped = 0, { hit = 0, expertise = 0 }
    for pieces, bonus in pairs(set.bonuses) do
        if pieces <= count then
            points = points + SetBonuses.value(profile, name, pieces, bonus)
            if not SetBonuses.userPoints(profile, name, pieces) then
                for _, stat in ipairs(Caps.stats) do
                    capped[stat] = capped[stat] + Caps.amount(profile, bonus.stats, stat)
                end
            end
        end
    end
    return points, capped
end

local function describe(profile, name, set, available)
    local wearable, most, highest, isWorth = wearablePieces(set, available), 0, 0, false
    for pieces, bonus in pairs(set.bonuses) do
        highest = math.max(highest, pieces)
        if pieces <= wearable then
            most = math.max(most, pieces)
            isWorth = isWorth or SetBonuses.value(profile, name, pieces, bonus) > 0
        end
    end
    local candidate = { name = name, members = set.members, most = most, points = {}, capped = {} }
    for count = 0, most do
        candidate.points[count], candidate.capped[count] = bonusesUpTo(profile, name, set, count)
    end
    return candidate, isWorth, highest > 0 and most == highest
end

-- The sets that can add to the total, by name, and the T1 set of the profile's role if it can be completed. Each is
-- {name=, members=, most=highest bonus in reach, points={[pieces]=}, capped={[pieces]={hit=, expertise=}}}.
-- available has the items the character can get, by ID.
function SetCandidates.find(profile, available)
    local out, tier = {}, nil
    SetBonuses.each(function(name, set)
        local candidate, isWorth, isComplete = describe(profile, name, set, available)
        if isWorth then out[#out + 1] = candidate end
        if set.tier == "T1" and isComplete and SetBonuses.suits(profile, set) then tier = candidate end
    end)
    table.sort(out, function(a, b) return a.name < b.name end)
    return out, tier
end
