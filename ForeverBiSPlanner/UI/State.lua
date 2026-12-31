local _, NS = ...
-- What the window shows, and how its parts tell it to draw again. Window.lua fills in the functions.
local UI = {
    tab = "Gear",
    slot = "Head",
    build = "best",
    -- The slot whose best items the BiS page lists, or nil for the whole outfit.
    bisSlot = nil,
    -- Pages by the name of their tab: {create=function(panel), draw=function(page, view)}.
    pageModules = {},
}
NS.UI = UI

UI.PANEL_WIDTH, UI.BODY_HEIGHT = 582, 540

-- The pages themselves are frames in UI.pages, by the name of their tab.
function UI.openTab(tab)
    UI.tab, UI.bisSlot = tab, nil
    UI.setNotice()
    UI.refresh()
end

-- The best items for a slot, on the BiS page. nil goes back to the whole outfit.
function UI.openBisSlot(slot)
    UI.tab, UI.bisSlot = "BiS", slot
    UI.pages.BiS.list.offset = 0
    UI.setNotice()
    UI.refresh()
end

-- What is better than the item in a slot, on the Gear page.
function UI.openSlot(slot)
    local gear = UI.pages.Gear
    UI.tab, UI.slot = "Gear", slot
    gear.list.offset = 0
    gear.search:SetText("")
    UI.setNotice()
    UI.refresh()
end

-- A red line below the pages, or nothing.
function UI.setNotice(notice) UI.notice:SetText(notice or "") end

-- Call after a weight or points changed while typing: everything but the fields is drawn again.
function UI.pointsChanged()
    NS.Cache.clear()
    UI.refreshScores()
end
