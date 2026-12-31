local _, NS = ...
-- A card under the item tooltip: the user's score, and which specializations want the item. The tooltip itself, and what
-- other addons add to it, stays untouched.
local Equipment, Format, ItemDatabase, ItemReader, Ranking =
    NS.Equipment, NS.Format, NS.ItemDatabase, NS.ItemReader, NS.Ranking
local Scoring, Session, SpecRanking, Theme, Upgrades = NS.Scoring, NS.Session, NS.SpecRanking, NS.Theme, NS.Upgrades
local colors, text = Theme.colors, Theme.text
-- The card of each tooltip.
local TooltipCard = { cards = {} }
NS.TooltipCard = TooltipCard

local MIN_WIDTH, PADDING, GAP = 220, 12, 4
local MOST_ROWS, SPEC_ROW, CLASS_ROW = 14, 18, 27
local FOLLOW_SECONDS = 0.05

-- What it says --------------------------------------------------------------------------------------------------------

-- "Resto Druid" is "Resto" below "Druid".
local function shortName(profile, class)
    local ending = " " .. Format.className(class)
    if #profile.name > #ending and profile.name:sub(-#ending) == ending then
        return profile.name:sub(1, -#ending - 1)
    end
    return profile.name
end

-- The specializations by class: {class=, {name=, place=, percent=}...}. The class of the user's profile comes first, and
-- the profile replaces its specialization. The others follow by their best place.
local function classBlocks(specs, profile, rate)
    local blocks, byClass = {}, {}
    local function add(class, name, place, percent)
        if not byClass[class] then
            byClass[class] = { class = class }
            blocks[#blocks + 1] = byClass[class]
        end
        table.insert(byClass[class], { name = name, place = place, percent = percent })
    end
    local ownClass = profile and profile.class or Session.class
    if rate and rate.place and rate.place <= SpecRanking.TOP then
        add(ownClass, shortName(profile, ownClass), rate.place, rate.percent)
    end
    for _, isOwn in ipairs({ true, false }) do
        for _, row in ipairs(specs) do
            local isProfile = rate and row.class == profile.class and row.spec.name == profile.base
            if (row.class == ownClass) == isOwn and not isProfile then
                add(row.class, row.spec.name, row.place, row.percent)
            end
        end
    end
    return blocks
end

-- One line per class and specialization, as many as fit. No class stands alone.
local function linesOf(blocks)
    local lines = {}
    for _, block in ipairs(blocks) do
        if #lines + 2 <= MOST_ROWS then
            lines[#lines + 1] = { class = block.class }
            for _, row in ipairs(block) do
                if #lines < MOST_ROWS then lines[#lines + 1] = row end
            end
        end
    end
    return lines
end

-- Drawing -------------------------------------------------------------------------------------------------------------

local function createRow(card)
    local row = CreateFrame("Frame", nil, card)
    row:SetHeight(SPEC_ROW)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT")
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.place = text(row, 13, { justify = "RIGHT", bold = true })
    row.place:SetPoint("RIGHT")
    row.name = text(row, 12)
    row.line = row:CreateTexture(nil, "ARTWORK")
    row.line:SetHeight(1)
    row.line:SetPoint("BOTTOMLEFT", 0, 3)
    row.line:SetPoint("BOTTOMRIGHT", 0, 3)
    return row
end

-- Below the tooltip, or above it if there is no room.
local function place(card)
    local tooltip = card.tooltip
    local width, bottom = tooltip:GetWidth(), tooltip:GetBottom()
    card:SetWidth(math.max(MIN_WIDTH, width or 0))
    local isAbove = bottom ~= nil and bottom < card:GetHeight() + GAP
    if card.isAbove == isAbove then return end
    card.isAbove = isAbove
    card:ClearAllPoints()
    if isAbove then
        card:SetPoint("BOTTOMLEFT", tooltip, "TOPLEFT", 0, GAP)
    else
        card:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 0, -GAP)
    end
end

local function create(tooltip)
    local card = CreateFrame("Frame", nil, UIParent)
    card.tooltip = tooltip
    card:SetFrameStrata("TOOLTIP")
    card:SetSize(MIN_WIDTH, 60)
    Theme.shape(card, "Fill12", colors.window, nil, 0.97)
    Theme.shape(card, "Line12", colors.line, "BORDER")
    card.mine = CreateFrame("Frame", nil, card)
    card.mine:SetHeight(22)
    card.mine:SetPoint("TOPLEFT", PADDING, -9)
    card.mine:SetPoint("TOPRIGHT", -PADDING, -9)
    local diamond = Theme.diamond(card.mine, 16)
    diamond:SetPoint("LEFT")
    card.score = text(card.mine, 16, { color = colors.sum, bold = true })
    card.score:SetPoint("LEFT", diamond, "RIGHT", 5, 0)
    card.delta = text(card.mine, 13, { justify = "RIGHT", bold = true })
    card.delta:SetPoint("RIGHT")
    card.sets = text(card, 12)
    card.sets:SetPoint("TOPLEFT", PADDING, -33)
    card.sets:SetHeight(15)
    card.rows = {}
    for i = 1, MOST_ROWS do
        card.rows[i] = createRow(card)
    end
    -- The tooltip can still grow or move after it is filled.
    local wait = 0
    card:SetScript("OnUpdate", function(self, elapsed)
        wait = wait - elapsed
        if wait > 0 then return end
        wait = FOLLOW_SECONDS
        if not tooltip:IsShown() or not pcall(place, self) then self:Hide() end
    end)
    tooltip:HookScript("OnHide", function() card:Hide() end)
    pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", function() card:Hide() end)
    return card
end

-- The user's score, the difference to the gear and what happens to sets. Returns the text about sets.
local function drawMine(card, profile, item, rate)
    local change, wornSlot = Upgrades.best(Equipment.gear(profile), item)
    card.score:SetText(Format.points(rate.score))
    if Scoring.needsPoints(item, profile) then
        card.delta:SetText("effect not counted")
        card.delta:SetTextColor(unpack(colors.muted))
    else
        card.delta:SetText(change and Format.change(change.delta) or wornSlot and "equipped" or "")
        card.delta:SetTextColor(unpack(Theme.changeColor(change and change.delta or 0)))
    end
    if not change then return nil end
    local about = {}
    about[1] = Format.setChange(change)
    if change.with then about[#about + 1] = "With " .. Format.itemName(change.with) end
    return about[1] and table.concat(about, Format.DOT)
end

local function drawClass(row, class)
    local color = Theme.classColor(class)
    row.icon:SetTexture("Interface\\Icons\\ClassIcon_" .. class)
    row.name:SetText(Format.className(class))
    row.name:SetTextColor(unpack(color))
    row.line:SetColorTexture(color[1], color[2], color[3], 0.45)
end

local function drawSpec(row, line, group)
    local isBest = SpecRanking.isBest(group, line.place)
    local percent = math.floor(math.min(100, line.percent))
    row.name:SetText(line.name)
    row.name:SetTextColor(unpack(colors.soft))
    row.place:SetText(
        (isBest and "BiS" or "#" .. line.place) .. (percent < 100 and (" |cff9a9aa5(%d%%)|r"):format(percent) or "")
    )
    row.place:SetTextColor(unpack(isBest and colors.sum or line.place <= 5 and colors.white or colors.muted))
end

-- Returns the y below the last row.
local function drawRows(card, lines, group, y)
    for i, row in ipairs(card.rows) do
        local line = lines[i]
        row:SetShown(line ~= nil)
        if line then
            local isClass = line.class ~= nil
            local height = isClass and CLASS_ROW or SPEC_ROW
            if isClass and i > 1 then y = y + 4 end
            row:SetPoint("TOPLEFT", PADDING, -y)
            row:SetPoint("TOPRIGHT", -PADDING, -y)
            row:SetHeight(height)
            y = y + height
            row.icon:SetShown(isClass)
            row.line:SetShown(isClass)
            row.place:SetShown(not isClass)
            row.icon:ClearAllPoints()
            row.icon:SetPoint("LEFT", 0, isClass and 2 or 0)
            row.name:ClearAllPoints()
            row.name:SetPoint("LEFT", isClass and 22 or 0, isClass and 2 or 0)
            if isClass then
                drawClass(row, line.class)
            else
                drawSpec(row, line, group)
            end
        end
    end
    return y
end

local function describe(tooltip, data)
    local profile = Session.profile()
    local value = data and (data.hyperlink or data.id)
    if not value and tooltip.GetItem then value = select(2, tooltip:GetItem()) end
    if not value or issecretvalue and issecretvalue(value) then return end
    local item = profile and ItemReader.read(value, data and data.lines)
    local rate = item and Ranking.rate(profile, item)
    local known = ItemDatabase.any(ItemReader.id(value)) or item
    if not known then return end
    local specs, group = SpecRanking.of(known)
    local lines = linesOf(classBlocks(specs, profile, rate))
    if #lines == 0 and not rate then return end

    local card = TooltipCard.cards[tooltip] or create(tooltip)
    TooltipCard.cards[tooltip] = card
    card.mine:SetShown(rate ~= nil)
    local sets = rate and drawMine(card, profile, item, rate)
    card.sets:SetShown(sets ~= nil)
    card.sets:SetText(sets or "")
    local top = (rate and 34 or 8) + (sets and 23 or 0)
    local bottom = drawRows(card, lines, group, top)
    card:SetHeight(#lines == 0 and top + 6 or bottom + 8)
    card.isAbove = nil
    place(card)
    card:Show()
end

local isBusy = false
-- Call when a tooltip shows an item. Reading an item can fill other tooltips, which are not described.
function TooltipCard.onItem(tooltip, data)
    if isBusy or not tooltip or tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    isBusy = true
    if TooltipCard.cards[tooltip] then TooltipCard.cards[tooltip]:Hide() end
    pcall(describe, tooltip, data)
    isBusy = false
end
