local _, NS = ...
-- Profiles: named weights for one class, most of them made from a specialization.
--   {name=, class=, role=, specID=class-local specialization ID, source=, char=who made it, order=,
--    weights={[stat]=points}, adjustments={[item ID]=points}, setPoints={[set]={[pieces]=points}}}
-- db is the saved data, see SavedData.lua.
local Classes, Stats, Util = NS.Classes, NS.Stats, NS.Util
local Profiles = {}
NS.Profiles = Profiles

-- The author's own profile stands for this specialization.
Profiles.AUTHOR_NAME = "Resto Druid"
local AUTHOR_CLASS, AUTHOR_SPEC = "DRUID", 3
local DEFAULT_SOURCE = "WoWSims Forever"
-- What a profile takes from its specialization besides the weights, see Specs.lua.
local FROM_SPEC = { "sim", "rankPrice", "caps", "weapon" }

-- Making them ---------------------------------------------------------------------------------------------------------

function Profiles.specOf(class, id)
    for _, spec in ipairs(NS.specs[class] or {}) do
        if spec.id == id then return spec end
    end
end

function Profiles.specKey(class, id) return ("spec-%d-%d"):format(Classes.id(class), id) end

function Profiles.linkSpec(profile)
    local spec = Profiles.specOf(profile.class, profile.specID)
    for _, field in ipairs(FROM_SPEC) do
        profile[field] = spec and spec[field]
    end
    return spec
end

-- Gives a profile every field and every weight it lacks.
function Profiles.complete(profile)
    Profiles.linkSpec(profile)
    for _, field in ipairs({ "weights", "adjustments", "setPoints" }) do
        profile[field] = profile[field] or {}
    end
    for _, stat in ipairs(Stats.list) do
        if not Util.finite(profile.weights[stat.key]) then profile.weights[stat.key] = 0 end
    end
    return profile
end

-- An unsaved profile that is exactly the specialization.
function Profiles.fromSpec(spec)
    local profile = { role = spec.role, weights = spec.weights, adjustments = {}, setPoints = {} }
    for _, field in ipairs(FROM_SPEC) do
        profile[field] = spec[field]
    end
    return profile
end

-- The profile without the prices for ranking: every stat counts in full.
function Profiles.withoutPrices(profile) return Util.inherit({ rankPrice = false }, profile) end

-- A profile without prices, with a share of some weights: shares = {[stat]=0 to 1}.
function Profiles.withShares(plain, shares)
    local weights = Util.copy(plain.weights)
    for stat, share in pairs(shares) do
        weights[stat] = (weights[stat] or 0) * share
    end
    return Util.inherit({ weights = weights, shares = Util.copy(shares), plain = plain }, plain)
end

-- Whether another profile was made for the same specialization.
local function hasSibling(db, key, class, specID)
    for otherKey, profile in pairs(db.profiles) do
        if otherKey ~= key and profile.class == class and profile.specID == specID then return true end
    end
    return false
end

-- Every specialization of a class always has a profile, in talent order.
function Profiles.seed(db, class)
    for i, spec in ipairs(NS.specs[class] or {}) do
        local isAuthors = class == AUTHOR_CLASS and spec.id == AUTHOR_SPEC
        local key = Profiles.specKey(class, spec.id)
        if not db.profiles[key] and not hasSibling(db, key, class, spec.id) then
            db.profiles[key] = Profiles.complete({
                name = isAuthors and Profiles.AUTHOR_NAME or spec.name,
                class = class,
                role = spec.role,
                source = spec.source or DEFAULT_SOURCE,
                weights = Util.copy(spec.weights),
            })
        end
        local profile = db.profiles[key]
        if profile then
            profile.order, profile.specID = i / 10, spec.id
            Profiles.linkSpec(profile)
        end
    end
end

local function freeKey(db)
    while db.profiles["custom-" .. db.nextID] do
        db.nextID = db.nextID + 1
    end
    return "custom-" .. db.nextID
end

-- Returns the new profile and its key. Without a specialization it starts empty.
function Profiles.create(db, char, spec, name, class)
    local key = freeKey(db)
    local profile = Profiles.complete({
        name = name,
        class = class,
        char = char,
        specID = spec and spec.id,
        role = spec and spec.role,
        source = spec and (spec.source or DEFAULT_SOURCE),
        weights = Util.copy(spec and spec.weights),
        order = db.nextID,
    })
    db.nextID = db.nextID + 1
    db.profiles[key] = profile
    NS.TalentProfiles.remember(db, char, class, key)
    return profile, key
end

-- Finding and removing them -------------------------------------------------------------------------------------------

-- A profile belongs to its class, and to the character that made it for another class.
function Profiles.isUsable(profile, class, char)
    if not profile then return false end
    return not profile.class or profile.class == class or profile.char ~= nil and profile.char == char
end

-- The keys of the profiles that a character can use, in order.
function Profiles.visible(db, class, char)
    local keys = {}
    for key, profile in pairs(db.profiles) do
        if Profiles.isUsable(profile, class, char) then keys[#keys + 1] = key end
    end
    table.sort(keys, function(a, b)
        local first, second = db.profiles[a].order or 0, db.profiles[b].order or 0
        if first ~= second then return first < second end
        return a < b
    end)
    return keys
end

-- The last profile of a specialization stays.
function Profiles.canRemove(db, key, class)
    local profile = db.profiles[key]
    return profile.class ~= class or not profile.specID or hasSibling(db, key, class, profile.specID)
end

function Profiles.remove(db, key)
    db.profiles[key] = nil
    NS.TalentProfiles.forget(db, key)
end
