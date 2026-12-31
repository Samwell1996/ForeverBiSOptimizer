local _, NS = ...
-- Keeps the outfits that were found in the saved profile, so that they are there at once the next time. They belong to
-- the numbers they were found with: after any change they are searched again.
local Context, SavedData, Util = NS.Context, NS.SavedData, NS.Util
local BuildStore = {}
NS.BuildStore = BuildStore

local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
-- Another version can have other items or another search. Raise SEARCH for a change within a version.
local SEARCH = 3
local ADDON_VERSION = getMetadata and getMetadata("ForeverBiSPlanner", "Version") or ""

local function addNumbers(out, numbers)
    for _, key in ipairs(Util.sortedKeys(numbers)) do
        out[#out + 1] = ("%s=%.10g"):format(key, numbers[key])
    end
end

-- Everything that the best outfit depends on, as one text.
local function fingerprint(profile)
    local out = {
        ADDON_VERSION,
        SEARCH,
        Context.class or "",
        Context.side or "",
        Context.level,
        profile.specID or "",
        profile.role or "",
    }
    addNumbers(out, profile.weights)
    addNumbers(out, profile.adjustments)
    for _, set in ipairs(Util.sortedKeys(profile.setPoints)) do
        out[#out + 1] = set
        addNumbers(out, profile.setPoints[set])
    end
    -- A set that is learned later can bring a bonus.
    for _, set in ipairs(Util.sortedKeys(SavedData.db and SavedData.db.sets)) do
        out[#out + 1] = set
    end
    return table.concat(out, ";")
end

-- builds: {[kind]=outfit, or false if there is none}
function BuildStore.save(profile, builds, kinds)
    local saved = { fingerprint = fingerprint(profile) }
    for _, kind in ipairs(kinds) do
        local build = builds[kind]
        saved[kind] = build and { plan = Util.copy(build.plan), set = build.set, need = build.need } or false
    end
    profile.outfits = saved
end

-- {[kind]={plan=, set=, need=}, or false if there is none}, or nil if they were found with other numbers.
function BuildStore.load(profile)
    local saved = profile.outfits
    if saved and saved.fingerprint == fingerprint(profile) then return saved end
end
