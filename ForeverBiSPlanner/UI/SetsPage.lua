local _, NS = ...
-- The third page: the sets for the profile, and what their bonuses are worth.
local Doll, SetBonuses, Theme, UI, Util, Widgets = NS.Doll, NS.SetBonuses, NS.Theme, NS.UI, NS.Util, NS.Widgets
local colors, text = Theme.colors, Theme.text
local SetsPage = {}
UI.pageModules.Sets = SetsPage

local WIDTH = UI.PANEL_WIDTH
local VISIBLE, ROW = 5, 43
local MOST_BONUSES, BONUS_ROW = 6, 42

-- Creating ------------------------------------------------------------------------------------------------------------

local function createSetRow(list)
    local row = Widgets.button(list, WIDTH, 38)
    row.press = nil
    row.line = Theme.shape(row, "Line12", colors.accent, "BORDER")
    row.tier = text(row, 12, { color = colors.muted, bold = true })
    row.tier:SetPoint("LEFT", 14, 0)
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", 60, 0)
    row.count = text(row, 13, { color = colors.muted, justify = "RIGHT", bold = true })
    row.count:SetPoint("RIGHT", -14, 0)
    return row
end

local function setUserPoints(pieces, points)
    local all = NS.Session.profile().setPoints
    all[UI.setName] = all[UI.setName] or {}
    all[UI.setName][pieces] = points
    UI.pointsChanged()
end

local function createBonusRow(page)
    local row = CreateFrame("Frame", nil, page)
    row:SetSize(WIDTH, BONUS_ROW)
    local badge = CreateFrame("Frame", nil, row)
    badge:SetSize(26, 26)
    badge:SetPoint("LEFT")
    row.badge = Theme.shape(badge, "Fill12", colors.slot)
    row.need = text(badge, 13, { justify = "CENTER", bold = true })
    row.need:SetPoint("CENTER")
    row.label = text(row, 13, { width = 450 })
    row.label:SetPoint("LEFT", 38, 0)
    row.points = Widgets.number(
        row,
        68,
        36,
        function(points, isEmpty) setUserPoints(row.pieces, not isEmpty and points or nil) end
    )
    row.points:SetPoint("RIGHT")
    return row
end

function SetsPage.create(panel)
    local page = CreateFrame("Frame", nil, panel)
    page:SetAllPoints()
    page.list = Widgets.list(page, WIDTH, VISIBLE, ROW, createSetRow)
    page.list:SetPoint("TOPLEFT", 0, 0)
    page.title = text(page, 18, { bold = true })
    page.title:SetPoint("TOPLEFT", 0, -270)
    page.head = text(page, 12, { color = colors.muted, justify = "RIGHT" })
    page.head:SetPoint("TOPRIGHT", 0, -276)
    page.head:SetText("Points")
    page.bonuses = {}
    for i = 1, MOST_BONUSES do
        page.bonuses[i] = createBonusRow(page)
    end
    return page
end

-- Drawing -------------------------------------------------------------------------------------------------------------

-- Only sets made for the profile's role, plus any whose bonus is already part of the total. Sets that were learned from
-- tooltips can be anyone's, so they are listed while a piece is worn.
local function listedSets(view)
    local names = {}
    SetBonuses.each(function(name, set)
        local worn = view.total.counts[name] or 0
        local isMade = set.shown and SetBonuses.suits(view.profile, set)
        if isMade or worn >= (set.shown and 2 or 1) then names[#names + 1] = name end
    end)
    table.sort(names, function(a, b)
        local first, second = SetBonuses.get(a).order or math.huge, SetBonuses.get(b).order or math.huge
        if first ~= second then return first < second end
        return a < b
    end)
    return names
end

local function drawSetRow(row, name, view)
    local set, worn, size = SetBonuses.get(name), view.total.counts[name] or 0, 0
    for _ in pairs(Doll.setPieces(set, view.profile)) do
        size = size + 1
    end
    Widgets.select(row, name == UI.setName)
    row.tier:SetText(set.tier or "")
    row.label:SetText(name)
    row.count:SetText(worn .. " / " .. size)
    row.count:SetTextColor(unpack(worn > 0 and colors.green or colors.muted))
    row:SetScript("OnClick", function()
        UI.setName = name
        UI.refresh()
    end)
end

-- Returns the height of the row.
local function drawBonusRow(row, pieces, bonus, view)
    local profile, isActive = view.profile, (view.total.counts[UI.setName] or 0) >= pieces
    row.pieces = pieces
    row.need:SetText(pieces)
    row.need:SetTextColor(unpack(isActive and colors.green or colors.muted))
    Theme.tint(row.badge, isActive and colors.darkGreen or colors.slot)
    row.label:SetText(bonus.label or "")
    row.label:SetTextColor(unpack(isActive and colors.white or colors.soft))
    if view.isFull then
        local isOpen = SetBonuses.needsPoints(profile, UI.setName, pieces, bonus)
        row.points:SetValue(
            SetBonuses.userPoints(profile, UI.setName, pieces),
            not isOpen and SetBonuses.calculated(profile, bonus) or nil
        )
    end
    local height = math.max(BONUS_ROW, (row.label:GetStringHeight() or 16) + 8)
    row:SetHeight(height)
    return height
end

function SetsPage.draw(page, view)
    local names = listedSets(view)
    if not Util.contains(names, UI.setName) then UI.setName = names[1] end
    page.list:SetData(names, function(row, name) drawSetRow(row, name, view) end)
    -- The bonuses follow right under the list.
    local set = SetBonuses.get(UI.setName or "")
    local top = math.min(VISIBLE, #names) * ROW + 12
    page.title:SetPoint("TOPLEFT", 0, -top)
    page.title:SetText(UI.setName or "")
    page.head:SetPoint("TOPRIGHT", 0, -top - 6)
    page.head:SetShown(set ~= nil)
    local thresholds, y = Util.sortedKeys(set and set.bonuses), top + 34
    for i, row in ipairs(page.bonuses) do
        local pieces = thresholds[i]
        row:SetShown(pieces ~= nil)
        if pieces then
            local height = drawBonusRow(row, pieces, set.bonuses[pieces], view)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            y = y + height + 4
        end
    end
end
