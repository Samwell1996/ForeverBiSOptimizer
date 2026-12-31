local _, NS = ...
-- The window: profiles on top, tabs, the character on the left and the page of the tab on the right.
local Builds, Doll, Equipment, Outfit, ProfileBar = NS.Builds, NS.Doll, NS.Equipment, NS.Outfit, NS.ProfileBar
local ProfileDialog, SavedData, Session = NS.ProfileDialog, NS.SavedData, NS.Session
local Theme, UI, Widgets = NS.Theme, NS.UI, NS.Widgets
local colors, shape, text = Theme.colors, Theme.shape, Theme.text

local NAME = "ForeverBiSPlannerFrame"
local TABS = { "Gear", "Weights", "Sets", "BiS" }
local HEIGHT, MARGIN, TAB_BAR = 694, 22, 65
UI.WIDTH = 1080

-- Creating ------------------------------------------------------------------------------------------------------------

local function createFrame()
    local frame = CreateFrame("Frame", NAME, UIParent)
    frame:SetSize(UI.WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetScale(math.min(1, UIParent:GetWidth() * 0.95 / UI.WIDTH, UIParent:GetHeight() * 0.85 / HEIGHT))
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetScript("OnHide", function() Session.view(nil) end)
    local shadow = shape(frame, "Shadow", colors.black, "BACKGROUND", 0.7)
    shadow:SetDrawLayer("BACKGROUND", -8)
    shadow:ClearAllPoints()
    shadow:SetPoint("TOPLEFT", -22, 18)
    shadow:SetPoint("BOTTOMRIGHT", 22, -26)
    shape(frame, "Fill18", colors.window)
    shape(frame, "Line18", colors.line, "BORDER")
    local close = Widgets.button(frame, 44, 44, "×", function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", -22, -18)
    close.bg:Hide()
    close.label:SetTextColor(unpack(colors.muted))
    Theme.setFont(close.label, 22)
    if UISpecialFrames then table.insert(UISpecialFrames, NAME) end
    return frame
end

local function tabColor(name) return UI.tab == name and colors.white or colors.muted end

local function createTab(name, x)
    local tab = CreateFrame("Button", nil, UI.tabBar)
    tab.label = text(tab, 15, { color = colors.muted, justify = "CENTER", bold = true })
    tab.label:SetPoint("CENTER")
    tab.label:SetText(name)
    tab:SetSize(math.ceil(tab.label:GetStringWidth() or 50) + 8, 44)
    tab:SetPoint("TOPLEFT", x, 0)
    tab.under = tab:CreateTexture(nil, "OVERLAY")
    tab.under:SetHeight(3)
    tab.under:SetPoint("BOTTOMLEFT")
    tab.under:SetPoint("BOTTOMRIGHT")
    tab:SetScript("OnClick", function() UI.openTab(name) end)
    tab:SetScript("OnEnter", function(self) self.label:SetTextColor(unpack(colors.white)) end)
    tab:SetScript("OnLeave", function(self) self.label:SetTextColor(unpack(tabColor(name))) end)
    return tab
end

local function createTabBar(frame)
    UI.tabBar = CreateFrame("Frame", nil, frame)
    UI.tabBar:SetSize(UI.WIDTH, 45)
    local rule = UI.tabBar:CreateTexture(nil, "BACKGROUND")
    rule:SetColorTexture(unpack(colors.line))
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 1, 0)
    rule:SetPoint("BOTTOMRIGHT", -1, 0)
    UI.tabs, UI.talents = {}, {}
    local x = 26
    for _, name in ipairs(TABS) do
        UI.tabs[name] = createTab(name, x)
        x = x + UI.tabs[name]:GetWidth() + 28
    end
    for group = 1, 2 do
        UI.talents[group] = ProfileBar.createTalents(UI.tabBar, group)
    end
end

-- Shown instead of the pages while the class has no profile.
local function createStart(panel)
    local start = CreateFrame("Frame", nil, panel)
    start:SetAllPoints()
    local title = text(start, 24, { width = UI.PANEL_WIDTH, justify = "CENTER", bold = true })
    title:SetPoint("TOP", 0, -190)
    title:SetText("Create your profile")
    local about = text(start, 14, { color = colors.muted, width = 400, justify = "CENTER" })
    about:SetPoint("TOP", 0, -228)
    about:SetText("Say what each stat is worth to you, and every item in the game gets a score.")
    start.create = Widgets.button(start, 180, 44, "New profile", function() ProfileDialog.askClass() end)
    start.create:SetPoint("TOP", 0, -286)
    return start
end

local function create()
    local frame = createFrame()
    UI.frame, UI.profiles = frame, {}
    createTabBar(frame)
    UI.body = CreateFrame("Frame", nil, frame)
    UI.body:SetSize(UI.WIDTH - 2 * MARGIN, UI.BODY_HEIGHT)
    UI.doll = Doll.create(UI.body)
    UI.doll:SetPoint("TOPLEFT")
    local panel = CreateFrame("Frame", nil, UI.body)
    panel:SetSize(UI.PANEL_WIDTH, UI.BODY_HEIGHT)
    panel:SetPoint("TOPRIGHT")
    UI.pages = {}
    for _, name in ipairs(TABS) do
        UI.pages[name] = UI.pageModules[name].create(panel)
    end
    UI.start = createStart(panel)
    UI.notice = text(frame, 12, { color = colors.red, width = UI.PANEL_WIDTH, justify = "RIGHT" })
    UI.notice:SetPoint("BOTTOMRIGHT", -22, 4)
    UI.prompt = ProfileDialog.create(frame)
end

-- Places the tabs and pages below the profile buttons.
function UI.layout(top)
    UI.tabBar:ClearAllPoints()
    UI.tabBar:SetPoint("TOPLEFT", 0, -top)
    UI.body:ClearAllPoints()
    UI.body:SetPoint("TOPLEFT", MARGIN, -top - TAB_BAR)
    UI.frame:SetHeight(top + TAB_BAR + UI.BODY_HEIGHT + MARGIN)
end

-- Working out the outfits ---------------------------------------------------------------------------------------------

local isWorking = false
local function workOutOutfits()
    if isWorking then return end
    isWorking = true
    local function step()
        local profile = UI.frame:IsShown() and Session.profile()
        if profile and not Builds.step(profile) then
            C_Timer.After(0, step)
            return
        end
        isWorking = false
        if profile then UI.refresh(true) end
    end
    C_Timer.After(0, step)
end

-- Drawing -------------------------------------------------------------------------------------------------------------

local NO_PROFILE = { weights = {}, adjustments = {}, setPoints = {} }

-- What the parts of the window draw. isFull: the fields are filled in, too.
local function currentView(isFull)
    local profile, key = Session.profile()
    local gear = Equipment.gear(profile or NO_PROFILE)
    local worn = Equipment.enchantedGear(profile or NO_PROFILE)
    return {
        profile = profile or NO_PROFILE,
        key = key,
        isScored = profile ~= nil,
        gear = gear, -- as if every item had its best enchant, to compare it with others
        worn = worn, -- with the enchants it really has
        total = Outfit.total(worn),
        missing = Equipment.worn().missing,
        isFull = isFull,
    }
end

local function draw(isFull)
    local view = currentView(isFull)
    UI.start:SetShown(not view.isScored)
    Widgets.choose(UI.start.create, true)
    for name, page in pairs(UI.pages) do
        page:SetShown(view.isScored and name == UI.tab)
    end
    if view.isScored then
        UI.pageModules[UI.tab].draw(UI.pages[UI.tab], view)
        if view.total.invalid[1] then UI.setNotice(view.total.invalid[1]) end
        if not Builds.allReady(view.profile) then workOutOutfits() end
    end
    Doll.draw(UI.doll, view)
    NS.CharacterSum.draw()
end

-- Everything but the fields, for changes while typing.
function UI.refreshScores() draw(false) end

-- Refreshes that the user did not cause must not overwrite a field while it is typed in.
function UI.refresh(isBackground)
    if not UI.frame then return end
    ProfileBar.draw()
    for name, tab in pairs(UI.tabs) do
        tab.label:SetTextColor(unpack(tabColor(name)))
        tab.under:SetShown(name == UI.tab)
        tab.under:SetColorTexture(unpack(colors.accent))
    end
    local focus = isBackground and GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    draw(not (focus and focus.SetValue))
end

function UI.isOpen() return UI.frame ~= nil and UI.frame:IsShown() end

-- Opens or closes the window.
function UI.toggle()
    if not Session.ready then return end
    if UI.isOpen() then
        UI.frame:Hide()
        return
    end
    if not UI.frame then create() end
    Session.view(nil)
    Session.followTalents()
    UI.frame:Show()
    UI.refresh()
    -- Once per character: use the talents, or choose.
    local saved = SavedData.db.chars[Session.char]
    if saved and not saved.asked and Session.profile() then
        saved.asked = true
        ProfileDialog.askTalents(1, true)
    end
end
