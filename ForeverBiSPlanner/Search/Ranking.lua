local _, NS = ...
-- Places items among everything the class can wear, by the points for the item alone.
local Caps, Enchants, ItemDatabase, Scoring = NS.Caps, NS.Enchants, NS.ItemDatabase, NS.Scoring
local Slots, Suitability = NS.Slots, NS.Suitability
local Ranking = {}
NS.Ranking = Ranking

local EQUAL = 0.001
local PAIR_DEPTH = 4

local listsOf = NS.Cache.perProfile()

local function isBefore(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.item.id < b.item.id
end

local function scoreItems(profile, group)
    local rows, slot = {}, Slots.ofRankGroup(group)
    for _, item in ipairs(ItemDatabase.pool(slot)) do
        local belongs = slot == "Off hand" or Slots.rankGroup(item) == group
        if belongs and Suitability.check(profile, item, slot) then
            rows[#rows + 1] = { item = item, score = Scoring.rank(item, profile, slot) }
        end
    end
    return rows
end

-- The scores of a profile with shares (see Profiles.withShares) follow from those without: much less work.
local function scoreWithShares(profile, group)
    local plain, rows = profile.plain, {}
    for i, row in ipairs(Ranking.list(plain, group)) do
        local score = row.score
        for stat, share in pairs(profile.shares) do
            score = score - Caps.amount(plain, row.item.stats, stat) * (plain.weights[stat] or 0) * (1 - share)
        end
        rows[i] = { item = row.item, score = score }
    end
    return rows
end

-- Everything the character can wear from a rank group: {item=, score=} rows, best first.
function Ranking.list(profile, group)
    local lists = listsOf(profile)
    if not lists[group] then
        local rows = profile.shares and scoreWithShares(profile, group) or scoreItems(profile, group)
        table.sort(rows, isBefore)
        lists[group] = rows
    end
    return lists[group]
end

-- The best pair of a one-handed weapon and an off hand from two sorted lists: {item=, off=, score=}, or nil. A weapon
-- alone counts, too. The score is made to compare with two-handed weapons: what their enchant brings more is taken off.
function Ranking.bestPair(profile, mains, offs)
    local best
    for i = 1, math.min(PAIR_DEPTH, #mains) do
        local main = mains[i]
        local alone = main.score - Enchants.twoHandedLead(profile, main.item)
        if not best or alone > best.score then best = { item = main.item, score = alone } end
        for j = 1, math.min(PAIR_DEPTH, #offs) do
            local off = offs[j]
            local score = main.score + off.score - Enchants.twoHandedLead(profile, main.item, off.item)
            if score > best.score and not Slots.clash(main.item, off.item) then
                best = { item = main.item, off = off.item, score = score }
            end
        end
    end
    return best
end

-- Specializations that are better off with a two-handed weapon want no one-handed one: it counts together with the best
-- item for the other hand, and competes with every two-handed weapon. Returns that score, how many two-handed weapons
-- are ahead and the best one; or nil if both hands together are better.
function Ranking.againstTwoHanders(profile, row, others, twoHanders, pair)
    local best = twoHanders[1]
    if not best or pair and pair.score >= best.score then return nil end
    local other, isOffHand = others[1] and others[1].score > 0 and others[1] or nil, row.item.slot == "Off hand"
    local main, off = row, other
    if isOffHand then
        main, off = other, row
    end
    local lead = Enchants.twoHandedLead(profile, main and main.item, off and off.item)
    local together, ahead = row.score + (other and other.score or 0) - lead, 0
    for _, twoHander in ipairs(twoHanders) do
        if twoHander.score <= together + EQUAL then break end
        ahead = ahead + 1
    end
    return together, ahead, best
end

local function placeIn(rows, item, score)
    for i, row in ipairs(rows) do
        if row.score <= score + EQUAL or row.item.id == item.id then return i end
    end
    return #rows + 1
end

-- {group=, score=, place=, count=, best=best row, percent=of the best score}, or nil if the item has no stats. A
-- two-handed weapon competes with the other ones, and with the best one-handed weapon and off hand together. See also
-- againstTwoHanders. An item that does not suit the profile has no place.
function Ranking.rate(profile, item, slot)
    local group = slot == "Off hand" and slot or Slots.rankGroup(item)
    local score = Scoring.rank(item, profile, slot or Slots.ofRankGroup(group))
    if not score then return nil end
    local rows = Ranking.list(profile, group)
    local place, best, compared = placeIn(rows, item, score), rows[1], score
    local pair = Slots.isHand(group)
        and Ranking.bestPair(profile, Ranking.list(profile, "One-hand"), Ranking.list(profile, "Off hand"))
    if group == "Two-hand" then
        if pair and pair.score > score + EQUAL then place = place + 1 end
        if pair and (not best or pair.score > best.score) then best = pair end
    elseif Slots.isHand(group) then
        local others = Ranking.list(profile, group == "One-hand" and "Off hand" or "One-hand")
        local together, ahead, twoHander = Ranking.againstTwoHanders(
            profile,
            { item = item, score = score },
            others,
            Ranking.list(profile, "Two-hand"),
            pair
        )
        if together then
            compared, place, best = together, place + ahead, twoHander
        end
    end
    if best and best.score < compared then best = nil end
    return {
        group = group,
        score = score,
        place = Suitability.check(profile, item, slot) and place or nil,
        count = #rows,
        best = best,
        percent = best and best.score > 0 and math.max(0, compared / best.score * 100) or 100,
    }
end
