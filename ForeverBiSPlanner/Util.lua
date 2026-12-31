local _, NS = ...
-- Small helpers that know nothing about the game.
local Util = {}
NS.Util = Util

function Util.copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, inner in pairs(value) do
        out[key] = Util.copy(inner)
    end
    return out
end

function Util.finite(x) return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge end

function Util.clamp(n, low, high) return math.max(low, math.min(high, n)) end

function Util.isEmpty(t) return next(t or {}) == nil end

function Util.contains(t, wanted)
    for _, value in pairs(t or {}) do
        if value == wanted then return true end
    end
    return false
end

function Util.sortedKeys(t)
    local keys = {}
    for key in pairs(t or {}) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

function Util.trim(text) return text:match("^%s*(.-)%s*$") end

-- A table that answers with the fields of another one where it has none of its own.
function Util.inherit(own, base) return setmetatable(own, { __index = base }) end
