local _, NS = ...
-- Finds good outfits fast, and with that the sets worth wearing. It does not know the caps of hit and expertise.
local Background, Choices, Ranking = NS.Background, NS.Choices, NS.Ranking
local QuickSearch = {}
NS.QuickSearch = QuickSearch

local COUNTS = { pair = 6, hand = 4 }
local WORTH_IT = 0.05
local BETTER = 0.001
-- The pieces of up to three sets as one number.
local STEP = 16

local function setsByItem(sets)
    local out = {}
    for _, set in ipairs(sets) do
        for id in pairs(set.members) do
            out[id] = out[id] or {}
            table.insert(out[id], set.name)
        end
    end
    return out
end

-- How many pieces of each set an option has: {[set]=count}, or nil for none.
local function piecesOf(option, setsOf)
    local pieces
    for _, id in ipairs(option.ids) do
        for _, name in ipairs(setsOf[id] or {}) do
            pieces = pieces or {}
            pieces[name] = (pieces[name] or 0) + 1
        end
    end
    return pieces
end

-- The options for each place, best first. Pieces of the sets are always among them.
function QuickSearch.places(profile, sets)
    local places = Choices.places(profile, function(group, count)
        local rows, isPiece = {}, Choices.setPieces(sets)
        for i, row in ipairs(Ranking.list(profile, group)) do
            local isBest = i <= count and row.score > WORTH_IT
            if isPiece(row.item.id) or isBest then rows[#rows + 1] = row end
        end
        return rows
    end, COUNTS)
    local setsOf = setsByItem(sets)
    for _, options in ipairs(places) do
        options.sets = {} -- those with a piece for this place
        for i, option in ipairs(options) do
            option.score = option.first.score + (option.second and option.second.score or 0) + option.enchants
            option.order = i
            option.pieces = piecesOf(option, setsOf)
            for name in pairs(option.pieces or {}) do
                options.sets[name] = true
            end
        end
        table.sort(options, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            return a.order < b.order
        end)
    end
    return places
end

local function countsOf(key, sets)
    local counts = {}
    for i = #sets, 1, -1 do
        counts[i], key = key % STEP, math.floor(key / STEP)
    end
    return counts
end

-- Of the options with the same number of set pieces only the best one matters.
local function bestPerCount(options, sets)
    local out, seen = {}, {}
    for _, option in ipairs(options) do
        local pieces, key = option.pieces, 0
        if pieces then
            for i = 1, #sets do
                key = key * STEP + (pieces[sets[i].name] or 0)
            end
        end
        if not seen[key] then
            seen[key] = true
            out[#out + 1] = { option = option, counts = countsOf(key, sets) }
        end
    end
    return out
end

local function addPlace(outfits, options, sets)
    local after = {}
    for key, outfit in pairs(outfits) do
        local have = countsOf(key, sets)
        for _, kept in ipairs(options) do
            local newKey = 0
            for i, set in ipairs(sets) do
                newKey = newKey * STEP + math.min(set.most, have[i] + kept.counts[i])
            end
            local score, best = outfit.score + kept.option.score, after[newKey]
            if not best or score > best.score then
                after[newKey] = { score = score, from = outfit, option = kept.option }
            end
        end
    end
    return after
end

local function hasPieces(options, sets)
    for _, set in ipairs(sets) do
        if options.sets[set.name] then return true end
    end
    return false
end

-- The best outfit that minds the bonuses of up to three sets, and its score. With need, the first set must reach that
-- many pieces.
function QuickSearch.solve(places, sets, need)
    -- Where none of the sets has a piece, the best item goes in.
    local start, open = { score = 0 }, {}
    for _, options in ipairs(places) do
        if hasPieces(options, sets) then
            open[#open + 1] = options
        else
            start = { score = start.score + options[1].score, from = start, option = options[1] }
        end
    end
    local outfits = { [0] = start }
    for _, options in ipairs(open) do
        outfits = addPlace(outfits, bestPerCount(options, sets), sets)
    end
    local best, bestScore
    for key, outfit in pairs(outfits) do
        local counts, score = countsOf(key, sets), outfit.score
        for i = #sets, 1, -1 do
            score = score + sets[i].points[counts[i]]
        end
        local isBetter = not best or score > bestScore or score == bestScore and outfit.score > best.score
        if isBetter and (not need or counts[1] >= need) then
            best, bestScore = outfit, score
        end
    end
    return best, bestScore
end

-- The most points that the bonuses of a set can add.
local function mostPoints(set)
    local most = 0
    for count = 0, set.most do
        most = math.max(most, set.points[count])
    end
    return most
end

-- Tries the sets in pairs, and then every third one with the best pair. first is a set that must be complete. Returns
-- the plan and the sets it is made for, or nil.
--
-- Another set adds at most its bonuses to what an outfit reaches without minding it. Most combinations cannot win by
-- that, and are left out.
function QuickSearch.run(places, sets, first)
    local best, bestScore, bestSets
    local function solve(combination)
        Background.rest()
        return QuickSearch.solve(places, combination, first and first.most)
    end
    local function keep(combination, outfit, score)
        if outfit and (not bestScore or score > bestScore + BETTER) then
            best, bestScore, bestSets = outfit, score, combination
        end
    end
    local function try(combination, limit)
        if not bestScore or limit > bestScore + BETTER then keep(combination, solve(combination)) end
    end

    if first then
        local outfit, score = solve({ first })
        if not outfit then return nil end
        keep({ first }, outfit, score)
        for _, set in ipairs(sets) do
            if set.name ~= first.name then try({ first, set }, score + mostPoints(set)) end
        end
    else
        keep({}, solve({}))
        local alone = {}
        for i, set in ipairs(sets) do
            local outfit, score = solve({ set })
            alone[i] = { outfit = outfit, score = score, most = mostPoints(set) }
        end
        for i, set in ipairs(sets) do
            keep({ set }, alone[i].outfit, alone[i].score)
            for j = i + 1, #sets do
                local limit = math.min(alone[i].score + alone[j].most, alone[j].score + alone[i].most)
                try({ set, sets[j] }, limit)
            end
        end
    end
    if bestSets and #bestSets == 2 then
        local a, b = unpack(bestSets)
        local pairScore = bestScore
        for _, set in ipairs(sets) do
            if set.name ~= a.name and set.name ~= b.name then try({ a, b, set }, pairScore + mostPoints(set)) end
        end
    end
    if best then return Choices.planOf(best), bestSets end
end
