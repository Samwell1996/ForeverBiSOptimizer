local _, NS = ...
-- Whose gear is looked at: the class of the shown profile, which can be another one than the player's.
local Classes = NS.Classes
local Context = { level = 60 }
NS.Context = Context

local SIDE = { Alliance = "a", Horde = "h" }

function Context.setClass(class)
    Context.class = class
    Context.dualWield = Classes.dualWield(class)
end

function Context.setup(class, faction, level)
    Context.setClass(class)
    Context.side = SIDE[faction]
    Context.level = level or 60
end

-- Runs fn as if the profile of another class was shown.
function Context.during(class, fn, ...)
    local shown = Context.class
    Context.setClass(class)
    local a, b = fn(...)
    Context.setClass(shown)
    return a, b
end
