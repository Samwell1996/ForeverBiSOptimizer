local _, NS = ...
-- Long work in small pieces, so that the game never has to wait for it. One job at a time.
local Background = {}
NS.Background = Background

-- How long a job may work in one frame.
local MILLISECONDS = 10

local job, startedAt
NS.Cache.onClear(function() job = nil end)

-- Long work calls this often. It pauses only in the background, and only when its time in this frame is up.
function Background.rest()
    if not job or coroutine.running() ~= job then return end
    if debugprofilestop and debugprofilestop() - startedAt < MILLISECONDS then return end
    coroutine.yield()
end

-- Goes on with the job for one frame. If there is none it starts with work().
function Background.step(work)
    if not job or coroutine.status(job) == "dead" then job = coroutine.create(work) end
    startedAt = debugprofilestop and debugprofilestop()
    local ok, err = coroutine.resume(job)
    if not ok then
        job = nil
        error(err)
    end
end
