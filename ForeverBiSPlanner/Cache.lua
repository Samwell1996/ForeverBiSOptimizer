local _, NS = ...
-- Results that are kept per profile until weights, points or the shown class change.
local Cache = {}
NS.Cache = Cache

local listeners = {}

function Cache.onClear(fn) table.insert(listeners, fn) end

-- Returns a function that gives the table of a profile.
function Cache.perProfile()
    local byProfile
    local function clear() byProfile = setmetatable({}, { __mode = "k" }) end
    clear()
    Cache.onClear(clear)
    return function(profile)
        byProfile[profile] = byProfile[profile] or {}
        return byProfile[profile]
    end
end

function Cache.clear()
    for _, listener in ipairs(listeners) do
        listener()
    end
end
