local _, NS = ...
-- Finds the outfit with the highest total for up to three sets, caps included.
--
-- Place by place it keeps every half-filled outfit that can still win. Points from hit and expertise are counted apart
-- from the others, so an outfit can be left out only if another one has at least as much of all three.
local Background, Caps, Choices, Context = NS.Background, NS.Caps, NS.Choices, NS.Context
local Ranking = NS.Ranking
local CapSearch = {}
NS.CapSearch = CapSearch

local COUNTS = { pair = 3, hand = 3 }
-- Outfits below the known total by less than this are kept, so that rounding never drops the best one.
local TOLERANCE = 0.01
local REST_EVERY = 40
local MOST_SETS = 3

-- Keeping only what can win -------------------------------------------------------------------------------------------

local function isBefore(a, b)
    if a.base ~= b.base then return a.base > b.base end
    if a.hit ~= b.hit then return a.hit > b.hit end
    if a.expertise ~= b.expertise then return a.expertise > b.expertise end
    return a.order < b.order
end

-- Sorts the entries and leaves out those that have so many others at least as good in everything. keep(entry) can save
-- one of them.
local function withoutWorse(entries, count, keep)
    table.sort(entries, isBefore)
    local out = {}
    for _, entry in ipairs(entries) do
        local better, hit, expertise = 0, entry.hit, entry.expertise
        for i = 1, #out do
            local other = out[i]
            if other.hit >= hit and other.expertise >= expertise then
                better = better + 1
                if better >= count then break end
            end
        end
        if better < count or keep and keep(entry) then out[#out + 1] = entry end
    end
    return out
end

-- Only entries with the same number of set pieces, and of weapons, compete.
local function sift(entries)
    local groups, out = {}, {}
    for i, entry in ipairs(entries) do
        entry.order = i
        local key = entry.pieces * 2 + (entry.twoWeapons and 1 or 0)
        groups[key] = groups[key] or {}
        table.insert(groups[key], entry)
    end
    for _, key in ipairs(NS.Util.sortedKeys(groups)) do
        for _, entry in ipairs(withoutWorse(groups[key], 1)) do
            out[#out + 1] = entry
        end
    end
    return out
end

-- The pieces of the sets as one number.
local STEP = 16
local function pack(a, b, c) return (a * STEP + b) * STEP + c end

-- The search ----------------------------------------------------------------------------------------------------------

-- weight: what 1% of a capped stat is worth. A stat that no outfit has too much of is like any other, and stays 0 here.
-- limit: more of it never helps.
local function readCaps(profile, shares)
    local weight, limit = {}, {}
    for _, stat in ipairs(Caps.stats) do
        weight[stat] = shares[stat] and math.max(0, profile.weights[stat] or 0) or 0
        limit[stat] = Caps.limit(profile, stat, Context.dualWield)
    end
    return weight, limit
end

-- Options as {option=, base=, hit=, expertise=, pieces=, guess=, twoWeapons=}, per place.
local function readPlaces(search)
    local profile, weight = search.profile, search.weight
    local function amount(item, stat) return weight[stat] > 0 and Caps.amount(profile, item.stats, stat) or 0 end

    local places = Choices.places(profile, function(group, count)
        local rows, isPiece = {}, Choices.setPieces(search.sets)
        for i, row in ipairs(Ranking.list(profile, group)) do
            local hit, expertise = amount(row.item, "hit"), amount(row.item, "expertise")
            local base = row.score - hit * weight.hit - expertise * weight.expertise
            rows[i] = { item = row.item, base = base, hit = hit, expertise = expertise, order = i }
        end
        return withoutWorse(rows, count, function(row) return isPiece(row.item.id) end)
    end, COUNTS)

    for i, options in ipairs(places) do
        local entries, most = {}, 0
        for j, option in ipairs(options) do
            local first, second, counts = option.first, option.second, Choices.countPieces(option, search.sets)
            local entry = {
                option = option,
                base = first.base + (second and second.base or 0) + option.enchants,
                hit = first.hit + (second and second.hit or 0),
                expertise = first.expertise + (second and second.expertise or 0),
                counts = counts,
                pieces = pack(counts[1] or 0, counts[2] or 0, counts[3] or 0),
                twoWeapons = option.plan["Off hand"] and (first.item.dps or 0) > 0 and (second.item.dps or 0) > 0,
            }
            entry.guess = search.guess(entry)
            most = math.max(most, entry.guess)
            entries[j] = entry
        end
        Background.rest()
        places[i] = sift(entries)
        places[i].most = most
    end
    return places
end

-- What the capped stat really is worth.
local function worth(search, stat, amount, twoWeapons)
    return search.weight[stat] * (amount - Caps.beyond(search.profile, stat, amount, twoWeapons))
end

-- How much more the capped stats can be worth than the shares say.
local function mostUncounted(search, shares)
    local total = 0
    for _, stat in ipairs(Caps.stats) do
        local weight = search.weight[stat]
        if weight > 0 then
            local most = 0
            for _, amount in ipairs({ Caps.of(search.profile, stat), search.limit[stat] }) do
                most = math.max(most, worth(search, stat, amount, true) - shares[stat] * weight * amount)
            end
            total = total + most
        end
    end
    return total
end

-- The most bonus points that are still in reach, by set and pieces, after the last of these places was filled:
-- result[place][set][pieces].
local function bonusesInReach(sets, places)
    local out, left = {}, {}
    for i = 1, MOST_SETS do
        left[i] = 0
    end
    for place = #places, 1, -1 do
        out[place] = {}
        for i = 1, MOST_SETS do
            local set, reach = sets[i], {}
            for count = 0, set and set.most or 0 do
                local most = 0
                for n = count, math.min(count + left[i], set and set.most or 0) do
                    most = math.max(most, set and set.points[n] or 0)
                end
                reach[count] = most
            end
            out[place][i] = reach
            local pieces = 0
            for _, entry in ipairs(places[place]) do
                pieces = math.max(pieces, entry.counts[i] or 0)
            end
            left[i] = left[i] + pieces
        end
    end
    return out
end

-- Adds every option of a place to every outfit. Those that cannot reach the needed points are dropped, whatever comes
-- after them. inReach has the bonuses that can still be reached.
local function addPlace(search, outfits, options, needed, inReach)
    local after, sets = {}, search.sets
    local mostA, mostB, mostC =
        sets[1] and sets[1].most or 0, sets[2] and sets[2].most or 0, sets[3] and sets[3].most or 0
    local reachA, reachB, reachC = inReach[1], inReach[2], inReach[3]
    local hitLimit, expertiseLimit, min = search.limit.hit, search.limit.expertise, math.min
    for i, outfit in ipairs(outfits) do
        if i % REST_EVERY == 0 then Background.rest() end
        for _, entry in ipairs(options) do
            local guess, counts = outfit.guess + entry.guess, entry.counts
            local a = min(mostA, outfit.a + (counts[1] or 0))
            local b = min(mostB, outfit.b + (counts[2] or 0))
            local c = min(mostC, outfit.c + (counts[3] or 0))
            if guess + reachA[a] + reachB[b] + reachC[c] > needed then
                after[#after + 1] = {
                    from = outfit,
                    option = entry.option,
                    base = outfit.base + entry.base,
                    hit = min(hitLimit, outfit.hit + entry.hit),
                    expertise = min(expertiseLimit, outfit.expertise + entry.expertise),
                    guess = guess,
                    a = a,
                    b = b,
                    c = c,
                    pieces = pack(a, b, c),
                    twoWeapons = outfit.twoWeapons or entry.twoWeapons,
                }
            end
        end
    end
    Background.rest()
    after = sift(after)
    Background.rest()
    return after
end

local function finalScore(search, outfit)
    local score, hit, expertise = outfit.base, outfit.hit, outfit.expertise
    for i, count in ipairs({ outfit.a, outfit.b, outfit.c }) do
        local set = search.sets[i]
        if set then
            -- The bonus has the full points for hit and expertise. They are counted below, with the cap.
            local capped = set.capped[count]
            score = score
                + set.points[count]
                - search.weight.hit * capped.hit
                - search.weight.expertise * capped.expertise
            hit, expertise = hit + capped.hit, expertise + capped.expertise
        end
    end
    return score
        + worth(search, "hit", hit, outfit.twoWeapons)
        + worth(search, "expertise", expertise, outfit.twoWeapons)
end

-- profile is one without prices. floor is a total that is already known, and shares are what share of their weight the capped stats counted with in
-- the search for it. With them an outfit's points are guessed before it is complete. With need, the first set must reach
-- that many pieces. Returns a plan, or nil if nothing is better.
function CapSearch.run(profile, sets, need, floor, shares)
    local weight, limit = readCaps(profile, shares)
    local hitGuess, expertiseGuess = (shares.hit or 0) * weight.hit, (shares.expertise or 0) * weight.expertise
    local search = {
        profile = profile,
        sets = sets,
        weight = weight,
        limit = limit,
        guess = function(entry) return entry.base + hitGuess * entry.hit + expertiseGuess * entry.expertise end,
    }
    local places = readPlaces(search)
    local needed = floor - TOLERANCE - mostUncounted(search, shares)
    for _, options in ipairs(places) do
        needed = needed - options.most
    end

    local outfits = { { base = 0, hit = 0, expertise = 0, guess = 0, a = 0, b = 0, c = 0 } }
    local inReach = bonusesInReach(sets, places)
    for i, options in ipairs(places) do
        needed = needed + options.most
        outfits = addPlace(search, outfits, options, needed, inReach[i])
    end
    local best, bestScore
    for _, outfit in ipairs(outfits) do
        if not need or outfit.a >= need then
            local score = finalScore(search, outfit)
            if not best or score > bestScore then
                best, bestScore = outfit, score
            end
        end
    end
    return best and Choices.planOf(best)
end
