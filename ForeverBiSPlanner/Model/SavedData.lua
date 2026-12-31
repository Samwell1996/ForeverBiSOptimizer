local _, NS = ...
-- The saved data, and the steps that bring the data of older versions up to date:
--   {version=, profiles={[key]=profile}, chars={[character]=see TalentProfiles}, sets=learned sets, nextID=,
--    minimapAngle=}
local Profiles, SetBonuses, SetCatalog, Stats, Util = NS.Profiles, NS.SetBonuses, NS.SetCatalog, NS.Stats, NS.Util
local SavedData = {}
NS.SavedData = SavedData
local OLD_RESTO_KEY = "resto-druid"

-- Only old saves identify a specialization by its name.
local function legacySpecOf(class, name)
    for _, spec in ipairs(NS.specs[class] or {}) do
        if spec.name == name then return spec end
    end
end

-- Version 1: three Restoration Druid plans, and sets inside of the profiles -------------------------------------------

local OLD_PLANS = {
    ["pre-raid"] = {},
    ["tier-1"] = { Head = 280977, Shoulders = 280976, Chest = 280974, Hands = 280965, Legs = 280971 },
    ["tier-1-nonset"] = { Head = 278318, Shoulders = 279487, Chest = 278420, Hands = 278947, Legs = 278448 },
}
local OLD_PLAN_WEIGHTS = { healing = 1, spirit = 1.5, mp5 = 2, intellect = 0.7, stamina = 0.2, crit = 10, haste = 7 }

local function sameValues(a, b)
    for key, value in pairs(a) do
        if b[key] ~= value then return false end
    end
    for key, value in pairs(b) do
        if a[key] ~= value then return false end
    end
    return true
end

local function hasPoints(profile) return not Util.isEmpty(profile.adjustments) or not Util.isEmpty(profile.setPoints) end

-- Whether a plan that came with version 1 was never touched.
local function isUntouchedPlan(key, profile)
    local plan = OLD_PLANS[key]
    if not plan or hasPoints(profile) then return false end
    for stat, weight in pairs(profile.weights) do
        if weight ~= (OLD_PLAN_WEIGHTS[stat] or 0) then return false end
    end
    return sameValues(profile.plan or {}, plan)
end

local function moveSet(db, name, set)
    if SetCatalog.byName[name] then return end
    local own = db.sets[name]
        or { members = {}, bonuses = {}, class = set.class and set.class:upper(), tier = set.tier }
    for id in pairs(set.members or {}) do
        own.members[id] = true
    end
    for pieces, bonus in pairs(set.bonuses or {}) do
        own.bonuses[pieces] = own.bonuses[pieces] or { label = bonus.label, stats = bonus.stats }
    end
    db.sets[name] = own
end

local function moveSetPoints(profile, name, set)
    for pieces, bonus in pairs(set.bonuses or {}) do
        if Util.finite(bonus.points) and bonus.points ~= 0 then
            profile.setPoints[name] = profile.setPoints[name] or {}
            profile.setPoints[name][pieces] = bonus.points
        end
    end
end

local function takeSetsOutOfProfiles(db)
    db.sets = db.sets or {}
    for key, profile in pairs(db.profiles) do
        profile.setPoints = profile.setPoints or {}
        for name, set in pairs(profile.sets or {}) do
            moveSet(db, name, set)
            moveSetPoints(profile, name, set)
        end
        profile.sets = nil
        Profiles.complete(profile)
        if isUntouchedPlan(key, profile) then profile.hidden = true end
    end
    db.legacyActive, db.active = db.active, nil
end

-- Version 2: a profile for every specialization -----------------------------------------------------------------------

local function weightsChanged(profile, spec)
    local empty, same = true, true
    for stat, weight in pairs(profile.weights) do
        if weight ~= 0 then empty = false end
        if weight ~= (spec and spec.weights[stat] or 0) then same = false end
    end
    return not empty and not same
end

-- Keeps the profile of a specialization as an own one if the user changed it.
local function keepIfChanged(db, key, profile)
    local spec = legacySpecOf(profile.class, profile.spec)
    local changed = weightsChanged(profile, spec)
    db.profiles[key] = nil
    if not changed and not hasPoints(profile) and Util.isEmpty(profile.plan) then return end
    if not changed and spec then
        profile.weights = Util.copy(spec.weights)
        Profiles.complete(profile)
    end
    local isAuthors = profile.class == "DRUID" and profile.spec == "Restoration"
    profile.specID = spec and spec.id
    profile.name, profile.role, profile.spec, profile.order = profile.spec, spec and spec.role, nil, nil
    db.profiles[isAuthors and OLD_RESTO_KEY or key] = profile
end

local function addAuthorsProfile(db)
    local spec = Profiles.specOf("DRUID", 3)
    local profile = db.profiles[OLD_RESTO_KEY]
        or { class = "DRUID", role = spec.role, weights = Util.copy(spec.weights) }
    profile.name, profile.order, profile.source, profile.base = Profiles.AUTHOR_NAME, 0, spec.source, spec.name
    db.profiles[OLD_RESTO_KEY] = profile
end

local function dropReadyProfiles(db)
    for _, key in ipairs(Util.sortedKeys(db.profiles)) do
        local profile = Profiles.complete(db.profiles[key])
        if profile.hidden then
            db.profiles[key] = nil
        elseif OLD_PLANS[key] then
            profile.class = profile.class or "DRUID"
        elseif profile.spec then
            keepIfChanged(db, key, profile)
        end
    end
    for _, saved in pairs(db.chars) do
        if saved.profile == "spec-DRUID-Restoration" then saved.profile = OLD_RESTO_KEY end
        saved.auto = nil
    end
    addAuthorsProfile(db)
end

-- Version 3: the user's points were added to the calculated value -----------------------------------------------------

-- Keeps the same total, now that the points replace the calculated value.
local function includeCalculated(points, key, calculated)
    if points[key] == 0 and calculated ~= 0 then
        points[key] = nil
    elseif points[key] then
        points[key] = points[key] + calculated
    end
end

local function pointsToValues(db)
    for _, profile in pairs(db.profiles) do
        for name, points in pairs(profile.setPoints) do
            local set = SetBonuses.get(name)
            for pieces, bonus in pairs(set and set.bonuses or {}) do
                includeCalculated(points, pieces, SetBonuses.calculated(profile, bonus))
            end
        end
        for _, id in ipairs(Util.sortedKeys(profile.adjustments)) do
            local item = NS.ItemDatabase.any(id)
            includeCalculated(profile.adjustments, id, item and Stats.score(item.effect, profile) or 0)
        end
    end
end

-- Version 4: talents were read wrongly, and the profile of a group changed by merely looking at another ---------------

local function forgetTalents(db)
    for _, saved in pairs(db.chars) do
        saved.groups, saved.group, saved.last = nil, nil, nil
    end
end

-- Weights that older versions started with ----------------------------------------------------------------------------

-- Before the simulator was used to correct them, see CONTRIBUTING.md.
SavedData.oldWeights = {
    WARRIOR = {
        Arms = { weaponDps = 16.71, weaponDamage = 0, effectDamage = 3.3 },
        Fury = { hit = 16.9, haste = 17.6, weaponDps = 12.59, weaponDamage = 0, offhandDps = 2.66, effectDamage = 3 },
    },
    PALADIN = {
        Retribution = { haste = 20.67, weaponDps = 14.25, weaponDamage = 0, effectDamage = 4.8 },
    },
    HUNTER = {
        ["Beast Mastery"] = { intellect = 0.81, spirit = 0.21, mp5 = 0.66, rangedDps = 2.63, rangedDamage = 0 },
        Marksmanship = { intellect = 0.81, spirit = 0.21, mp5 = 0.66, rangedDps = 2.63, rangedDamage = 0 },
        Survival = { intellect = 0.81, spirit = 0.21, mp5 = 0.66, hit = 13.2, rangedDps = 2.63, rangedDamage = 0 },
    },
    ROGUE = {
        Assassination = { haste = 19.3, expertise = 27.7, weaponDps = 8.44, offhandDps = 4.16 },
        Combat = { haste = 17.2, expertise = 25.5, weaponDps = 10.57, weaponDamage = 0, offhandDps = 2.93 },
        Subtlety = {
            hit = 21.2,
            haste = 14.3,
            expertise = 24.2,
            weaponDps = 10.47,
            weaponDamage = 0,
            offhandDps = 2.27,
        },
    },
    PRIEST = {
        Shadow = { spellPiercing = 0, hit = 12, effectDamage = 1.8 },
    },
    SHAMAN = {
        Elemental = { spellPiercing = 0, hit = 11.8, effectDamage = 1.6 },
        Enhancement = {
            spellPiercing = 0,
            intellect = 2.21,
            haste = 25.2,
            weaponDps = 14.44,
            weaponDamage = 0,
            effectDamage = 4.5,
        },
    },
    MAGE = {
        Arcane = { spellPiercing = 0, mp5 = 0.05, hit = 18.7 },
        Fire = { spellPiercing = 0, intellect = 0.38, spirit = 0.02, mp5 = 0.05, haste = 8.4 },
        Frost = { spellPiercing = 0, intellect = 0.2, spirit = 0.02 },
    },
    WARLOCK = {
        Affliction = { spellPiercing = 0, mp5 = 0.05, haste = 7 },
        Demonology = { spellPiercing = 0, mp5 = 0.05, haste = 7 },
        Destruction = { spellPiercing = 0, mp5 = 0.05, haste = 7.4 },
    },
    DRUID = {
        Balance = { spellPiercing = 0, hit = 11.5 },
        Feral = { hit = 5.8, haste = 2.1 },
    },
}

-- Until 0.3.0-beta3 no profile had a weight for weapon damage. Weights that the user did not change get the new values.
local function updateStartingWeights(profile)
    local spec, weights = Profiles.linkSpec(profile), profile.weights
    if not spec or Util.isEmpty(weights) then return end
    if weights.effectDamage == nil then weights.effectDamage = spec.weights.effectDamage end
    if weights.weaponDamage ~= nil then return end
    local old = SavedData.oldWeights[profile.class]
    for stat, weight in pairs(old and old[spec.name] or {}) do
        if math.abs((weights[stat] or 0) - weight) < 0.001 then weights[stat] = spec.weights[stat] end
    end
    -- An own weight for the DPS already includes the damage.
    if weights.weaponDps ~= spec.weights.weaponDps then weights.weaponDamage = 0 end
    if weights.rangedDps ~= spec.weights.rangedDps then weights.rangedDamage = 0 end
end

-- Version 6: the simulated Destruction warlock deals mostly fire damage ------------------------------------------------

local OLD_DESTRUCTION = { fireDamage = 0.23, shadowDamage = 0.73, intellect = 0.43 }

local function correctDestruction(db)
    local spec = Profiles.specOf("WARLOCK", 3)
    for _, profile in pairs(db.profiles) do
        if profile.class == "WARLOCK" and profile.specID == spec.id then
            for stat, weight in pairs(OLD_DESTRUCTION) do
                if profile.weights[stat] == weight then profile.weights[stat] = spec.weights[stat] end
            end
        end
    end
end

-- Version 7: update the Holy Priest preset and identify specializations by ID.
local function updateHolyPriest(db)
    local profile = db.profiles["spec-PRIEST-Holy"]
    if not profile then return end
    local old = Profiles.complete({
        weights = { healing = 1, intellect = 0.35, spirit = 0.3, mp5 = 0.6, crit = 4.2, haste = 5 },
    })
    if not sameValues(profile.weights, old.weights) then return end
    local spec = Profiles.specOf("PRIEST", 2)
    profile.weights, profile.source = Util.copy(spec.weights), spec.source
    Profiles.complete(profile)
end

local function useSpecializationIDs(db)
    updateHolyPriest(db)
    local moved = {}
    for _, key in ipairs(Util.sortedKeys(db.profiles)) do
        local profile = db.profiles[key]
        local spec = Profiles.specOf(profile.class, profile.specID)
        if spec and (key == OLD_RESTO_KEY or key == "spec-" .. profile.class .. "-" .. spec.name) then
            local newKey = Profiles.specKey(profile.class, spec.id)
            if not db.profiles[newKey] then
                db.profiles[newKey], db.profiles[key], moved[key] = profile, nil, newKey
            end
        end
        profile.base = nil
    end
    db.legacyActive = moved[db.legacyActive] or db.legacyActive
    for _, saved in pairs(db.chars) do
        saved.profile = moved[saved.profile] or saved.profile
        for tree, key in pairs(saved.last or {}) do
            saved.last[tree] = moved[key] or key
        end
        for _, group in pairs(saved.groups or {}) do
            group.pick = moved[group.pick] or group.pick
        end
    end
end

-- Version 8: the ready Restoration profile has a shorter name ---------------------------------------------------------

local function shortenRestoName(db)
    local profile = db.profiles[Profiles.specKey("DRUID", 3)]
    if profile and profile.name == "Resto Druid" then profile.name = Profiles.AUTHOR_NAME end
end

-- Loading -------------------------------------------------------------------------------------------------------------

-- What to do with the data of the version before.
local UPGRADES = {
    [2] = takeSetsOutOfProfiles,
    [3] = dropReadyProfiles,
    [4] = pointsToValues,
    [5] = forgetTalents,
    [6] = correctDestruction,
    [7] = useSpecializationIDs,
    [8] = shortenRestoName,
}
local VERSION = 8

local function upgrade(db, from, to)
    for version = from, to do
        if (db.version or 0) < version then UPGRADES[version](db) end
    end
end

local function complete(db)
    db.sets, db.nextID = db.sets or {}, db.nextID or 1
    for name, set in pairs(db.sets) do
        SetBonuses.addKnownMembers(name, set)
    end
    for _, profile in pairs(db.profiles) do
        local legacy = not profile.specID and legacySpecOf(profile.class, profile.base)
        if legacy then profile.specID = legacy.id end
        updateStartingWeights(profile)
        Profiles.complete(profile)
        -- Older versions let the user try items on.
        profile.plan, profile.items = nil, nil
    end
end

-- Returns the saved data, ready to use. A new character starts with nil.
function SavedData.load(db)
    if type(db) ~= "table" then db = {} end
    SavedData.db = db
    db.profiles, db.chars = db.profiles or {}, db.chars or {}
    upgrade(db, 2, 3)
    complete(db)
    upgrade(db, 4, VERSION)
    db.version = VERSION
    return db
end
