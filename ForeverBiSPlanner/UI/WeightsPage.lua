local _, NS = ...
-- The second page: the name of the profile, and what each stat is worth. New numbers count once they are applied, which
-- also looks for the BiS again.
local Builds, Context, Stats, Theme, UI, Util, Widgets =
    NS.Builds, NS.Context, NS.Stats, NS.Theme, NS.UI, NS.Util, NS.Widgets
local colors, text = Theme.colors, Theme.text
local WeightsPage = {}
UI.pageModules.Weights = WeightsPage

local ROWS, COLUMN, ROW = 11, 297, 44
local NAME_LENGTH = 24

-- Numbers that were typed but not applied: {[profile]={[stat]=points}}.
local drafts = setmetatable({}, { __mode = "k" })

local function apply()
    local profile = NS.Session.profile()
    for stat, points in pairs(drafts[profile] or {}) do
        profile.weights[stat] = points
    end
    drafts[profile] = nil
    UI.pointsChanged()
end

local function drawApply(page, profile)
    local isChanged = not Util.isEmpty(drafts[profile])
    Widgets.choose(page.apply, isChanged)
    page.apply.label:SetText((isChanged or Builds.allReady(profile)) and "Apply" or "Comparing…")
end

local function setDraft(page, stat, points)
    local profile = NS.Session.profile()
    drafts[profile] = drafts[profile] or {}
    drafts[profile][stat] = points ~= profile.weights[stat] and points or nil
    drawApply(page, profile)
end

function WeightsPage.create(panel)
    local page = CreateFrame("Frame", nil, panel)
    page:SetAllPoints()
    page.name = Widgets.edit(page, 285, 42)
    page.name:SetPoint("TOPLEFT")
    page.name:SetMaxLetters(NAME_LENGTH)
    page.name:SetScript("OnTextChanged", function(self, byUser)
        local name = Util.trim(self:GetText())
        if not byUser or name == "" then return end
        NS.Session.profile().name = name
        NS.ProfileBar.draw()
    end)
    -- Window.lua does not overwrite a field with this method while it is typed in.
    function page.name:SetValue(name)
        self:ClearFocus()
        self:SetText(name)
        self:SetCursorPosition(0)
    end
    page.note = text(page, 12, { color = colors.muted, width = 165 })
    page.note:SetPoint("LEFT", page.name, "RIGHT", 14, 0)
    page.apply = Widgets.button(page, 106, 42, "Apply", apply)
    page.apply:SetPoint("TOPRIGHT")
    page.groups = {}
    return page
end

local function createField(page, group, stat, index)
    local row = CreateFrame("Frame", nil, group)
    row:SetSize(285, 38)
    row:SetPoint("TOPLEFT", math.floor((index - 1) / ROWS) * COLUMN, -56 - ((index - 1) % ROWS) * ROW)
    Theme.shape(row, "Fill12", colors.row)
    local label = text(row, 14)
    label:SetPoint("LEFT", 14, 0)
    label:SetText(stat.label)
    local field = Widgets.number(row, 80, 30, function(points) setDraft(page, stat.key, points) end)
    field:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        apply()
    end)
    field:SetPoint("RIGHT", -4, 0)
    return field
end

-- One group of fields per class: a profile can be made for any class.
local function groupFor(page, class)
    local group = page.groups[class]
    if group then return group end
    group = CreateFrame("Frame", nil, page)
    group:SetAllPoints()
    group.fields = {}
    for i, stat in ipairs(Stats.usedBy(class)) do
        group.fields[stat.key] = createField(page, group, stat, i)
    end
    page.groups[class] = group
    return group
end

function WeightsPage.draw(page, view)
    local profile = view.profile
    drawApply(page, profile)
    if not view.isFull then return end
    local group, draft = groupFor(page, Context.class), drafts[profile] or {}
    for _, other in pairs(page.groups) do
        other:SetShown(other == group)
    end
    page.fields = group.fields
    page.name:SetValue(profile.name)
    page.note:SetText(
        profile.source and "Starting numbers from " .. profile.source .. "." or "Set what each stat is worth to you."
    )
    for stat, field in pairs(group.fields) do
        field:SetValue(draft[stat] or profile.weights[stat] or 0)
    end
end
