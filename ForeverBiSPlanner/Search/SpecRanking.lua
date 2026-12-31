local _, NS = ...
-- Which specializations want an item: the ten best items of every rank group for each of them, with its own weights.
local Classes, Context, ItemDatabase, Profiles = NS.Classes, NS.Context, NS.ItemDatabase, NS.Profiles
local Ranking, Scoring, Slots, Suitability = NS.Ranking, NS.Scoring, NS.Slots, NS.Suitability
local SpecRanking = {}
NS.SpecRanking = SpecRanking

SpecRanking.TOP = 10
local TOP = SpecRanking.TOP

-- A pair of one-handed weapon and off hand takes a place among the two-handed weapons.
local PAIR = { id = 0 }

local byGroup
local function itemsOf(group)
    if not byGroup then
        byGroup = {}
        for _, item in pairs(ItemDatabase.all()) do
            if ItemDatabase.offered(item) then
                local own = Slots.rankGroup(item)
                byGroup[own] = byGroup[own] or {}
                table.insert(byGroup[own], item)
            end
        end
    end
    return byGroup[group] or {}
end

local function isBefore(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.item.id < b.item.id
end

-- Puts a row into the sorted list if it is among the best.
local function insert(rows, item, score)
    if score <= 0 then return end
    local row, at = { item = item, score = score }, #rows + 1
    while at > 1 and isBefore(row, rows[at - 1]) do
        at = at - 1
    end
    if at > TOP then return end
    table.insert(rows, at, row)
    rows[TOP + 1] = nil
end

local function addBest(rows, class, profile, group, slot, accept)
    for _, item in ipairs(itemsOf(group)) do
        if
            (not accept or accept(item))
            and Classes.canUse(class, item)
            and Suitability.check(profile, item, slot, class)
        then
            insert(rows, item, Scoring.rank(item, profile, slot))
        end
    end
    return rows
end

-- The best rows for both hands, by rank group, and the best pair of one-handed weapon and off hand.
local function bestForHands(class, profile)
    local rows = {
        ["One-hand"] = addBest({}, class, profile, "One-hand", "Main hand"),
        ["Two-hand"] = addBest({}, class, profile, "Two-hand", "Main hand"),
        ["Off hand"] = addBest({}, class, profile, "Off hand", "Off hand"),
    }
    local offs = rows["Off hand"]
    if Classes.dualWield(class) then
        offs = addBest({ unpack(offs) }, class, profile, "One-hand", "Off hand", function(item) return item.oneHand end)
    end
    return rows, Ranking.bestPair(rows["One-hand"], offs), offs
end

-- {[item ID]={place=, percent=}} for sorted rows. compare(row) can return another score and places to add.
local function placesOf(rows, bestScore, compare)
    local out, place = {}, 1
    for i, row in ipairs(rows) do
        if i > 1 and row.score ~= rows[i - 1].score then place = i end
        local score, ahead = row.score, 0
        if compare then
            score, ahead = compare(row)
        end
        if place + ahead <= TOP then out[row.item.id] = { place = place + ahead, percent = score / bestScore * 100 } end
    end
    return out
end

local function topForHands(class, profile, group)
    local all, pair, offs = bestForHands(class, profile)
    local rows, twoHanders = all[group], all["Two-hand"]
    if group == "Two-hand" then
        if pair and rows[1] then insert(rows, PAIR, pair.score) end
        return placesOf(rows, rows[1] and rows[1].score)
    end
    local others = group == "One-hand" and offs or all["One-hand"]
    local best = twoHanders[1]
    if not best or pair and pair.score >= best.score then return placesOf(rows, rows[1] and rows[1].score) end
    return placesOf(
        rows,
        best.score,
        function(row) return Ranking.againstTwoHanders(row.score, others, twoHanders, pair) end
    )
end

local places = {}
-- {[item ID]={place=, percent=}} for the ten best items of a rank group.
local function top(class, spec, group)
    local key = Profiles.specKey(class, spec.id) .. ":" .. group
    if not places[key] then
        local profile = Profiles.fromSpec(spec)
        if Slots.isHand(group) then
            places[key] = topForHands(class, profile, group)
        else
            local rows = addBest({}, class, profile, group, Slots.ofRankGroup(group))
            places[key] = placesOf(rows, rows[1] and rows[1].score)
        end
    end
    return places[key]
end

-- Two rings and two trinkets are the best at once.
function SpecRanking.isBest(group, place) return place == 1 or place == 2 and Slots.isPair(group) end

-- The specializations that have the item in their top ten: {class=, spec=, place=, percent=} rows, best first, and the
-- rank group.
function SpecRanking.of(item)
    local out, group = {}, Slots.rankGroup(item)
    if not item.mask then return out, group end
    for class, specs in pairs(NS.specs) do
        if Classes.canUse(class, item) then
            for i, spec in ipairs(specs) do
                local found = top(class, spec, group)[item.id]
                if found then
                    out[#out + 1] =
                        { class = class, spec = spec, place = found.place, percent = found.percent, order = i }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.place ~= b.place then return a.place < b.place end
        if a.class ~= b.class then
            if a.class == Context.class or b.class == Context.class then return a.class == Context.class end
            return a.class < b.class
        end
        return a.order < b.order
    end)
    return out, group
end

local jobs
-- Works out one list, so that hovering an item never has to wait. Returns false when all are done.
function SpecRanking.prepare()
    if not jobs then
        jobs = {}
        for class, specs in pairs(NS.specs) do
            for _, spec in ipairs(specs) do
                for _, group in ipairs(Slots.rankGroups) do
                    jobs[#jobs + 1] = { class, spec, group }
                end
            end
        end
    end
    local job = table.remove(jobs)
    if job then top(unpack(job)) end
    return #jobs > 0
end
