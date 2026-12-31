local addonName, NS = ...
-- Starts the addon and passes the events of the game on.
local CharacterSum, Equipment, MinimapButton, SavedData = NS.CharacterSum, NS.Equipment, NS.MinimapButton, NS.SavedData
local Session, SpecRanking, TooltipCard, UI = NS.Session, NS.SpecRanking, NS.TooltipCard, NS.UI

-- Many events come at once, and some before the data they tell about.
local REFRESH_DELAY, LATE_DATA_DELAY = 0.3, 2
local PREPARE_INTERVAL = 0.1

-- Refreshing ----------------------------------------------------------------------------------------------------------

local isPending = false
local function refreshSoon()
    if isPending or not Session.ready then return end
    isPending = true
    C_Timer.After(REFRESH_DELAY, function()
        isPending = false
        Equipment.forget()
        Session.followTalents()
        CharacterSum.draw()
        if UI.isOpen() then UI.refresh(true) end
    end)
end

local function refreshTwice()
    refreshSoon()
    C_Timer.After(LATE_DATA_DELAY, refreshSoon)
end

local isPreparing = false
-- Ranks the items for every specialization in the background, a little at a time.
local function prepareRankings()
    if isPreparing then return end
    isPreparing = true
    C_Timer.NewTicker(PREPARE_INTERVAL, function(ticker)
        if InCombatLockdown and InCombatLockdown() then return end
        if not SpecRanking.prepare() then ticker:Cancel() end
    end)
end

-- Chat commands -------------------------------------------------------------------------------------------------------

-- For bug reports: what the game says about the talents.
local function printTalents()
    local talents = NS.Talents.read()
    for group = 1, 2 do
        local profile, points = Session.activeProfile(group), talents.points[group]
        print(
            ("Forever BiS Optimizer: talents %d%s, points %s, profile %s"):format(
                group,
                group == talents.active and " (active)" or "",
                points and table.concat(points, "/") or "unknown",
                profile and profile.name or "none"
            )
        )
    end
end

SLASH_FOREVERBISOPTIMIZER1 = "/fbo"
SLASH_FOREVERBISOPTIMIZER2 = "/foreverbisoptimizer"
SlashCmdList.FOREVERBISOPTIMIZER = function(command)
    if command == "talents" then
        printTalents()
    else
        UI.toggle()
    end
end

-- Events --------------------------------------------------------------------------------------------------------------

local function watchTooltips()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, TooltipCard.onItem)
    elseif GameTooltip then
        GameTooltip:HookScript("OnTooltipSetItem", function(tooltip) TooltipCard.onItem(tooltip) end)
    end
end

local on = {}

function on.PLAYER_ENTERING_WORLD()
    Session.start()
    MinimapButton.create()
    refreshSoon()
    prepareRankings()
end

function on.PLAYER_EQUIPMENT_CHANGED() refreshSoon() end

function on.PLAYER_LEVEL_UP(level)
    Session.setLevel(level)
    refreshTwice()
end

function on.GET_ITEM_INFO_RECEIVED()
    if UI.isOpen() or Equipment.isIncomplete() then refreshSoon() end
end

-- The points can arrive after the event.
for _, event in ipairs({
    "PLAYER_TALENT_UPDATE",
    "TRAIT_CONFIG_UPDATED",
    "TRAIT_CONFIG_LIST_UPDATED",
    "ACTIVE_TALENT_GROUP_CHANGED",
    "PLAYER_SPECIALIZATION_CHANGED",
    "CHARACTER_POINTS_CHANGED",
}) do
    on[event] = refreshTwice
end

local frame = CreateFrame("Frame")

function on.ADDON_LOADED(name)
    if name ~= addonName then return end
    frame:UnregisterEvent("ADDON_LOADED")
    ForeverBiSPlannerDB = SavedData.load(ForeverBiSPlannerDB)
    watchTooltips()
    -- Not every client knows all of the events.
    for event in pairs(on) do
        if event ~= "ADDON_LOADED" then pcall(frame.RegisterEvent, frame, event) end
    end
    if CharacterFrame then
        CharacterFrame:HookScript("OnShow", function()
            Session.followTalents()
            CharacterSum.draw()
        end)
    end
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, ...) on[event](...) end)
