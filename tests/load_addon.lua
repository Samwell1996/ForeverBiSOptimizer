-- Loads the files of the addon in the order of its TOC, like the game does, and returns its namespace.
-- skip(file) leaves files out: the core tests run without a window.
return function(skip)
    unpack = unpack or table.unpack
    math.atan2 = math.atan2 or math.atan
    local NS = {}
    for line in io.lines("ForeverBiSPlanner/ForeverBiSPlanner.toc") do
        local file = line:gsub("%s+$", ""):gsub("\\", "/")
        if file:find("%.lua$") and not (skip and skip(file)) then
            assert(loadfile("ForeverBiSPlanner/" .. file))("ForeverBiSPlanner", NS)
        end
    end
    return NS
end
