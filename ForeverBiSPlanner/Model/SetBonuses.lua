local _, NS = ...
-- Which item sets concern a character, and what their bonuses are worth.
local Context, SetCatalog, Stats, Util = NS.Context, NS.SetCatalog, NS.Stats, NS.Util
local SetBonuses = {}
NS.SetBonuses = SetBonuses

-- Sets ----------------------------------------------------------------------------------------------------------------

-- Sets that are not built in are learned from tooltips and kept in the saved data.
local function learnedSets() return NS.SavedData.db and NS.SavedData.db.sets or {} end

function SetBonuses.get(name) return SetCatalog.byName[name] or learnedSets()[name] end

local function concerns(set)
    local class, side = Context.class, Context.side
    if side and set.side and set.side ~= side then return false end
    if not class then return true end
    return (not set.class or set.class == class) and (not set.classes or set.classes[class] ~= nil)
end

-- Calls fn(name, set) for the sets of the shown class.
function SetBonuses.each(fn)
    for name, set in pairs(SetCatalog.byName) do
        if concerns(set) then fn(name, set) end
    end
    for name, set in pairs(learnedSets()) do
        if not SetCatalog.byName[name] and concerns(set) then fn(name, set) end
    end
end

-- A set learned from one tooltip gets all its members from the database.
function SetBonuses.addKnownMembers(name, set)
    for _, id in ipairs(SetCatalog.otherMembers[name] or {}) do
        set.members[id] = true
    end
end

-- Whether a set was made for the profile's role. Sets learned from tooltips have no known role.
function SetBonuses.suits(profile, set)
    return not profile.role or not set.shown or set.shown.ANY ~= nil or set.shown[profile.role] ~= nil
end

-- Bonuses -------------------------------------------------------------------------------------------------------------

-- What the weights say a bonus is worth. The simulator's number is used for one that is no plain stat.
function SetBonuses.calculated(profile, bonus)
    local score = Stats.score(bonus.stats, profile)
    if profile.sim and bonus.sim then
        return score + (bonus.sim[profile.sim] or 0) * (profile.weights.effectDamage or 0)
    end
    return score + Stats.score(bonus.effect, profile)
end

function SetBonuses.userPoints(profile, name, pieces) return profile.setPoints[name] and profile.setPoints[name][pieces] end

-- The user's number for a bonus replaces the calculated one.
function SetBonuses.value(profile, name, pieces, bonus)
    local points = SetBonuses.userPoints(profile, name, pieces)
    return Util.finite(points) and points or SetBonuses.calculated(profile, bonus)
end

-- A bonus that no stat describes, such as a shorter cooldown, is worth nothing until the user gives it points.
function SetBonuses.needsPoints(profile, name, pieces, bonus)
    if SetBonuses.userPoints(profile, name, pieces) then return false end
    if not Util.isEmpty(bonus.stats) or not Util.isEmpty(bonus.effect) or profile.sim and bonus.sim then
        return false
    end
    local label = bonus.label or ""
    return not label:find("All Resistances", 1, true) and not label:find("^When struck")
end
