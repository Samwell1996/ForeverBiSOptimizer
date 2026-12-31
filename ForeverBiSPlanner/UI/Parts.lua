local _, NS = ...
-- Parts that several pages and the character share.
local Format, Outfit, Theme, Widgets = NS.Format, NS.Outfit, NS.Theme, NS.Widgets
local colors, text = Theme.colors, Theme.text
local Parts = {}
NS.Parts = Parts

-- Makes a frame a row with place, icon, name and a second line. Hovering it shows the item.
function Parts.itemRow(row, nameWidth)
    row.place = text(row, 15, { color = colors.soft, width = 34, justify = "CENTER", bold = true })
    row.place:SetPoint("LEFT", 3, 0)
    row.square = Widgets.icon(CreateFrame("Frame", nil, row), 44)
    row.square:SetPoint("LEFT", 44, 0)
    row.name = text(row, 15, { width = nameWidth, bold = true, oneLine = true })
    row.name:SetPoint("TOPLEFT", row.square, "TOPRIGHT", 14, -2)
    row.sub = text(row, 12, { color = colors.muted, width = nameWidth, oneLine = true })
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -5)
    row:SetScript("OnEnter", function(self)
        if self.square.item then Widgets.showItem(self, self.square.item) end
    end)
    row:SetScript("OnLeave", Widgets.hideTooltip)
    function row:SetItem(item)
        self.square:SetItem(item.id)
        self.name:SetText(Format.itemName(item))
        self.name:SetTextColor(unpack(Format.nameColor(item.id)))
    end
end

-- A row of a list that shows an item.
function Parts.itemButton(parent, height, nameWidth)
    local row = Widgets.button(parent, NS.UI.PANEL_WIDTH, height)
    Widgets.paint(row, colors.row)
    row.press = nil
    Parts.itemRow(row, nameWidth)
    return row
end

-- A red minus for points over a cap, and the reasons for the tooltip of its owner. With a slot, only what the item in it
-- is to blame for. Without gear nothing is shown.
function Parts.showExcess(owner, label, gear, slot)
    local points, reasons = 0, nil
    if gear then
        points, reasons = Outfit.excess(gear, slot)
    end
    owner.reasons = reasons
    label:SetText(points >= 0.5 and "-" .. Format.points(points) or "")
end
