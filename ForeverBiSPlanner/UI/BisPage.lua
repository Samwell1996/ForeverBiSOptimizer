local _, NS = ...
-- The fourth page: three outfits to aim for. The first one is the 100% for the others and for the gear that is worn.
-- Clicking a slot lists the best items for it.
local Builds, Caps, Equipment, Format, Parts = NS.Builds, NS.Caps, NS.Equipment, NS.Format, NS.Parts
local Ranking, Scoring, SetBonuses, Slots, Theme = NS.Ranking, NS.Scoring, NS.SetBonuses, NS.Slots, NS.Theme
local UI, Util, Widgets = NS.UI, NS.Util, NS.Widgets
local colors, text = Theme.colors, Theme.text
local BisPage = {}
UI.pageModules.BiS = BisPage

local WIDTH = UI.PANEL_WIDTH
local TITLES = { best = "Your BiS", tier = "With T1 set", raw = "Raw stats" }
local MOST_SLOT_ITEMS = 50

-- Creating ------------------------------------------------------------------------------------------------------------

local function createCard(page, kind, index)
    local card = Widgets.button(page, 187, 76, "", function()
        UI.build = kind
        UI.openBisSlot(nil)
    end)
    card:SetPoint("TOPLEFT", (index - 1) * 197.5, 0)
    card.press = nil
    card.line = Theme.shape(card, "Line12", colors.accent, "BORDER")
    card.label:ClearAllPoints()
    card.label:SetPoint("TOPLEFT", 16, -14)
    card.label:SetText(TITLES[kind])
    card.score = text(card, 20, { color = colors.score, bold = true })
    card.score:SetPoint("BOTTOMLEFT", 16, 12)
    card.share = text(card, 14, { justify = "RIGHT", bold = true })
    card.share:SetPoint("BOTTOMRIGHT", -16, 14)
    return card
end

local function createRow(list)
    local row = Parts.itemButton(list, 58, 430)
    row.place:Hide()
    row.square:SetSize(38, 38)
    row.square:SetPoint("LEFT", 6, 0)
    row.name:SetPoint("TOPLEFT", row.square, "TOPRIGHT", 12, 10)
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.enchant = text(row, 12, { color = colors.soft, width = 500, oneLine = true })
    row.enchant:SetPoint("TOPLEFT", row.sub, "BOTTOMLEFT", 0, -2)
    row.score = text(row, 15, { color = colors.score, justify = "RIGHT", bold = true })
    row.score:SetPoint("TOPRIGHT", -14, -8)
    row.state = text(row, 12, { color = colors.muted, justify = "RIGHT" })
    row.state:SetPoint("TOPRIGHT", -14, -27)
    return row
end

function BisPage.create(panel)
    local page = CreateFrame("Frame", nil, panel)
    page:SetAllPoints()
    page.cards = {}
    for i, kind in ipairs(Builds.kinds) do
        page.cards[kind] = createCard(page, kind, i)
    end
    page.wait = text(page, 14, { color = colors.muted, width = WIDTH, justify = "CENTER" })
    page.wait:SetPoint("TOP", 0, -220)
    page.wait:SetText("Comparing outfits…")
    page.about = text(page, 12, { color = colors.muted, width = WIDTH })
    page.about:SetPoint("TOPLEFT", 0, -88)
    page.yours = text(page, 13, { color = colors.soft, bold = true })
    page.yours:SetPoint("TOPLEFT", 0, -126)
    page.share = text(page, 13, { justify = "RIGHT", bold = true })
    page.share:SetPoint("TOPRIGHT", 0, -126)
    page.back = Widgets.button(page, 96, 28, "All slots", function() UI.openBisSlot(nil) end)
    page.back:SetPoint("TOPRIGHT", 0, -120)
    page.bar = Widgets.bar(page, WIDTH)
    page.bar:SetPoint("TOPLEFT", 0, -148)
    page.list = Widgets.list(page, WIDTH, 6, 62, createRow)
    page.list:SetPoint("TOPLEFT", 0, -168)
    return page
end

-- Drawing -------------------------------------------------------------------------------------------------------------

local function drawCard(card, build, isSelected)
    Widgets.select(card, isSelected)
    card:SetAlpha(build and 1 or 0.4)
    card.score:SetText(build and Format.points(build.total) or "–")
    card.share:SetText(build and Format.percent(build.percent) or "")
end

-- The bonuses of the T1 set that still wait for points: "3 and 5".
local function openBonuses(build)
    local open = {}
    for _, bonus in ipairs(build.active) do
        if bonus.open and bonus.set == build.set then open[#open + 1] = bonus.pieces end
    end
    table.sort(open)
    return open[1] and table.concat(open, " and ")
end

local function aboutBuild(kind, build, profile)
    local about = {}
    if kind == "raw" then
        about[1] = "The best item for every slot by its own stats. Sets are not looked at."
    else
        about[1] = kind == "best" and "The highest total you can reach, with set bonuses and the best enchants."
            or build.need .. " pieces of " .. build.set .. " and the best items around it."
        if build.bonus > 0.5 then about[2] = ("Set bonuses: %s."):format(Format.warn(Format.change(build.bonus))) end
        local open = openBonuses(build)
        if open then about[#about + 1] = Format.warn("Its " .. open .. "-piece bonus has no points yet, see Sets.") end
    end
    for _, stat in ipairs(Caps.stats) do
        local cap = Caps.of(profile, stat)
        if cap and (profile.weights[stat] or 0) > 0 and build.have[stat] > 0 then
            about[#about + 1] = ("%s %.1f%% (cap %g%%)."):format(Caps.labels[stat], build.have[stat], cap)
        end
    end
    return table.concat(about, " ")
end

local function setOf(id)
    local found
    SetBonuses.each(function(name, set)
        if set.members[id] then found = name end
    end)
    return found
end

-- entry: {item=, slot=, label=slot or place, state=, onClick=}
local function drawItem(row, entry, profile)
    local item = entry.item
    row:SetItem(item)
    local about = { entry.label }
    about[#about + 1] = setOf(item.id)
    about[#about + 1] = Format.whereFrom(item, UI.bags)
    row.sub:SetText(table.concat(about, Format.DOT))
    row.score:SetText(Format.points(Scoring.rank(item, profile, entry.slot)))
    local enchant = Format.bestEnchant(profile, item, entry.slot)
    row.enchant:SetText(enchant and "Enchant: " .. Format.warn(enchant) or "")
    row.state:SetText(entry.state or "")
    row.state:SetTextColor(unpack(colors.green))
    row:SetScript("OnClick", entry.onClick)
end

-- The items of an outfit in the order of the slots, and how many of them are worn.
local function entriesOf(build, gear)
    local entries, worn = {}, 0
    for _, slot in ipairs(Slots.list) do
        local id = build.plan[slot.name]
        if id then
            local isWorn = Util.contains(gear.plan, id)
            entries[#entries + 1] = {
                item = build.items[id],
                slot = slot.name,
                label = Format.slotName(slot.name),
                state = isWorn and "Equipped",
                onClick = function()
                    Widgets.hideTooltip()
                    UI.openBisSlot(slot.name)
                end,
            }
            if isWorn then worn = worn + 1 end
        end
    end
    return entries, worn
end

local function drawOutfit(page, view, build)
    local profile, total = view.profile, view.total.total
    page.about:SetText(aboutBuild(UI.build, build, profile))
    local entries, worn = entriesOf(build, view.gear)
    local share = build.total > 0 and Util.clamp(total / build.total, 0, 1) or 0
    page.yours:SetText(("You: %s |cffaaa39a· %d of %d items|r"):format(Format.points(total), worn, #entries))
    page.share:SetText(Format.percent(share * 100))
    page.share:SetTextColor(unpack(Theme.shareColor(share)))
    page.bar:SetShare(share)
    return entries
end

-- The weapons that go with the outfit: two-handed ones only if it has one.
local function rankGroupFor(slot, build)
    local main = build.items[build.plan["Main hand"]]
    if slot == "Main hand" then return main and main.twoHand and "Two-hand" or "One-hand" end
    return Slots.group(slot)
end

-- The best items for a slot by themselves, for the profile.
local function drawSlot(page, view, build, slot)
    local entries = {}
    for i, row in ipairs(Ranking.list(view.profile, rankGroupFor(slot, build))) do
        if i > MOST_SLOT_ITEMS then break end
        local isWorn, isWanted = Util.contains(view.gear.plan, row.item.id), Util.contains(build.plan, row.item.id)
        entries[i] = {
            item = row.item,
            slot = slot,
            label = "#" .. i,
            state = isWorn and "Equipped" or isWanted and "In this outfit",
        }
    end
    page.yours:SetText(Format.slotName(slot) .. " |cffaaa39a· best for " .. view.profile.name .. "|r")
    page.about:SetText(
        "Every item by its own points. With set bonuses and caps the outfit can want another one than the first."
    )
    return entries
end

function BisPage.draw(page, view)
    if view.isFull then UI.bags = Equipment.inBags() end
    local profile, isReady = view.profile, Builds.allReady(view.profile)
    local isSlot = UI.bisSlot ~= nil
    page.wait:SetShown(not isReady)
    for _, part in ipairs({ page.about, page.yours, page.list }) do
        part:SetShown(isReady)
    end
    for _, part in ipairs({ page.share, page.bar }) do
        part:SetShown(isReady and not isSlot)
    end
    page.back:SetShown(isReady and isSlot)
    for _, card in pairs(page.cards) do
        card:SetShown(isReady)
    end
    if not isReady then return end

    if not Builds.get(profile, UI.build) then UI.build = "best" end
    for kind, card in pairs(page.cards) do
        drawCard(card, Builds.get(profile, kind), kind == UI.build)
    end
    local build = Builds.get(profile, UI.build)
    local entries = isSlot and drawSlot(page, view, build, UI.bisSlot) or drawOutfit(page, view, build)
    page.list:SetData(entries, function(row, entry) drawItem(row, entry, profile) end)
end
