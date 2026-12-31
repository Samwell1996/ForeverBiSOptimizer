local _, NS = ...
-- Which profile scores the gear with the primary (1) and the secondary (2) talents of a character. Saved per character:
--   {group=the active one, groups={[1 or 2]={tree=talent tree with the most points, pick=key the user chose}},
--    last={[tree]=key of the profile that was made or picked last for a tree}}
local Profiles = NS.Profiles
local TalentProfiles = {}
NS.TalentProfiles = TalentProfiles

-- The talent tree a profile was made for, if any. Bear shares the tree of Feral.
local function treeOf(profile, class)
    if not profile or profile.class ~= class or not profile.base then return nil end
    for i, spec in ipairs(NS.specs[class] or {}) do
        if spec.name == profile.base then return spec.tree or i end
    end
end

-- Before version 4 there was one profile per character. One without a specialization was a choice.
local function convertSingleProfile(db, saved)
    if not saved.profile then return end
    local profile = db.profiles[saved.profile]
    local tree = treeOf(profile, profile and profile.class)
    if tree then
        saved.last = { [tree] = saved.profile }
    else
        saved.groups[1] = { pick = saved.profile }
    end
    saved.profile = nil
end

local function savedFor(db, char)
    local saved = db.chars[char]
    if not saved then
        saved = { profile = db.legacyActive }
        db.chars[char], db.legacyActive = saved, nil
    end
    saved.groups = saved.groups or {}
    convertSingleProfile(db, saved)
    return saved
end

local function groupOf(saved, group)
    group = group or saved.group or 1
    saved.groups[group] = saved.groups[group] or {}
    return saved.groups[group]
end

-- The key of the profile that belongs to a talent tree, or of the first one if there is none.
local function keyForTree(db, char, class, tree)
    local keys, last = Profiles.visible(db, class, char), db.chars[char].last
    if not tree then return keys[1] end
    local lastKey = last and last[tree]
    if lastKey and treeOf(db.profiles[lastKey], class) == tree then return lastKey end
    for _, key in ipairs(keys) do
        if treeOf(db.profiles[key], class) == tree then return key end
    end
    return keys[1]
end

-- The profile for a talent group, the active one by default: the user's pick, or else the one that belongs to its
-- talents. Returns the profile, its key and whether it was picked, or nil if the class has no profile.
function TalentProfiles.active(db, char, class, group)
    local own = groupOf(savedFor(db, char), group)
    local picked = own.pick ~= nil and Profiles.isUsable(db.profiles[own.pick], class, char)
    local key = picked and own.pick or keyForTree(db, char, class, own.tree)
    return key and db.profiles[key], key, picked
end

-- From now on the profile is used for its talents.
function TalentProfiles.remember(db, char, class, key)
    local saved, tree = savedFor(db, char), treeOf(db.profiles[key], class)
    if not tree then return end
    saved.last = saved.last or {}
    saved.last[tree] = key
end

-- Use a profile for a talent group, or the one that belongs to its talents if key is nil.
function TalentProfiles.assign(db, char, class, group, key)
    groupOf(savedFor(db, char), group).pick = key
    if key then TalentProfiles.remember(db, char, class, key) end
end

-- A profile that was removed is picked no more.
function TalentProfiles.forget(db, key)
    for _, saved in pairs(db.chars) do
        for _, own in pairs(saved.groups or {}) do
            if own.pick == key then own.pick = nil end
        end
    end
end

-- Call with the talent tree of each group and the active group. A pick ends when its talents change to another tree.
-- Returns true if anything changed.
function TalentProfiles.follow(db, char, trees, active)
    local saved = savedFor(db, char)
    local changed = (saved.group or 1) ~= active
    for group = 1, 2 do
        local own, tree = groupOf(saved, group), trees[group]
        if tree and own.tree ~= tree then
            if own.tree then own.pick = nil end
            own.tree, changed = tree, true
        end
    end
    saved.group = active
    return changed
end
