local _, NS = ...
-- The first page: the item in the selected slot, and what would be better. Search finds any other item.
local Builds, Equipment, Format, ItemDatabase, ItemReader =
    NS.Builds, NS.Equipment, NS.Format, NS.ItemDatabase, NS.ItemReader
local Parts, Ranking, Scoring, Slots = NS.Parts, NS.Ranking, NS.Scoring, NS.Slots
local Suitability, Theme, UI, Upgrades, Util, Widgets =
    NS.Suitability, NS.Theme, NS.UI, NS.Upgrades, NS.Util, NS.Widgets
local colors, text = Theme.colors, Theme.text
local GearPage = {}
UI.pageModules.Gear = GearPage

local WIDTH = UI.PANEL_WIDTH
local BAR = WIDTH - 28
local SEARCH_FROM = 2

-- Creating ------------------------------------------------------------------------------------------------------------

local function createCard(page)
    local card = CreateFrame("Button", nil, page)
    card:SetSize(WIDTH, 128)
    card:SetPoint("TOPLEFT", 0, -40)
    Theme.shape(card, "Line12", colors.line)
    Parts.itemRow(card, 330)
    card.place:SetPoint("LEFT", 3, 22)
    card.square:SetPoint("LEFT", 44, 22)
    card.name:SetPoint("TOPLEFT", card.square, "TOPRIGHT", 14, 8)
    card.stats = text(card, 12, { color = colors.soft, width = 430, oneLine = true })
    card.stats:SetPoint("TOPLEFT", card.sub, "BOTTOMLEFT", 0, -5)
    card.enchant = text(card, 12, { color = colors.soft, width = 465, oneLine = true })
    card.enchant:SetPoint("TOPLEFT", card.stats, "BOTTOMLEFT", 0, -2)
    card.score = text(card, 22, { color = colors.score, justify = "RIGHT", bold = true })
    card.score:SetPoint("TOPRIGHT", -16, -12)
    card.over = text(card, 13, { color = colors.red, justify = "RIGHT", bold = true })
    card.over:SetPoint("TOPRIGHT", card.score, "BOTTOMRIGHT", 0, -2)
    card.empty = text(card, 14, { color = colors.muted })
    card.empty:SetPoint("CENTER")
    -- How far the item is behind the best one for the slot.
    card.gap = CreateFrame("Frame", nil, card)
    card.gap:SetSize(BAR, 24)
    card.gap:SetPoint("BOTTOMLEFT", 14, 10)
    card.best = text(card.gap, 12, { color = colors.muted, width = 440, oneLine = true })
    card.best:SetPoint("TOPLEFT")
    card.share = text(card.gap, 12, { justify = "RIGHT", bold = true })
    card.share:SetPoint("TOPRIGHT")
    card.bar = Widgets.bar(card.gap, BAR)
    card.bar:SetPoint("BOTTOMLEFT")
    -- The user's own value of the item's effect.
    card.points = Widgets.number(card, 64, 30, function(points, isEmpty)
        if not card.item then return end
        NS.Session.profile().adjustments[card.item] = not isEmpty and points or nil
        UI.pointsChanged()
    end)
    card.points:SetTextInsets(8, 10, 0, 0)
    card.points:SetPoint("BOTTOMRIGHT", -12, 54)
    card.pointsLabel = text(card, 12, { color = colors.muted, justify = "RIGHT" })
    card.pointsLabel:SetPoint("RIGHT", card.points, "LEFT", -8, 0)
    card.pointsLabel:SetText("Effect points")
    return card
end

local function createRow(list)
    local row = Parts.itemButton(list, 66, 390)
    row.edge:Hide() -- nothing to click
    row.name:SetPoint("TOPLEFT", row.square, "TOPRIGHT", 14, 5)
    row.stats = text(row, 12, { color = colors.soft, width = 430, oneLine = true })
    row.stats:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.sub:SetPoint("TOPLEFT", row.stats, "BOTTOMLEFT", 0, -3)
    row.sub:SetWidth(430)
    row.delta = text(row, 17, { color = colors.green, width = 80, justify = "RIGHT", bold = true })
    row.delta:SetPoint("TOPRIGHT", -14, -12)
    row.score = text(row, 12, { color = colors.score, justify = "RIGHT", bold = true })
    row.score:SetPoint("BOTTOMRIGHT", -14, 12)
    row.over = text(row, 12, { color = colors.red, justify = "RIGHT", bold = true })
    row.over:SetPoint("RIGHT", row.score, "LEFT", -6, 0)
    return row
end

local function createSearch(page)
    local search = Widgets.edit(page, WIDTH)
    search:SetPoint("BOTTOMLEFT")
    local hint = text(search, 14, { color = colors.dim })
    hint:SetPoint("LEFT", 16, 0)
    hint:SetText("Find any item")
    search:SetScript("OnTextChanged", function(self, byUser)
        hint:SetShown(self:GetText() == "")
        if not byUser then return end
        page.list.offset = 0
        UI.setNotice()
        UI.refreshScores()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        UI.refreshScores()
    end)
    return search
end

function GearPage.create(panel)
    local page = CreateFrame("Frame", nil, panel)
    page:SetAllPoints()
    page.title = text(page, 24, { bold = true })
    page.title:SetPoint("TOPLEFT", 0, 0)
    page.card = createCard(page)
    page.head = text(page, 15, { color = colors.soft, bold = true })
    page.head:SetPoint("TOPLEFT", 0, -182)
    page.empty = text(page, 14, { color = colors.muted, width = WIDTH })
    page.empty:SetPoint("TOPLEFT", 0, -210)
    page.list = Widgets.list(page, WIDTH, 4, 71, createRow)
    page.list:SetPoint("TOPLEFT", 0, -206)
    page.search = createSearch(page)
    return page
end

-- The item in the slot ------------------------------------------------------------------------------------------------

local function bestText(best)
    local off = best.off and " + " .. Format.itemName(best.off) or ""
    return "Best: " .. Format.itemName(best.item) .. off .. "  " .. Format.points(best.score)
end

local function drawGap(card, profile, item, rate)
    card.gap:SetShown(rate ~= nil)
    if not rate then return end
    -- With set bonuses the best item for you can be one that is not the best by itself.
    local isWanted = Builds.isInBest(profile, item.id)
    local percent = isWanted and 100 or math.min(100, rate.percent)
    if isWanted then
        card.best:SetText("Part of your BiS")
    elseif rate.best and rate.best.item.id ~= item.id then
        card.best:SetText(bestText(rate.best))
    else
        card.best:SetText("Best in slot")
    end
    card.share:SetText(("%d%%"):format(math.floor(percent)))
    card.share:SetTextColor(unpack(Theme.shareColor(percent / 100)))
    card.bar:SetShare(percent / 100)
end

-- Effects that cannot be turned into stats need the user's own value.
local function drawEffectPoints(card, profile, item, isFull)
    local own, isUnvalued = item and profile.adjustments[item.id], item and Scoring.isUnvalued(item, profile)
    local isShown = item ~= nil and (isUnvalued or own ~= nil or Slots.group(UI.slot) == "Trinket")
    card.points:SetShown(isShown)
    card.pointsLabel:SetShown(isShown)
    card.stats:SetWidth(isShown and 285 or 430)
    if not isFull then return end
    card.item = item and item.id
    if isShown then card.points:SetValue(own, not isUnvalued and Scoring.calculatedEffect(item, profile) or nil) end
end

local function drawCard(card, view)
    local profile, gear = view.profile, view.gear
    local item = gear.items[gear.plan[UI.slot]]
    local hasItem = item ~= nil
    local rate = item and Ranking.rate(profile, item, UI.slot)
    for _, part in ipairs({ card.square, card.place, card.name, card.sub, card.stats, card.enchant, card.score }) do
        part:SetShown(hasItem)
    end
    card.empty:SetText(hasItem and "" or "Nothing equipped")
    drawEffectPoints(card, profile, item, view.isFull)
    drawGap(card, profile, item, rate)
    Parts.showExcess(card, card.over, item and gear, UI.slot)
    card.enchant:SetText("")
    if not item then
        card.square.item = nil
        return
    end
    card:SetItem(item)
    card.place:SetText(rate and rate.place or "")
    local about = { "Equipped" }
    if item.note then about[#about + 1] = "Not counted: " .. item.note end
    if item.source then about[#about + 1] = Format.source(item.source) end
    card.sub:SetText(table.concat(about, Format.DOT))
    local enchant = Format.wornEnchant(view.worn, UI.slot)
    card.enchant:SetText(enchant or "")
    card.score:SetText(rate and Format.points(rate.score) or "?")
    local note = Scoring.needsPoints(item, profile) and Format.warn("Its effect needs your points") .. Format.DOT or ""
    card.stats:SetText(note .. (rate and Format.statLine(profile, item, UI.slot) or ""))
end

-- The list ------------------------------------------------------------------------------------------------------------

-- An entry is a result of Upgrades.list, or for a search {item=, at=}, which is completed once it is shown.
local function searchEntries(profile, query)
    local entries, id = {}, ItemReader.id(query)
    if id then
        local item, reason = ItemReader.read(query)
        if item then
            entries[1] = { item = item, at = 1 }
        else
            UI.setNotice(reason)
        end
    elseif #query >= SEARCH_FROM then
        entries = ItemDatabase.search(query)
    end
    for _, entry in ipairs(entries) do
        entry.score = Scoring.rank(entry.item, profile) or 0
    end
    table.sort(entries, function(a, b)
        -- Names that start with the text come first.
        if (a.at == 1) ~= (b.at == 1) then return a.at == 1 end
        if a.score ~= b.score then return a.score > b.score end
        return a.item.id < b.item.id
    end)
    return entries
end

-- The slot where the item is worn, or where it helps most.
local function slotFor(gear, item)
    local _, slot = Upgrades.best(gear, item)
    if slot then return slot end
    for _, candidate in ipairs(Slots.list) do
        if Slots.fits(item, candidate.name) then return candidate.name end
    end
end

local function completeSearchEntry(entry, gear)
    if entry.slot then return end
    local item = entry.item
    entry.slot = slotFor(gear, item)
    local result = Upgrades.evaluate(gear, entry.slot, item)
    entry.delta, entry.lost, entry.gained, entry.with = result.delta, result.lost, result.gained, result.with
    entry.why = result.invalid
    local suits, reason = Suitability.check(gear, item, entry.slot)
    if not suits then
        entry.unsuited, entry.why, entry.delta = reason, reason, 0
    end
end

-- The second line of a row: what putting the item on means, and where it is from.
local function aboutEntry(entry, profile, isSearching)
    local item, about = entry.item, {}
    if isSearching then about[1] = Format.slotName(Slots.group(entry.slot)) end
    about[#about + 1] = Format.setChange(entry)
    if entry.with then about[#about + 1] = "With " .. Format.itemName(entry.with) end
    if entry.unsuited then about[#about + 1] = entry.unsuited end
    if item.note then about[#about + 1] = "Not counted: " .. item.note end
    if not isSearching and entry.why then about[#about + 1] = "Already equipped" end
    if Scoring.needsPoints(item, profile) then about[#about + 1] = Format.warn("Effect not counted") end
    about[#about + 1] = Format.whereFrom(item, UI.bags)
    return table.concat(about, Format.DOT)
end

local function drawEntry(row, entry, view, isSearching)
    local profile, gear, item = view.profile, view.gear, entry.item
    if isSearching then completeSearchEntry(entry, gear) end
    local slot = entry.slot or UI.slot
    local isWorn = gear.plan[slot] == item.id
    local rate = Ranking.rate(profile, item, slot)
    row:SetItem(item)
    row.place:SetText(rate and rate.place or "")
    row.sub:SetText(aboutEntry(entry, profile, isSearching))
    row.stats:SetText(Format.statLine(profile, item, slot))
    row.delta:SetText((isWorn or entry.why) and "" or Format.change(entry.delta))
    row.delta:SetTextColor(unpack(Theme.changeColor(entry.delta)))
    row.score:SetText(Format.points(entry.score))
    local after = not entry.why and gear or nil
    if after and not isWorn then after = Util.inherit({ plan = Upgrades.evaluate(gear, slot, item).plan }, gear) end
    Parts.showExcess(row, row.over, after, slot)
end

local function emptyText(gear, isSearching)
    if isSearching then return "No item with this name for your class." end
    local main = gear.items[gear.plan["Main hand"]]
    if UI.slot == "Off hand" and main and main.twoHand then
        return "No weapon and off hand together beat your two-handed weapon."
    end
    return "Nothing scores higher with your weights."
end

local function headText(entries, isSearching)
    if isSearching then return "Search results" end
    local first = entries[1]
    local isBetter = not first or not first.why and first.delta > 0.05
    return isBetter and "Better for you" or "Higher score, but no gain for you"
end

function GearPage.draw(page, view)
    if view.isFull then UI.bags = Equipment.inBags() end
    page.title:SetText(Format.slotName(UI.slot))
    drawCard(page.card, view)
    local query = Util.trim(page.search:GetText())
    local isSearching = query ~= ""
    local entries = isSearching and searchEntries(view.profile, query) or Upgrades.list(view.gear, UI.slot)
    page.head:SetText(headText(entries, isSearching))
    page.empty:SetShown(#entries == 0)
    page.empty:SetText(emptyText(view.gear, isSearching))
    page.list:SetData(entries, function(row, entry) drawEntry(row, entry, view, isSearching) end)
end
