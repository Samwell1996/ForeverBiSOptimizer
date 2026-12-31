local _, NS = ...
-- The character on the left: a model, the slots around it and the sum of all points.
local Builds, Format, ItemReader, Outfit, Parts = NS.Builds, NS.Format, NS.ItemReader, NS.Outfit, NS.Parts
local Ranking, Scoring, SetBonuses, Slots, Theme = NS.Ranking, NS.Scoring, NS.SetBonuses, NS.Slots, NS.Theme
local UI, Util, Widgets = NS.UI, NS.Util, NS.Widgets
local colors, shape, text, tint = Theme.colors, Theme.shape, Theme.text, Theme.tint
local Doll = {}
NS.Doll = Doll

local WIDTH = 430
local ICON, STEP, TRACK, DOT = 48, 56, 36, 10
local LEFT = { "Head", "Neck", "Shoulders", "Back", "Chest", "Wrists" }
local RIGHT = { "Hands", "Waist", "Legs", "Feet", "Ring 1", "Ring 2", "Trinket 1", "Trinket 2" }
local BOTTOM = { "Main hand", "Off hand", "Relic" }
local EMPTY_TEXTURE = "Interface\\PaperDoll\\UI-PaperDoll-Slot-"
local EMPTY_NAMES = {
    Shoulders = "Shoulder",
    Back = "Chest",
    ["Ring 1"] = "Finger",
    ["Ring 2"] = "Finger",
    ["Trinket 1"] = "Trinket",
    ["Trinket 2"] = "Trinket",
    ["Main hand"] = "MainHand",
    ["Off hand"] = "SecondaryHand",
}

-- Creating ------------------------------------------------------------------------------------------------------------

local function createModel(doll)
    -- A soft light behind the character.
    local glow = doll:CreateTexture(nil, "BORDER")
    glow:SetTexture(Theme.media .. "Glow")
    tint(glow, colors.glow, 0.55)
    glow:SetPoint("TOPLEFT", 20, -30)
    glow:SetPoint("BOTTOMRIGHT", -20, 60)
    local ok, model = pcall(CreateFrame, "DressUpModel", nil, doll)
    if not ok then
        ok, model = pcall(CreateFrame, "PlayerModel", nil, doll)
    end
    if not ok or not model then return nil end
    model:SetPoint("TOPLEFT", 72, -14)
    model:SetPoint("BOTTOMRIGHT", -72, 72)
    model:SetScript("OnModelLoaded", Doll.dress)
    return model
end

local function createSlot(doll, name, x, y)
    local slot = Widgets.icon(CreateFrame("Button", nil, doll), ICON)
    slot:SetPoint("TOPLEFT", x, -y)
    slot:SetFrameLevel(doll:GetFrameLevel() + 10)
    slot.select = shape(slot, "Ring12", colors.accent)
    slot.select:ClearAllPoints()
    slot.select:SetPoint("TOPLEFT", -5, 5)
    slot.select:SetPoint("BOTTOMRIGHT", 5, -5)
    slot.score = text(slot, 12, { color = colors.score, justify = "RIGHT", bold = true })
    slot.score:SetFont(Theme.media .. "Manrope-ExtraBold.ttf", 12, "OUTLINE")
    slot.score:SetPoint("BOTTOMRIGHT", -4, 4)
    shape(slot, "Fill12", colors.pureWhite, "HIGHLIGHT", 0.12)
    -- A dot that says whether the item has its best enchant.
    slot.dot = CreateFrame("Frame", nil, slot)
    slot.dot:SetSize(DOT, DOT)
    slot.dot:SetPoint("TOPRIGHT", -4, -4)
    shape(slot.dot, "Fill4", colors.black)
    slot.dot.fill = shape(slot.dot, "Fill4", colors.green, "ARTWORK")
    slot.dot.fill:ClearAllPoints()
    slot.dot.fill:SetPoint("TOPLEFT", 1, -1)
    slot.dot.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    -- How close the item is to the best one for the slot.
    slot.track = CreateFrame("Frame", nil, slot)
    slot.track:SetSize(TRACK, 3)
    slot.track:SetPoint("TOP", slot, "BOTTOM", 0, -2)
    local background = slot.track:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(unpack(colors.line))
    slot.fill = slot.track:CreateTexture(nil, "ARTWORK")
    slot.fill:SetPoint("LEFT")
    slot.fill:SetHeight(3)
    slot:SetScript("OnClick", function()
        if UI.tab == "BiS" then
            UI.openBisSlot(name)
        else
            UI.openSlot(name)
        end
    end)
    slot:SetScript("OnEnter", function(self)
        if self.item then
            Widgets.showItem(self, self.item)
        else
            Widgets.showHint(self, Format.slotName(name), "ANCHOR_RIGHT")
        end
    end)
    slot:SetScript("OnLeave", Widgets.hideTooltip)
    return slot
end

-- The sum, under the lower trinket as in Character Info.
local function createSum(doll)
    local sum = CreateFrame("Frame", nil, doll)
    sum:SetSize(110, 40)
    sum:SetPoint("TOPRIGHT", -18, -474)
    sum:SetFrameLevel(doll:GetFrameLevel() + 11)
    doll.total = text(sum, 22, { color = colors.sum, justify = "RIGHT", bold = true })
    doll.total:SetPoint("TOPRIGHT", 0, -2)
    Theme.diamond(sum, 20):SetPoint("RIGHT", doll.total, "LEFT", -5, 0)
    doll.change = text(sum, 13, { color = colors.green, justify = "RIGHT", bold = true })
    doll.change:SetPoint("TOPRIGHT", 0, -31)
    doll.over = text(sum, 13, { color = colors.red, justify = "RIGHT", bold = true })
    doll.over:SetPoint("TOPRIGHT", 0, -31)
    sum:EnableMouse(true)
    sum:SetScript("OnEnter", function(self)
        if not Util.isEmpty(self.reasons) then Widgets.showHint(self, table.concat(self.reasons, "\n")) end
    end)
    sum:SetScript("OnLeave", Widgets.hideTooltip)
    return sum
end

function Doll.create(parent)
    local doll = CreateFrame("Frame", nil, parent)
    doll:SetSize(WIDTH, UI.BODY_HEIGHT)
    shape(doll, "Fill18", colors.doll)
    doll.model = createModel(doll)
    doll.slots = {}
    for i, name in ipairs(LEFT) do
        doll.slots[name] = createSlot(doll, name, 18, 18 + (i - 1) * STEP)
    end
    for i, name in ipairs(RIGHT) do
        doll.slots[name] = createSlot(doll, name, WIDTH - 66, 18 + (i - 1) * STEP)
    end
    for i, name in ipairs(BOTTOM) do
        doll.slots[name] = createSlot(doll, name, WIDTH / 2 - 78 + (i - 1) * 54, 474)
    end
    doll.sum = createSum(doll)
    return doll
end

-- What it wears: the character's gear, the set of the Sets page or the outfit of the BiS page -------------------------

-- Shown if a set has no pieces for the role.
local SIMILAR_ROLE = { RANGED = "MELEE", TANK = "MELEE", MELEE = "TANK", HEALER = "CASTER", CASTER = "HEALER" }

-- The pieces of a set by slot, preferring the variant made for the profile's role.
function Doll.setPieces(set, profile)
    if set.shown then
        local role = profile.role or ""
        local _, any = next(set.shown)
        return set.shown[role] or set.shown.ANY or set.shown[SIMILAR_ROLE[role] or ""] or any
    end
    local pieces = {}
    for id in pairs(set.members) do
        local slot = ItemReader.slotGroup(id)
        if Slots.isPair(slot) then slot = pieces[slot .. " 1"] and slot .. " 2" or slot .. " 1" end
        if slot then pieces[slot] = id end
    end
    return pieces
end

function Doll.selectedSet() return UI.tab == "Sets" and UI.setName and SetBonuses.get(UI.setName) or nil end

function Doll.shownBuild(profile)
    return UI.tab == "BiS" and Builds.isReady(profile, UI.build) and Builds.get(profile, UI.build) or nil
end

-- The set's pieces by slot; one that is worn takes the place of another version of it.
local function shownSetPieces(set, gear)
    local pieces, worn = Util.copy(Doll.setPieces(set, gear)), {}
    for _, id in pairs(gear.plan) do
        local item = set.members[id] and gear.items[id]
        if item then
            pieces[item.slot], worn[item.slot] = id, true
        end
    end
    return pieces, worn
end

function Doll.dress()
    local model, profile = UI.doll.model, NS.Session.profile()
    if not model or not model.TryOn or not profile then return end
    local set, build = Doll.selectedSet(), Doll.shownBuild(profile)
    if not set and not build then return end
    pcall(function()
        model:Undress()
        for _, id in pairs(build and build.plan or Doll.setPieces(set, profile)) do
            model:TryOn("item:" .. id)
        end
    end)
end

local dressed
-- Loads the model again if it should wear something else.
local function drawModel(doll, view)
    if not doll.model then return end
    local build = Doll.shownBuild(view.profile)
    local plan = build and build.plan or view.gear.plan
    local parts = {
        UI.tab == "Sets" and tostring(UI.setName) or build and "bis" or "gear",
        view.key or "",
        view.profile.role or "",
    }
    if UI.tab ~= "Sets" then
        for _, slot in ipairs(Slots.list) do
            parts[#parts + 1] = tostring(plan[slot.name])
        end
    end
    local wanted = table.concat(parts, ":")
    if wanted == dressed then return end
    dressed = wanted
    pcall(doll.model.SetUnit, doll.model, "player", false, true)
    Doll.dress()
end

-- Drawing -------------------------------------------------------------------------------------------------------------

-- How close an item is to the best one, from 0 to 1, or nil if there is nothing to compare.
local function shareOfBest(profile, item, slot)
    local rate = Ranking.rate(profile, item, slot)
    if not rate then return nil end
    if UI.tab == "Gear" and Builds.isInBest(profile, item.id) then return 1 end
    return rate.best and math.min(1, rate.percent / 100)
end

local function drawTrack(slot, share)
    slot.track:SetShown(share ~= nil)
    if not share then return end
    slot.fill:SetWidth(math.max(1, TRACK * share))
    slot.fill:SetColorTexture(unpack(Theme.shareColor(share)))
end

local ENCHANT_COLORS = { best = colors.green, weaker = colors.score, none = colors.red }

-- On the outfit the best enchant is only named; on the worn gear a dot says how good the real one is.
local function drawEnchant(slot, name, view, item, build)
    local state
    slot.enchant = nil
    if item and build then
        local best = Format.bestEnchant(view.profile, item, name)
        slot.enchant = best and "Enchant: " .. best
    elseif item and UI.tab ~= "Sets" then
        slot.enchant, state = Format.wornEnchant(view.worn, name)
    end
    slot.dot:SetShown(state ~= nil)
    if state then tint(slot.dot.fill, ENCHANT_COLORS[state]) end
end

local function drawSlots(doll, view)
    local profile, gear, isScored = view.profile, view.gear, view.isScored
    local set = Doll.selectedSet()
    local build = not set and isScored and Doll.shownBuild(profile)
    local plan, wornPieces = build and build.plan or gear.plan, {}
    if set then
        plan, wornPieces = shownSetPieces(set, gear)
    elseif UI.tab == "Sets" then
        plan = {}
    end
    local items = build and build.items or gear.items
    local selected = UI.tab == "Gear" and UI.slot or UI.tab == "BiS" and UI.bisSlot
    for name, slot in pairs(doll.slots) do
        local id = plan[name]
        local item = id and isScored and items[id]
        slot:SetItem(id, EMPTY_TEXTURE .. (EMPTY_NAMES[name] or name))
        if wornPieces[name] or build and id and Util.contains(gear.plan, id) then tint(slot.ring, colors.green) end
        slot.select:SetShown(isScored and name == selected)
        tint(slot.select, colors.accent)
        slot:SetAlpha(UI.tab == "Sets" and not id and 0.3 or 1)
        drawEnchant(slot, name, view, item, build)
        local score = item and Scoring.rank(item, profile, name)
        slot.score:SetText(score and Format.points(score) or "")
        drawTrack(slot, item and UI.tab ~= "Sets" and not build and shareOfBest(profile, item, name) or nil)
    end
end

local function drawSum(doll, view)
    doll.sum:SetShown(view.isScored)
    if not view.isScored then return end
    local gear, total = view.gear, view.total.total
    local build = Doll.shownBuild(view.profile)
    if not build then
        doll.total:SetText(Format.points(total) .. (view.missing > 0 and "*" or ""))
        doll.change:SetText("")
        Parts.showExcess(doll.sum, doll.over, gear)
        return
    end
    -- The character wears the outfit, so the sum is that of the outfit.
    local change = build.total - total
    doll.total:SetText(Format.points(build.total))
    doll.change:SetText(math.abs(change) > 0.5 and Format.change(change) or "")
    doll.change:SetTextColor(unpack(change > 0 and colors.green or colors.red))
    Parts.showExcess(doll.sum, doll.over, Outfit.wear(view.profile, build.plan))
    -- The search has weighed the excess already; the reason stays in the tooltip.
    doll.over:SetText("")
end

function Doll.draw(doll, view)
    drawSum(doll, view)
    drawSlots(doll, view)
    if view.isFull then drawModel(doll, view) end
end
