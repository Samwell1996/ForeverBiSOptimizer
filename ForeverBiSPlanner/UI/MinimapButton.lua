local _, NS = ...
-- The button at the minimap that opens the window.
local SavedData, Theme, UI, Widgets = NS.SavedData, NS.Theme, NS.UI, NS.Widgets
local MinimapButton = {}
NS.MinimapButton = MinimapButton

local DEFAULT_ANGLE = 225

local function place(button)
    local angle = math.rad(SavedData.db.minimapAngle or DEFAULT_ANGLE)
    local x = math.cos(angle) * (Minimap:GetWidth() / 2 + 5)
    local y = math.sin(angle) * (Minimap:GetHeight() / 2 + 5)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function followCursor(button)
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local centerX, centerY = Minimap:GetCenter()
    SavedData.db.minimapAngle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
    place(button)
end

function MinimapButton.create()
    if not Minimap or MinimapButton.frame then return end
    local button = CreateFrame("Button", "ForeverBiSPlannerMinimapButton", Minimap)
    MinimapButton.frame = button
    button:SetSize(32, 32)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture(Theme.media .. "Logo")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function() UI.toggle() end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", followCursor) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Forever BiS Optimizer")
        GameTooltip:AddLine("Click to open. Drag to move.", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", Widgets.hideTooltip)
    place(button)
end
