-- Runs the whole addon against a small stand-in for the WoW client: opens every page, clicks and types.
-- Unknown widget methods raise an error. It cannot prove how the real client renders the window.
local class = UI_TEST_CLASS or os.getenv("UI_TEST_CLASS") or "DRUID"
local methods = {}
for name in
    ([[SetTexture SetColorTexture SetTextColor SetJustifyH SetAutoFocus SetMaxLetters SetCursorPosition
    SetFrameStrata SetMovable SetClampedToScreen EnableMouse EnableMouseWheel RegisterForDrag RegisterForClicks StartMoving
    StopMovingOrSizing SetHighlightTexture SetAlpha SetScale SetUnit Undress TryOn SetHyperlink
    SetTextureSliceMargins SetTextureSliceMode SetFont SetShadowOffset SetWordWrap SetTextInsets SetDrawLayer AddMaskTexture SetTexCoord HighlightText]]):gmatch(
        "%S+"
    )
do
    methods[name] = function() end
end
local all = {}
local focus
local function widget(kind, parent)
    local w = {
        kind = kind,
        parent = parent,
        shown = true,
        scripts = {},
        anchors = {},
        level = parent and parent.level or 0,
    }
    all[#all + 1] = w
    return setmetatable(w, {
        __index = function(_, k)
            if type(k) == "string" and k:match("^%u") and k ~= "SetValue" and k ~= "SetData" and k ~= "RefreshData" then
                return methods[k] or error("Unknown widget method " .. k, 2)
            end
        end,
    })
end
function methods:CreateTexture(_, layer)
    local t = widget("Texture", self)
    t.layer = layer
    return t
end
function methods:CreateFontString(_, layer, font)
    local t = widget("FontString", self)
    t.layer, t.font = layer, font
    return t
end
function methods:SetColorTexture(r, g, b, a) self.color = { r, g, b, a or 1 } end
function methods:SetTexture(t) self.texture = t end
function methods:SetTextColor(r, g, b)
    assert(type(r) == "number" and b)
    self.textColor = { r, g, b }
end
function methods:SetJustifyH(j) self.justify = j end
function methods:SetAlpha(a) self.alpha = a end
function methods:SetSize(w, h)
    self.w, self.h = w, h
end
function methods:SetWidth(w) self.w = w end
function methods:SetHeight(h) self.h = h end
function methods:GetWidth() return self.w or 1920 end
function methods:GetHeight() return self.h or 1080 end
function methods:SetPoint(...)
    local new = { ... }
    for i, a in ipairs(self.anchors) do
        if a[1] == new[1] then
            self.anchors[i] = new
            return
        end
    end
    self.anchors[#self.anchors + 1] = new
end
function CreateColor(r, g, b, a) return { r, g, b, a or 1 } end
function methods:SetGradient(way, low, high)
    assert(way == "VERTICAL")
    self.low, self.high = low, high
end
RAID_CLASS_COLORS = {}
for name, c in pairs({
    WARRIOR = "C69B6D",
    PALADIN = "F48CBA",
    HUNTER = "AAD372",
    ROGUE = "FFF468",
    PRIEST = "FFFFFF",
    SHAMAN = "0070DD",
    MAGE = "3FC7EB",
    WARLOCK = "8788EE",
    DRUID = "FF7C0A",
}) do
    RAID_CLASS_COLORS[name] = {
        r = tonumber(c:sub(1, 2), 16) / 255,
        g = tonumber(c:sub(3, 4), 16) / 255,
        b = tonumber(c:sub(5, 6), 16) / 255,
    }
end
function methods:CreateMaskTexture() return widget("MaskTexture", self) end
function methods:SetVertexColor(r, g, b, a)
    assert(r and g and b)
    self.tint = { r, g, b, a or 1 }
end
function methods:SetFont(path, size)
    assert(size)
    self.size, self.bold = size, path:find("ExtraBold") ~= nil
    return true
end
function methods:SetWordWrap(v) self.oneLine = not v end
function methods:SetDrawLayer(l, n)
    self.layer, self.sub = l, n
end
function methods:GetBottom() return self.bottom or 500 end
function methods:ClearAllPoints() self.anchors = {} end
function methods:SetAllPoints() self.anchors = { { "TOPLEFT" }, { "BOTTOMRIGHT" } } end
function methods:SetFrameLevel(n) self.level = n end
function methods:GetFrameLevel() return self.level end
function methods:GetEffectiveScale() return 1 end
function methods:GetCenter() return 0, 0 end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:SetShown(v)
    assert(type(v) == "boolean")
    self.shown = v
end
function methods:IsShown() return self.shown end
function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:HookScript(name, fn) self.scripts[name] = fn end
function methods:RegisterEvent(e)
    self.events = self.events or {}
    self.events[e] = true
end
function methods:UnregisterEvent(e) self.events[e] = nil end
function methods:SetText(t)
    assert(type(t) == "string" or type(t) == "number")
    self.text = tostring(t)
end
function methods:GetText() return self.text or "" end
function methods:GetStringWidth()
    return #((self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * (self.size or 12) * 0.58
end
function methods:GetStringHeight()
    local lines = 0
    for part in ((self.text or "") .. "\n"):gmatch("(.-)\n") do
        lines = lines + math.max(1, math.ceil(#part * (self.size or 12) * 0.53 / (self.w or 9999)))
    end
    return lines * (self.size or 12) * 1.3
end
function methods:SetFocus() focus = self end
function methods:ClearFocus()
    if focus == self then focus = nil end
end

unpack = unpack or table.unpack
UIParent = widget("Frame")
Minimap = widget("Frame", UIParent)
Minimap.w, Minimap.h = 140, 140
CharacterFrame = widget("Frame", UIParent)
CharacterTrinket1Slot = widget("Button", CharacterFrame)
GameTooltip = widget("GameTooltip", UIParent)
GameTooltip.lines = {}
function GameTooltip:SetOwner() self.lines = {} end
function GameTooltip:AddLine(t)
    assert(type(t) == "string")
    self.lines[#self.lines + 1] = t
end
function GameTooltip:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. ": " .. b end
function GameTooltip:GetItem() end
UISpecialFrames, SlashCmdList = {}, {}
function CreateFrame(kind, name, parent)
    local w = widget(kind, parent)
    if name then _G[name] = w end
    return w
end
function GetCurrentKeyBoardFocus() return focus end
function GetLocale() return "enUS" end
local clock = 0
function GetTime()
    clock = clock + 10
    return clock
end
local shift = false
function IsShiftKeyDown() return shift end
function UnitClass() return class, class end
function UnitFactionGroup() return "Alliance" end
function UnitLevel() return 60 end
function UnitGUID() return "Player-1" end
C_Timer = {
    After = function(_, fn) fn() end,
    NewTicker = function(_, fn)
        local t = {}
        function t:Cancel() self.done = true end
        for _ = 1, 3 do
            fn(t)
        end
        return t
    end,
}
-- Primary and secondary talents as Forever gives them: a config each, the trees as groups of one trait tree in any
-- order, and no answer for a tree without points. The class has a single specialization without points.
local spentIn, active = { [101] = { 0, 5, 46 }, [102] = { 5, 46, 0 } }, 1
C_SpecializationInfo = {
    GetActiveSpecGroup = function() return active end,
    GetSpecialization = function() return 1 end,
    GetSpecializationInfo = function() return 1484, "Druid", "", 1, "DAMAGER", 1, 0 end,
    GetCombatConfigIDForSpecGroup = function(group) return 100 + group end,
}
C_Traits = {
    GetConfigInfo = function(config) return { ID = config, treeIDs = { 501 } } end,
    GetGroupDisplayInfoByTreeID = function(t)
        assert(t == 501)
        return { { groupID = 33, orderIndex = 3 }, { groupID = 11, orderIndex = 1 }, { groupID = 22, orderIndex = 2 } }
    end,
    GetGroupCurrencyInfo = function(config, ids)
        local out = {}
        for _, id in ipairs(ids) do
            local n = spentIn[config][id / 11]
            if n > 0 then
                out[#out + 1] =
                    { traitNodeGroupID = id, currencyInfos = { { traitCurrencyID = 1, quantity = 0, spent = n } } }
            end
        end
        return out
    end,
}
function GetNumSpecGroups() return 2 end
local postCall
Enum = { TooltipDataType = { Item = 0 } }
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCall = fn end }
ITEM_QUALITY_COLORS =
    { [2] = { r = 0.12, g = 1, b = 0 }, [3] = { r = 0, g = 0.44, b = 0.87 }, [4] = { r = 0.64, g = 0.21, b = 0.93 } }
-- Not in the built-in database, so it is read from its tooltip.
local items = {
    [999001] = {
        "Test Ring",
        "INVTYPE_FINGER",
        { "+10 Spirit", "Use: Something odd.", "Test Pair (0/2)", "(2) Set: +24 Attack Power." },
    },
}
local worn = { [1] = 280977, [3] = 280976, [5] = 280974, [11] = 999001, [14] = 19288, [16] = 13360 }
local bag = { 278318 }
local function id(v) return tonumber(tostring(v):match("item:(%d+)") or v) end
local function link(i) return i and "|Hitem:" .. i .. ":0|h[x]|h" end
function GetInventoryItemLink(_, slot) return link(worn[slot]) end
C_Container = {
    GetContainerNumSlots = function(b) return b == 0 and #bag or 0 end,
    GetContainerItemLink = function(_, i) return link(bag[i]) end,
}
C_Item = {
    GetItemInfo = function(v)
        local t = items[id(v)]
        if t then return t[1], nil, 4, 65, 60, "", "", 1, t[2] end
    end,
    GetItemInfoInstant = function(v)
        local t = items[id(v)]
        return id(v), "", "", t and t[2] or "INVTYPE_HEAD"
    end,
    GetItemIconByID = function(v) return "icon" .. v end,
    GetItemQualityByID = function() return 4 end,
    GetItemNameByID = function() end,
}
C_TooltipInfo = {
    GetHyperlink = function(v)
        local t = items[id(v)]
        if not t then return end
        local lines = { { leftText = t[1] } }
        for _, l in ipairs(t[3]) do
            lines[#lines + 1] = { leftText = l }
        end
        return { lines = lines }
    end,
}

local NS = dofile("tests/load_addon.lua")()
local Session, SavedData = NS.Session, NS.SavedData
local events
for _, w in ipairs(all) do
    if w.events and w.events.ADDON_LOADED then events = w end
end
local function fire(e, ...) events.scripts.OnEvent(events, e, ...) end
fire("ADDON_LOADED", "ForeverBiSPlanner")
assert(SLASH_FOREVERBISOPTIMIZER1 == "/fbo")
assert(SLASH_FOREVERBISOPTIMIZER2 == "/foreverbisoptimizer")
fire("PLAYER_ENTERING_WORLD")
local U = NS.UI
local function click(b, mouse)
    assert(b.shown, "hidden button")
    b.scripts.OnClick(b, mouse or "LeftButton")
end
local function type_(e, t)
    e:SetFocus()
    e:SetText(t)
    if e.scripts.OnTextChanged then e.scripts.OnTextChanged(e, true) end
end
local function number(t) return tonumber((t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%*", ""))) end
local function dump(name)
    if UI_TEST_DUMP then UI_TEST_DUMP(name, U.frame, all) end
end
local function plus()
    for _, b in ipairs(U.profiles) do
        if b.shown and b.label.text == "+" then return b end
    end
end
local function named(n)
    for _, b in ipairs(U.profiles) do
        if b.shown and b.label.text == n then return b end
    end
end
local function hover(i)
    GameTooltip:Show()
    postCall(GameTooltip, { hyperlink = link(i) })
    return NS.TooltipCard.cards[GameTooltip]
end
local function choose(label)
    for _, b in ipairs(U.prompt.grid) do
        if b.shown and b.label.text == label then return click(b) end
    end
    error("no choice " .. label)
end
SlashCmdList.FOREVERBISOPTIMIZER()
-- The first time, it asks whose talents score the gear: primary, then secondary.
assert(
    U.prompt.shown
        and U.prompt.title.text == "Primary talents  0 / 5 / 46"
        and U.prompt.grid[1].label.text == "By talents"
)
dump("intro")
choose("By talents")
assert(U.prompt.shown and U.prompt.title.text == "Secondary talents  5 / 46 / 0")
click(U.prompt.cancel)
SlashCmdList.FOREVERBISOPTIMIZER()
SlashCmdList.FOREVERBISOPTIMIZER()
assert(U.frame.shown and not U.prompt.shown, "asks once")

-- Every specialization of the class has a button before "+", and the talents choose the active one.
for i, spec in ipairs(NS.specs[class]) do
    assert(
        U.profiles[i].shown and U.profiles[i].label.text == (class == "DRUID" and i == 3 and "Resto Druid" or spec.name),
        spec.name
    )
end
assert(U.profiles[#NS.specs[class] + 1] == plus() and Session.profile().base == NS.specs[class][3].name)
if class ~= "DRUID" then
    dump("start")
    click(plus())
    assert(U.prompt.shown and #U.prompt.grid == 9)
    dump("class")
    choose(class:sub(1, 1) .. class:sub(2):lower())
    dump("spec")
    click(U.prompt.back)
    choose(class:sub(1, 1) .. class:sub(2):lower())
    choose(NS.specs[class][1].name)
    assert(
        U.tab == "Weights"
            and U.pages.Weights.note.text:find("^Starting numbers from ")
            and Session.profile().name == NS.specs[class][1].name .. " 2"
    )
    type_(U.pages.Weights.name, "Mine")
    assert(named("Mine"))
    assert(Session.profile().role == NS.specs[class][1].role and not U.prompt.shown)
end

-- Three outfits to aim for; the character on the left wears the chosen one.
click(U.tabs.BiS)
do
    local s = U.pages.BiS
    assert(s.shown and s.cards.best.share.text == "100%" and s.list.rows[7].shown)
    dump("bis")
    for _, kind in ipairs(NS.Builds.kinds) do
        click(s.cards[kind])
        assert(U.build == kind and s.cards[kind].line.shown and U.doll.total.text == s.cards[kind].score.text)
        assert(number(s.cards[kind].score.text) <= number(s.cards.best.score.text))
        dump("bis-" .. kind)
    end
    -- A slot of the outfit, in the list or on the character, lists the best items for it on the same page.
    click(s.cards.best)
    click(s.list.rows[2])
    assert(U.tab == "BiS" and U.bisSlot == "Neck" and s.yours.text:find("^Neck"))
    click(U.doll.slots.Head)
    assert(
        U.tab == "BiS"
            and U.bisSlot == "Head"
            and s.list.rows[1].sub.text:find("^#1")
            and U.doll.slots.Head.select.shown
            and not s.bar.shown
    )
    dump("bis-slot")
    local first = NS.Ranking.list(Session.profile(), "Head")[1].item
    assert(s.list.rows[1].name.text == first.name)
    click(U.doll.slots["Main hand"])
    assert(s.list.rows[1].shown)
    click(s.back)
    assert(not U.bisSlot and s.bar.shown and s.list.rows[1].sub.text:find("^Head"))
    click(U.tabs.Gear)
    click(U.doll.slots.Head)
end
-- Everyone: 3 pages render, every slot has upgrades or says why not, and the class's sets are listed.
for _, tab in ipairs({ "Weights", "Sets", "Gear" }) do
    click(U.tabs[tab])
    assert(U.pages[tab].shown)
    dump(tab:lower())
end
local g = U.pages.Gear
for _, slot in ipairs(NS.Slots.list) do
    click(U.doll.slots[slot.name])
    assert(g.list.rows[1].shown ~= g.empty.shown, slot.name)
end
click(U.doll.slots["Trinket 2"])
dump("trinket")
click(U.tabs.Sets)
for _, row in ipairs(U.pages.Sets.list.rows) do
    if row.shown then
        click(row)
        assert(
            not NS.SetCatalog.byName[U.setName]
                or U.pages.Sets.bonuses[2].shown and (U.doll.slots.Head.item or U.doll.slots.Waist.item),
            U.setName
        )
        if U.setName:find("^Lieutenant") then dump("sets2") end
    end
end
click(U.doll.slots.Head)
assert(U.tab == "Gear" and U.slot == "Head", "a slot leads back to Gear")
if class ~= "DRUID" then
    -- Too much hit: a red minus next to the sum and on the item, with the reason when hovered.
    if class == "HUNTER" then
        local mine, before = select(2, Session.profile()), {}
        for slot, item in pairs(worn) do
            before[slot] = item
        end
        click(named("Marksmanship"))
        local ids = {
            Head = 1,
            Neck = 2,
            Shoulders = 3,
            Chest = 5,
            Waist = 6,
            Legs = 7,
            Feet = 8,
            Wrists = 9,
            Hands = 10,
            ["Ring 1"] = 11,
            ["Ring 2"] = 12,
            ["Trinket 1"] = 13,
            ["Trinket 2"] = 14,
            Back = 15,
            ["Main hand"] = 16,
            Relic = 18,
        }
        for slot, id in pairs(NS.Builds.get(Session.profile(), "raw").plan) do
            if ids[slot] then worn[ids[slot]] = id end
        end
        fire("PLAYER_EQUIPMENT_CHANGED")
        click(U.doll.slots["Ring 2"])
        assert(U.doll.over.text:find("^%-%d+$") and g.card.over.text:find("^%-%d+$"), "over the cap")
        U.doll.sum.scripts.OnEnter(U.doll.sum)
        assert(GameTooltip.lines[1]:find("^Hit is over the cap: "))
        dump("over")
        for _, id in pairs(ids) do
            worn[id] = before[id]
        end
        fire("PLAYER_EQUIPMENT_CHANGED")
        click(U.doll.slots.Head)
        assert(U.doll.over.text == "" and g.card.over.text == "")
        click(named("Mine"))
        assert(select(2, Session.profile()) == mine)
    end
    -- A specialization keeps one profile: the ready one can go only while there is an own one. Any can be renamed.
    local count, first = #NS.specs[class], NS.specs[class][1].name
    click(U.profiles[2], "RightButton")
    assert(U.prompt.shown and not U.prompt.delete.shown)
    click(U.prompt.cancel)
    click(named(first), "RightButton")
    click(U.prompt.delete)
    click(U.prompt.delete)
    assert(not named(first))
    fire("PLAYER_ENTERING_WORLD")
    assert(#NS.Profiles.visible(SavedData.db, class) == count, "stays deleted")
    click(named("Mine"), "RightButton")
    assert(not U.prompt.delete.shown, "the last one stays")
    type_(U.prompt.input, "Only")
    click(U.prompt.save)
    assert(named("Only") and not U.start.shown)
    print("UI smoke test passed for " .. class)
    return
end

local p, key = Session.profile()
assert(
    key == "resto-druid"
        and p.name == "Resto Druid"
        and named("Resto Druid")
        and #NS.Profiles.visible(SavedData.db, class) == 4
)
local sum = number(U.doll.total.text)
assert(number(NS.CharacterSum.frame.text.text) == sum, "the same sum in Character Info")
-- New talents change the total by themselves, and changing back restores it.
active = 2
fire("ACTIVE_TALENT_GROUP_CHANGED")
assert(Session.profile().name == "Feral")
assert(number(NS.CharacterSum.frame.text.text) ~= sum, "follows talents")
NS.CharacterSum.frame.scripts.OnEnter(NS.CharacterSum.frame)
assert(GameTooltip.lines[1] == "Feral")
-- After the change of talents, healer gear is worth little and feral gear raises the total.
do
    local before, inHealerGear = {}, number(NS.CharacterSum.frame.text.text)
    for slot, item in pairs(worn) do
        before[slot] = item
    end
    for slot, name in pairs({ [1] = "Head", [3] = "Shoulders", [5] = "Chest", [7] = "Legs" }) do
        local pool, best = NS.ItemDatabase.pool(name)
        for _, item in ipairs(pool) do
            local n =
                NS.Scoring.item(item, { weights = NS.specs.DRUID[2].weights, role = "MELEE", adjustments = {} }, name)
            if not best or n > best.n then best = { n = n, id = item.id } end
        end
        worn[slot] = best.id
    end
    fire("PLAYER_EQUIPMENT_CHANGED")
    local inFeralGear = number(NS.CharacterSum.frame.text.text)
    assert(inFeralGear > inHealerGear * 1.4, inHealerGear .. " -> " .. inFeralGear)
    if UI_TEST_DUMP then print("feral total", inHealerGear, inFeralGear) end
    for slot in pairs(worn) do
        worn[slot] = before[slot]
    end
end
active = 1
fire("ACTIVE_TALENT_GROUP_CHANGED")
assert(Session.talents.trees[1] == 3 and number(NS.CharacterSum.frame.text.text) == sum)
-- Looking at another profile changes neither the talents nor Character Info.
local function chip(group) return U.talents[group].label.text end
assert(
    chip(1) == "Primary · Resto Druid"
        and chip(2) == "Secondary · Feral"
        and U.talents[1].dot.shown
        and not U.talents[2].dot.shown
)
dump("talents")
click(named("Balance"))
assert(
    Session.profile().name == "Balance"
        and chip(1) == "Primary · Resto Druid"
        and number(NS.CharacterSum.frame.text.text) == sum
)
-- Primary and Secondary open a dialog to choose.
click(U.talents[2])
assert(U.prompt.shown)
dump("choose")
choose("Bear")
assert(
    chip(2) == "Secondary · Bear"
        and chip(1) == "Primary · Resto Druid"
        and Session.profile().name == "Bear"
        and number(NS.CharacterSum.frame.text.text) == sum
)
active = 2
fire("ACTIVE_TALENT_GROUP_CHANGED")
assert(Session.profile().name == "Bear" and U.talents[2].dot.shown and number(NS.CharacterSum.frame.text.text) ~= sum)
click(U.talents[2])
choose("By talents")
assert(chip(2) == "Secondary · Bear")
click(U.talents[2])
choose("Feral")
active = 1
fire("ACTIVE_TALENT_GROUP_CHANGED")
assert(Session.profile().name == "Resto Druid" and number(NS.CharacterSum.frame.text.text) == sum)
-- Other talents in the same group bring their profile, too.
spentIn[101] = { 41, 0, 10 }
fire("TRAIT_CONFIG_UPDATED")
assert(Session.profile().name == "Balance" and chip(1) == "Primary · Balance")
spentIn[101] = { 0, 5, 46 }
fire("TRAIT_CONFIG_UPDATED")
assert(chip(1) == "Primary · Resto Druid" and number(NS.CharacterSum.frame.text.text) == sum)
-- The card of the worn item, and better ones below it.
assert(g.card.best.text:find("^Best: Living Crown") and g.card.share.text == "80%", g.card.share.text)
assert(g.card.name.text == "Grovekeeper Cover" and g.card.sub.text:find("Onyxia"))
assert(g.list.rows[1].delta.text:find("^%+%d"))
assert(
    g.list.rows[1].name.text ~= "Living Crown" or g.list.rows[1].stats.text == "73 Healing · 14 Spirit · 18 Intellect"
)
assert(U.doll.slots.Head.track.shown and not U.doll.slots.Neck.track.shown)
-- A set worth more than any other item: the items with a higher place are still there, with the loss.
Session.profile().setPoints["Grovekeeper Raiment"] = { [3] = 500 }
U.refresh()
assert(
    g.head.text == "Higher score, but no gain for you"
        and g.list.rows[1].place.text
        and g.list.rows[1].delta.text:find("^%-%d")
        and g.list.rows[1].sub.text:find("Breaks 3%-set %-500")
)
dump("set")
Session.profile().setPoints["Grovekeeper Raiment"] = nil
U.refresh()
assert(g.head.text == "Better for you")
-- Mini tooltip: rank, score and comparison, without touching the item tooltip.
GameTooltip.lines = {}
local card = hover(278940)
assert(
    card.shown and card.score.text == "104" and card.delta.text:find("^%+%d") and #GameTooltip.lines == 0,
    card.score.text
)
assert(
    card.rows[1].name.text == "Druid"
        and card.rows[1].icon.shown
        and card.rows[1].icon.texture:find("ClassIcon_DRUID")
        and not card.rows[1].place.shown
)
assert(
    card.rows[2].name.text == "Resto"
        and card.rows[1].line.shown
        and not card.rows[2].line.shown
        and card.rows[2].place.text:find("^#2 .+%(%d+%%%)")
        and not card.rows[2].icon.shown
)
do
    -- Every class once, with at least one specialization below it.
    local seen, last = {}, nil
    for _, row in ipairs(card.rows) do
        if row.shown then
            if row.icon.shown then
                assert(not seen[row.name.text] and last ~= "class")
                seen[row.name.text] = true
                last = "class"
            else
                assert(row.place.text ~= "")
                last = "spec"
            end
        end
    end
    assert(last == "spec")
end
GameTooltip.w = 260
if UI_TEST_DUMP then
    card.parent = nil
    card.scripts.OnUpdate(card, 1)
    UI_TEST_DUMP("tip", card, all)
end
GameTooltip.bottom = 20
card.scripts.OnUpdate(card, 1)
assert(card.anchors[1][1] == "BOTTOMLEFT", "moves above without room below")
GameTooltip.bottom = nil
assert(hover(280977).delta.text == "equipped")
for _, row in ipairs(hover(14553).rows) do
    assert(
        not row.shown
            or row.icon.shown
            or row.place.text:find("^BiS")
            or tonumber(row.place.text:match("^#(%d+)")) <= 10,
        "top ten only"
    )
end
GameTooltip.scripts.OnTooltipCleared()
assert(not card.shown)
assert(not hover(7922).shown, "nobody wants it")
-- An unknown item is read from its tooltip, its set is learned, and its effect asks for points.
assert(hover(999001).delta.text == "effect not counted" and SavedData.db.sets["Test Pair"].members[999001])
-- Suggestions only inform: there is nothing to click, and nothing to try on.
assert(not g.list.rows[1].scripts.OnClick and not g.reset and U.doll.change.text == "")
-- With a staff in both hands every one-handed weapon is shown with the off hand that goes with it.
do
    local had = worn[16]
    worn[16] = NS.Ranking.list(p, "Two-hand")[1].item.id
    fire("PLAYER_EQUIPMENT_CHANGED")
    click(U.doll.slots["Main hand"])
    assert(g.card.best.text:find("^Best: .+ %+ .+") and g.list.rows[1].sub.text:find("^With "))
    dump("staff")
    click(U.doll.slots["Off hand"])
    assert(g.list.rows[1].shown and g.list.rows[1].sub.text:find("^With "))
    worn[16] = had
    fire("PLAYER_EQUIPMENT_CHANGED")
    click(U.doll.slots.Head)
end
-- Search finds any item, for any slot, by name or ID.
type_(g.search, "darkmoon card")
assert(g.head.text == "Search results" and g.list.rows[1].sub.text:find("^Trinket"))
dump("search")
type_(g.search, "278940")
assert(g.list.rows[1].name.text == "Circlet of Preserved Moments" and not g.list.rows[2].shown)
type_(g.search, "")
-- The user's points on a trinket and on a set bonus count immediately.
click(U.doll.slots["Trinket 2"])
type_(g.card.points, "25")
assert(
    p.adjustments[19288] == 25 and math.abs(number(U.doll.total.text) - (sum - 51 + 25)) <= 1,
    "replaces the calculated value"
)
click(U.tabs.Sets)
for _, row in ipairs(U.pages.Sets.list.rows) do
    if row.shown and row.label.text == "Grovekeeper Raiment" then click(row) end
end
for _, row in ipairs(U.pages.Sets.list.rows) do
    for _, other in ipairs({ "Rage", "Eclipse", "Ferocity" }) do
        assert(not row.shown or row.label.text ~= "Grovekeeper " .. other, "sets of other roles")
    end
end
local bonus = U.pages.Sets.bonuses[2]
assert(bonus.points.text == "?", "asks for a value")
type_(bonus.points, "0")
assert(p.setPoints["Grovekeeper Raiment"][3] == 0, "0 is an answer")
type_(bonus.points, "40")
assert(p.setPoints["Grovekeeper Raiment"][3] == 40)
local withPoints = number(U.doll.total.text)
assert(math.abs(withPoints - (sum - 51 + 25 + 40)) <= 1)
type_(bonus.points, "")
assert(p.setPoints["Grovekeeper Raiment"][3] == nil)
bonus.points.scripts.OnEditFocusLost(bonus.points)
assert(bonus.points.text == "?", "clearing brings the calculated value back")
type_(bonus.points, "40")
type_(bonus.points, "abc")
assert(p.setPoints["Grovekeeper Raiment"][3] == 40)
-- A background refresh keeps the text being typed.
fire("PLAYER_EQUIPMENT_CHANGED")
assert(bonus.points.text == "abc")
-- Weights count once they are applied: everything is ranked again, and the BiS is searched and kept.
click(U.tabs.Weights)
local w = U.pages.Weights
type_(w.fields.spirit, "0,5")
assert(p.weights.spirit == 1.5 and number(U.doll.total.text) == withPoints)
click(U.tabs.Gear)
click(U.tabs.Weights)
assert(w.fields.spirit.text == "0.5", "a typed number waits for Apply")
local before = p.outfits
dump("apply")
click(w.apply)
assert(p.weights.spirit == 0.5 and number(U.doll.total.text) < withPoints)
assert(p.outfits ~= before and NS.Builds.allReady(p) and w.apply.label.text == "Apply")
-- "+" adds a button on top; the new profile is active and can be renamed and deleted.
click(plus())
choose("Druid")
choose("Restoration")
type_(U.pages.Weights.name, "My PvP")
assert(Session.profile().name == "My PvP" and Session.profile().weights.spirit == 1.5)
fire("PLAYER_EQUIPMENT_CHANGED")
assert(U.pages.Weights.name.text == "My PvP")
U.tab = "Gear"
U.refresh()
dump("custom")
click(named("My PvP"), "RightButton")
type_(U.prompt.input, "Raid")
click(U.prompt.save)
assert(named("Raid"))
click(named("Raid"), "RightButton")
click(U.prompt.delete)
assert(named("Raid"))
click(U.prompt.delete)
assert(not named("Raid") and select(2, Session.profile()) == "resto-druid")
-- A profile for another class brings that class's stats, sets and items.
click(plus())
choose("Warrior")
choose("Fury")
assert(
    U.pages.Weights.fields.offhandDps
        and not U.pages.Weights.fields.healing
        and U.pages.Weights.fields.strength.text == "2.2"
)
click(U.tabs.Sets)
assert(U.pages.Sets.list.rows[1].label.text == "Battlegear of Valor")
assert(hover(7922).mine.shown and not hover(7922).rows[1].shown, "a score, but not in the top ten")
click(U.tabs.Gear)
assert(g.list.rows[1].shown)
assert(math.abs(NS.Theme.colors.accent[3] - 0x6D / 255) < 0.01, "the window takes the class color")
dump("custom2")
click(named("Resto Druid"))
assert(NS.Context.class == "DRUID" and not hover(7922).shown)
for i = 1, 12 do
    click(plus())
    choose("Druid")
    choose("Empty")
end
assert(U.frame.h > 694 and Session.profile().weights.healing == 0, "profile buttons wrap, empty profile")
print("UI smoke test passed for " .. class)
