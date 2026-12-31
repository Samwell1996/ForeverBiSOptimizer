local _, NS = ...
-- The sum in Character Info. It is always for the talents that are active in the game, whatever the window shows.
local Context, Equipment, Format, Outfit = NS.Context, NS.Equipment, NS.Format, NS.Outfit
local Session, Theme, Widgets = NS.Session, NS.Theme, NS.Widgets
local CharacterSum = {}
NS.CharacterSum = CharacterSum

-- Calls fn(gear) as the class of the active profile.
local function withGear(fn)
    Session.profile()
    local profile = Session.activeProfile()
    local gear = Equipment.enchantedGear(profile)
    return Context.during(profile.class or Session.class, fn, gear)
end

local function showDetails(self)
    local profile = Session.activeProfile()
    if not profile then return end
    local total, missing = withGear(Outfit.total), Equipment.worn().missing
    local _, reasons = withGear(Outfit.excess)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(profile.name)
    GameTooltip:AddDoubleLine("Items", Format.points(total.raw), 1, 1, 1, 1, 0.5, 0)
    GameTooltip:AddDoubleLine("Set bonuses", Format.points(total.bonus), 1, 1, 1, 1, 0.5, 0)
    GameTooltip:AddDoubleLine("Enchants", Format.points(total.enchants), 1, 1, 1, 1, 0.5, 0)
    Widgets.addReasons(reasons)
    if missing > 0 then GameTooltip:AddLine(missing .. " item(s) could not be read", 1, 0.25, 0.2) end
    GameTooltip:Show()
end

local function create(anchor)
    local frame = CreateFrame("Frame", nil, anchor)
    frame:SetSize(80, 20)
    frame:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -16)
    frame:SetFrameLevel(anchor:GetFrameLevel() + 5)
    frame.text = Theme.text(frame, 17, { color = Theme.colors.sum, justify = "RIGHT", bold = true })
    frame.text:SetPoint("RIGHT")
    Theme.diamond(frame, 16):SetPoint("RIGHT", frame.text, "LEFT", -4, 0)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", showDetails)
    frame:SetScript("OnLeave", Widgets.hideTooltip)
    return frame
end

function CharacterSum.draw()
    -- The game numbers trinkets from zero, so this is the lower one.
    local anchor = _G.CharacterTrinket1Slot
    if not anchor then return end
    local hasProfile = Session.activeProfile() ~= nil
    if hasProfile then
        CharacterSum.frame = CharacterSum.frame or create(anchor)
        local total = withGear(Outfit.total).total
        CharacterSum.frame.text:SetText(Format.points(total) .. (Equipment.worn().missing > 0 and "*" or ""))
    end
    if CharacterSum.frame then CharacterSum.frame:SetShown(hasProfile) end
end
