local _, NS = ...
-- What can go into each place of an outfit. Two rings, two trinkets and both hands are one place each, because their
-- items exclude each other. Both searches for outfits, QuickSearch and CapSearch, start from here.
local Enchants, Slots = NS.Enchants, NS.Slots
local Choices = {}
NS.Choices = Choices

-- Of a set, rings, trinkets and weapons can be worn twice.
local PIECES_PER_PLACE = 2

local function option(profile, firstSlot, first, secondSlot, second)
    local ids = { first.item.id }
    if second and second.item.id ~= first.item.id then ids[2] = second.item.id end
    local plan = { [firstSlot] = first.item.id }
    if second then plan[secondSlot] = second.item.id end
    local _, enchants = Enchants.best(profile, first.item, firstSlot)
    if second then enchants = enchants + select(2, Enchants.best(profile, second.item, secondSlot)) end
    return { plan = plan, ids = ids, first = first, second = second, enchants = enchants }
end

local function forSingle(profile, slot, rows)
    local options = {}
    for i, row in ipairs(rows) do
        options[i] = option(profile, slot, row)
    end
    return options
end

local function forPair(profile, group, rows)
    local options = {}
    for i, first in ipairs(rows) do
        for j = i, #rows do
            if not Slots.clash(first.item, rows[j].item) then
                options[#options + 1] = option(profile, group .. " 1", first, group .. " 2", rows[j])
            end
        end
    end
    return options
end

local function forHands(profile, mains, offs, twoHanders)
    local options = {}
    for _, main in ipairs(mains) do
        for _, off in ipairs(offs) do
            if not Slots.clash(main.item, off.item) then
                options[#options + 1] = option(profile, "Main hand", main, "Off hand", off)
            end
        end
        options[#options + 1] = option(profile, "Main hand", main)
    end
    for _, staff in ipairs(twoHanders) do
        options[#options + 1] = option(profile, "Main hand", staff)
    end
    return options
end

-- One list of options per place: {plan={[slot]=item ID}, ids={item IDs}, first=row, second=row, enchants=points of the
-- best enchants}.
-- shortlist(rank group, how many) returns the rows worth trying; counts says how many for a pair and for each hand.
function Choices.places(profile, shortlist, counts)
    local places = {}
    local function add(options)
        NS.Background.rest()
        if #options > 0 then places[#places + 1] = options end
    end
    for _, slot in ipairs(Slots.singles) do
        add(forSingle(profile, slot, shortlist(slot, 1)))
    end
    for _, group in ipairs(Slots.pairs) do
        add(forPair(profile, group, shortlist(group, counts.pair)))
    end
    add(
        forHands(
            profile,
            shortlist("One-hand", counts.hand),
            shortlist("Off hand", counts.hand),
            shortlist("Two-hand", 1)
        )
    )
    return places
end

-- A function that says yes to the best pieces of every set, however few points they have themselves.
function Choices.setPieces(sets)
    local taken = {}
    return function(id)
        local wanted = false
        for _, set in ipairs(sets) do
            if set.members[id] and (taken[set] or 0) < PIECES_PER_PLACE then
                taken[set], wanted = (taken[set] or 0) + 1, true
            end
        end
        return wanted
    end
end

-- How many pieces of each set an option has.
function Choices.countPieces(choice, sets)
    local counts = {}
    for i, set in ipairs(sets) do
        counts[i] = 0
        for _, id in ipairs(choice.ids) do
            if set.members[id] then counts[i] = counts[i] + 1 end
        end
    end
    return counts
end

-- The plan of an outfit that was put together place by place: {option=, from=the outfit before}.
function Choices.planOf(outfit)
    local plan = {}
    while outfit and outfit.option do
        for slot, id in pairs(outfit.option.plan) do
            plan[slot] = id
        end
        outfit = outfit.from
    end
    return plan
end
