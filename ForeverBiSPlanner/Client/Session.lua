local _, NS = ...
-- The character that is played, its talents, and the profile that the window shows.
local Cache, Context, ItemReader, SavedData = NS.Cache, NS.Context, NS.ItemReader, NS.SavedData
local Profiles, TalentProfiles = NS.Profiles, NS.TalentProfiles
local Session = { talents = { trees = {}, points = {}, active = 1 } }
NS.Session = Session

-- Call when the character enters the world.
function Session.start()
    local _, class = UnitClass("player")
    Session.class, Session.char = class, UnitGUID("player")
    Session.ready = Session.class ~= nil and Session.char ~= nil
    Session.setLevel(UnitLevel("player"))
    if Session.ready then Profiles.seed(SavedData.db, class) end
end

-- The next profile() offers the items for the new level.
function Session.setLevel(level)
    Session.level, Context.class = level, nil
end

-- Items and sets follow the class of the shown profile, which can be made for another class.
local function showClass(class)
    if Context.class == class then return end
    Context.setup(class, UnitFactionGroup("player"), Session.level)
    Cache.clear()
    ItemReader.clear()
    NS.Equipment.forget()
end

-- The profile for a talent group, the active one by default: see TalentProfiles.active.
function Session.activeProfile(group)
    if not Session.ready then return nil end
    return TalentProfiles.active(SavedData.db, Session.char, Session.class, group)
end

function Session.visibleProfiles() return Profiles.visible(SavedData.db, Session.class, Session.char) end

-- Looks at a profile without using it for the talents. nil goes back to the active one.
function Session.view(key) Session.viewed = key end

-- The profile that the window shows and its key: the viewed one, or the one for the active talents.
function Session.profile()
    if not Session.ready then return nil end
    local profile, key = Session.activeProfile()
    local viewed = SavedData.db.profiles[Session.viewed or ""]
    if viewed then
        profile, key = viewed, Session.viewed
    end
    showClass(profile and profile.class or Session.class)
    return profile, key
end

-- Reads the talents. When they changed, the window goes back to the active profile.
function Session.followTalents()
    if not Session.ready then return end
    local talents = NS.Talents.read()
    Session.talents = talents
    if TalentProfiles.follow(SavedData.db, Session.char, talents.trees, talents.active) then Session.view(nil) end
end
