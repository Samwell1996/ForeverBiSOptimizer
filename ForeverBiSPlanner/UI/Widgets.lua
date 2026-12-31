local _, NS = ...
-- The building blocks of the window: buttons, fields, lists, icons and tooltips. They know nothing about the pages.
local Format, Theme, Util = NS.Format, NS.Theme, NS.Util
local colors, mix, shape, text, tint = Theme.colors, Theme.mix, Theme.shape, Theme.text, Theme.tint
local Widgets = {}
NS.Widgets = Widgets

-- Tooltips ------------------------------------------------------------------------------------------------------------

function Widgets.hideTooltip() GameTooltip:Hide() end

function Widgets.showHint(owner, hint, anchor)
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_BOTTOM")
    GameTooltip:AddLine(hint, 1, 1, 1)
    GameTooltip:Show()
end

-- Red lines that say why something has fewer points.
function Widgets.addReasons(reasons)
    for _, line in ipairs(reasons or {}) do
        GameTooltip:AddLine(line, 1, 0.42, 0.38, true)
    end
end

function Widgets.showItem(owner, id)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. id)
    if owner.enchant then GameTooltip:AddLine(owner.enchant, 1, 1, 1, true) end
    Widgets.addReasons(owner.reasons)
    GameTooltip:Show()
end

-- Buttons -------------------------------------------------------------------------------------------------------------

-- Fills a button, lighter at the top and darker at the bottom.
function Widgets.paint(button, color, ink)
    tint(button.bg, color)
    if button.bg.SetGradient and CreateColor then
        local bright = math.max(color[1], color[2], color[3])
        local low = mix(color, colors.black, 0.14)
        local high = mix(color, colors.pureWhite, 0.02 + 0.1 * bright)
        button.bg:SetGradient(
            "VERTICAL",
            CreateColor(low[1], low[2], low[3], 1),
            CreateColor(high[1], high[2], high[3], 1)
        )
    end
    button.label:SetTextColor(unpack(ink or colors.white))
end

function Widgets.button(parent, width, height, label, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.bg = shape(button, "Fill12", colors.slot)
    shape(button, "Fill12", colors.pureWhite, "HIGHLIGHT", 0.06)
    button.edge = shape(button, "Line12", colors.accent, "HIGHLIGHT", 0.8)
    button.label = text(button, 14, { justify = "CENTER", bold = true })
    button.label:SetPoint("CENTER")
    button.label:SetText(label or "")
    -- The label moves a little while the button is held.
    button.press = true
    button:SetScript("OnMouseDown", function(self)
        if self.press then self.label:SetPoint("CENTER", 0, -1) end
    end)
    button:SetScript("OnMouseUp", function(self)
        if self.press then self.label:SetPoint("CENTER", 0, 0) end
    end)
    Widgets.paint(button, colors.slot)
    button:SetScript("OnClick", onClick)
    return button
end

-- The chosen button is filled with its color, the others only carry a hint of it.
function Widgets.choose(button, isChosen, color)
    local base = color or colors.accent
    tint(button.edge, base, 0.8)
    if isChosen then
        Widgets.paint(button, base, colors.ink)
    elseif color then
        Widgets.paint(button, mix(colors.slot, color, 0.13), mix(color, colors.white, 0.25))
    else
        Widgets.paint(button, colors.slot)
    end
end

-- A card or row of which one is selected; needs button.line.
function Widgets.select(button, isSelected)
    Widgets.paint(button, isSelected and mix(colors.row, colors.accent, 0.16) or colors.row)
    button.line:SetShown(isSelected)
    tint(button.line, colors.accent)
end

-- Fields --------------------------------------------------------------------------------------------------------------

local function unfocus(self) self:ClearFocus() end

function Widgets.edit(parent, width, height)
    local field = CreateFrame("EditBox", nil, parent)
    field:SetSize(width, height or 44)
    field:SetAutoFocus(false)
    Theme.setFont(field, 14)
    field:SetTextColor(unpack(colors.white))
    field:SetTextInsets(14, 14, 0, 0)
    shape(field, "Fill12", colors.input)
    field.line = shape(field, "Line12", colors.line, "BORDER")
    field:SetScript("OnEscapePressed", unfocus)
    field:SetScript("OnEnterPressed", unfocus)
    field:SetScript("OnEditFocusGained", function(self) tint(self.line, colors.accent) end)
    field:SetScript("OnEditFocusLost", function(self) tint(self.line, colors.line) end)
    return field
end

-- The number in a field: an empty one is 0, and a comma is a point.
local function readNumber(field)
    local raw = field:GetText():gsub(",", "."):gsub("[%s%?]", "")
    return raw == "" and 0 or tonumber(raw), raw == ""
end

-- A field that calls onChange(number, isEmpty) while a number is typed.
function Widgets.number(parent, width, height, onChange)
    local field = Widgets.edit(parent, width, height)
    field:SetJustifyH("RIGHT")
    field:SetScript("OnTextChanged", function(self, byUser)
        if not byUser then return end
        local n, isEmpty = readNumber(self)
        local isValid = Util.finite(n)
        self:SetTextColor(unpack(isValid and colors.white or colors.red))
        if isValid then onChange(n, isEmpty) end
    end)
    field:SetScript("OnEditFocusGained", function(self)
        tint(self.line, colors.accent)
        self:HighlightText()
    end)
    field:SetScript("OnEditFocusLost", function(self)
        tint(self.line, colors.line)
        self:HighlightText(0, 0)
        if self.placeholder and self:GetText() == "" then
            self:SetTextColor(unpack(colors.score))
            self:SetText(self.placeholder)
        end
    end)
    -- Without a value of the user the field shows the calculated one in orange, or "?" if there is none. Clearing the
    -- field brings that back.
    function field:SetValue(value, calculated)
        self.placeholder = calculated and Format.points(calculated) or "?"
        self:ClearFocus()
        self:SetTextColor(unpack(value and colors.white or colors.score))
        self:SetText(value and ("%.10g"):format(value) or self.placeholder)
        self:SetCursorPosition(0)
    end
    return field
end

-- Bars ----------------------------------------------------------------------------------------------------------------

-- A thin line that fills with a share from 0 to 1.
function Widgets.bar(parent, width)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, 5)
    shape(bar, "Fill4", colors.line)
    local fill = CreateFrame("Frame", nil, bar)
    fill:SetHeight(5)
    fill:SetPoint("LEFT")
    local texture = shape(fill, "Fill4", colors.accent)
    function bar:SetShare(share)
        fill:SetWidth(math.max(5, width * share))
        tint(texture, Theme.shareColor(share))
    end
    return bar
end

-- Icons ---------------------------------------------------------------------------------------------------------------

-- Makes a frame a rounded item icon with a border in the color of the item's quality.
function Widgets.icon(frame, size)
    shape(frame, "Fill12", colors.slot, "BORDER")
    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetPoint("TOPLEFT", 1, -1)
    frame.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    if frame.CreateMaskTexture and frame.icon.AddMaskTexture then
        local mask = frame:CreateMaskTexture()
        mask:SetTexture(Theme.media .. "Icon", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(frame.icon)
        frame.icon:AddMaskTexture(mask)
    end
    frame.ring = shape(frame, "Ring12", colors.line, "OVERLAY")
    frame:SetSize(size, size)
    function frame:SetItem(id, emptyTexture)
        self.item = id
        self.icon:SetTexture(id and C_Item.GetItemIconByID(id) or emptyTexture)
        -- Item icons have a border of their own that is cut off.
        if id then
            self.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        else
            self.icon:SetTexCoord(0, 1, 0, 1)
        end
        tint(self.ring, id and Format.qualityColor(id) or colors.line)
    end
    return frame
end

-- Lists ---------------------------------------------------------------------------------------------------------------

local SCROLLBAR_MIN = 24

-- Fixed rows that scroll with the mouse wheel. createRow(list) makes one of the visible rows.
function Widgets.list(parent, width, visible, rowHeight, createRow)
    local list = CreateFrame("Frame", nil, parent)
    list:SetSize(width, visible * rowHeight)
    list.rows, list.offset = {}, 0
    for i = 1, visible do
        local row = createRow(list)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
        list.rows[i] = row
    end
    local bar = shape(list, "Fill4", colors.accent, "OVERLAY", 0.8)
    bar:ClearAllPoints()
    bar:SetWidth(4)

    local entries, drawRow = {}, nil
    local function draw()
        local last = math.max(0, #entries - visible)
        list.offset = Util.clamp(list.offset, 0, last)
        for i, row in ipairs(list.rows) do
            local entry = entries[i + list.offset]
            row:SetShown(entry ~= nil)
            if entry then drawRow(row, entry) end
        end
        bar:SetShown(last > 0)
        tint(bar, colors.accent, 0.8)
        if last > 0 then
            local full = visible * rowHeight - 8
            local size = math.max(SCROLLBAR_MIN, full * visible / #entries)
            bar:SetHeight(size)
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", list, "TOPRIGHT", 6, -(full - size) * list.offset / last)
        end
    end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        list.offset = list.offset - delta
        draw()
    end)
    -- Shows entries, each with drawRow(row, entry).
    function list:SetData(newEntries, newDrawRow)
        entries, drawRow = newEntries, newDrawRow
        draw()
    end
    return list
end
