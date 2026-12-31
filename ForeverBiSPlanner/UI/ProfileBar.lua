local _, NS = ...
-- The top of the window: a button per profile, "+", and which profiles go with the primary and secondary talents.
local Format, ProfileDialog, Profiles, SavedData, Session =
    NS.Format, NS.ProfileDialog, NS.Profiles, NS.SavedData, NS.Session
local Talents, Theme, UI, Widgets = NS.Talents, NS.Theme, NS.UI, NS.Widgets
local colors, tint = Theme.colors, Theme.tint
local ProfileBar = {}
NS.ProfileBar = ProfileBar

local LEFT, TOP, ROW, GAP = 22, 18, 52, 10
local PLUS_WIDTH = 44
-- Room for the close button.
local RIGHT = 76

-- Profiles ------------------------------------------------------------------------------------------------------------

local function createButton()
    local button = Widgets.button(UI.frame, 60, 44)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnLeave", Widgets.hideTooltip)
    return button
end

local function drawPlus(button)
    button.label:SetText("+")
    Theme.setFont(button.label, 20, true)
    Widgets.choose(button, false, colors.accent)
    button:SetScript("OnEnter", function(self) Widgets.showHint(self, "New profile") end)
    button:SetScript("OnClick", function()
        Widgets.hideTooltip()
        ProfileDialog.askClass()
    end)
end

local function drawProfile(button, key, isShown)
    local profile = SavedData.db.profiles[key]
    button.label:SetText(profile.name)
    Theme.setFont(button.label, 14, true)
    Widgets.choose(button, isShown, Theme.classColor(profile.class))
    button:SetScript("OnEnter", function(self)
        local canRemove = Profiles.canRemove(SavedData.db, key, Session.class)
        Widgets.showHint(self, canRemove and "Right-click to rename or delete" or "Right-click to rename")
    end)
    button:SetScript("OnClick", function(_, mouse)
        Widgets.hideTooltip()
        if mouse == "RightButton" then
            ProfileDialog.edit(key)
        else
            Session.view(key)
            UI.setNotice()
            UI.refresh()
        end
    end)
end

-- Returns the height that the buttons need: they wrap into more rows.
local function drawButtons(shownKey)
    local keys = Session.visibleProfiles()
    local x, y = LEFT, TOP
    for i = 1, math.max(#keys + 1, #UI.profiles) do
        UI.profiles[i] = UI.profiles[i] or createButton()
        local button, key = UI.profiles[i], keys[i]
        button:SetShown(i <= #keys + 1)
        if i <= #keys + 1 then
            if key then
                drawProfile(button, key, key == shownKey)
            else
                drawPlus(button)
            end
            local width = math.max(PLUS_WIDTH, math.ceil(button.label:GetStringWidth() or 0) + 40)
            if x + width > UI.WIDTH - RIGHT then
                x, y = LEFT, y + ROW
            end
            button:SetWidth(key and width or PLUS_WIDTH)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", x, -y)
            x = x + width + GAP
        end
    end
    return y + 50
end

-- Talents -------------------------------------------------------------------------------------------------------------

function ProfileBar.createTalents(parent, group)
    local button = Widgets.button(parent, 60, 32, "", function()
        Widgets.hideTooltip()
        ProfileDialog.askTalents(group)
    end)
    button.press = nil
    Theme.setFont(button.label, 12)
    -- Next to the active talents.
    button.dot = Theme.shape(button, "Fill12", colors.green)
    button.dot:ClearAllPoints()
    button.dot:SetSize(8, 8)
    button.dot:SetPoint("LEFT", 12, 0)
    button:SetScript("OnEnter", function(self)
        local points = Session.talents.points[group]
        Widgets.showHint(
            self,
            Format.talentGroup(group)
                .. " talents"
                .. (points and " " .. table.concat(points, "/") or "")
                .. (group == Session.talents.active and ", active now" or "")
                .. ".\nClick to choose the profile that scores your gear with them."
        )
    end)
    button:SetScript("OnLeave", Widgets.hideTooltip)
    return button
end

local function drawTalents()
    -- Secondary talents are left out until the character has them.
    local hasSecondary, x = Talents.hasSecondary(Session.talents), LEFT
    for group = 2, 1, -1 do
        local button, profile = UI.talents[group], Session.activeProfile(group)
        local isShown = profile ~= nil and (group == 1 or hasSecondary)
        button:SetShown(isShown)
        if isShown then
            local isActive = group == Session.talents.active
            button.label:SetText(Format.talentGroup(group) .. Format.DOT .. profile.name)
            button.label:ClearAllPoints()
            button.label:SetPoint("CENTER", isActive and 7 or 0, 0)
            button.dot:SetShown(isActive)
            local width = math.ceil(button.label:GetStringWidth() or 60) + (isActive and 40 or 26)
            button:SetWidth(width)
            button:ClearAllPoints()
            button:SetPoint("TOPRIGHT", -x, -6)
            x = x + width + 8
            Widgets.paint(
                button,
                isActive and Theme.mix(colors.slot, colors.accent, 0.28) or colors.slot,
                isActive and colors.white or colors.muted
            )
            tint(button.edge, colors.accent, 0.8)
        end
    end
end

-- Draws everything above the pages, which move down if the profiles need more rows.
function ProfileBar.draw()
    local profile, key = Session.profile()
    Theme.setAccent(profile and profile.class or Session.class)
    UI.layout(drawButtons(key))
    drawTalents()
end
