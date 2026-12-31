local _, NS = ...
-- The dialog over the window. It makes, renames and deletes profiles, and chooses which one goes with the talents.
local Classes, Format, Profiles, SavedData, Session = NS.Classes, NS.Format, NS.Profiles, NS.SavedData, NS.Session
local TalentProfiles, Talents, Theme, UI, Util, Widgets =
    NS.TalentProfiles, NS.Talents, NS.Theme, NS.UI, NS.Util, NS.Widgets
local colors, shape, text = Theme.colors, Theme.shape, Theme.text
local ProfileDialog = {}
NS.ProfileDialog = ProfileDialog

local COLUMNS, CHOICE_WIDTH, CHOICE_HEIGHT, GAP = 3, 133, 48, 8
local GRID_TOP, BUTTONS_HEIGHT, EDIT_HEIGHT = 88, 72, 174
local NAME_LENGTH = 24

-- Creating ------------------------------------------------------------------------------------------------------------

local function close()
    UI.prompt:Hide()
    UI.prompt.key = nil
end

local function saveName()
    local dialog = UI.prompt
    local name = Util.trim(dialog.input:GetText())
    if name == "" then
        dialog.input:SetFocus()
        return
    end
    SavedData.db.profiles[dialog.key].name = name
    close()
    UI.refresh()
end

-- The first click asks once more.
local function deleteProfile(button)
    local dialog = UI.prompt
    if not dialog.isSure then
        dialog.isSure = true
        button.label:SetText("Really delete?")
        return
    end
    Profiles.remove(SavedData.db, dialog.key)
    close()
    UI.refresh()
end

function ProfileDialog.create(window)
    local shade = CreateFrame("Frame", nil, window)
    shade:SetAllPoints()
    shade:SetFrameLevel(window:GetFrameLevel() + 100)
    shade:EnableMouse(true)
    shape(shade, "Fill18", colors.black, nil, 0.6)

    local dialog = CreateFrame("Frame", nil, shade)
    dialog:SetWidth(460)
    dialog:SetPoint("TOP", 0, -120)
    dialog:EnableMouse(true)
    shape(dialog, "Fill18", colors.window)
    shape(dialog, "Line18", colors.line, "BORDER")
    -- The shade shows and hides together with the dialog.
    local show, hide = dialog.Show, dialog.Hide
    function dialog:Show()
        shade:Show()
        show(self)
    end
    function dialog:Hide()
        hide(self)
        shade:Hide()
    end

    dialog.grid = {}
    dialog.title = text(dialog, 18, { bold = true })
    dialog.title:SetPoint("TOPLEFT", 22, -20)
    dialog.about = text(dialog, 13, { color = colors.muted })
    dialog.about:SetPoint("TOPLEFT", 22, -52)
    dialog.input = Widgets.edit(dialog, 416)
    dialog.input:SetPoint("TOPLEFT", 22, -54)
    dialog.input:SetMaxLetters(NAME_LENGTH)
    dialog.input:SetScript("OnEnterPressed", saveName)
    dialog.input:SetScript("OnEscapePressed", close)
    dialog.cancel = Widgets.button(dialog, 100, 40, "Cancel", close)
    dialog.cancel:SetPoint("BOTTOMRIGHT", -22, 20)
    dialog.save = Widgets.button(dialog, 100, 40, "Save", saveName)
    dialog.save:SetPoint("RIGHT", dialog.cancel, "LEFT", -8, 0)
    dialog.back = Widgets.button(dialog, 100, 40, "Back", function() ProfileDialog.askClass() end)
    dialog.back:SetPoint("BOTTOMLEFT", 22, 20)
    dialog.delete = Widgets.button(dialog, 130, 40, "Delete", deleteProfile)
    dialog.delete:SetPoint("BOTTOMLEFT", 22, 20)
    Widgets.choose(dialog.delete, false, colors.red)
    dialog:Hide()
    return dialog
end

-- Filling -------------------------------------------------------------------------------------------------------------

local function choiceButton(dialog, index)
    if not dialog.grid[index] then
        local button = Widgets.button(dialog, CHOICE_WIDTH, CHOICE_HEIGHT)
        local column, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
        button:SetPoint("TOPLEFT", 22 + column * (CHOICE_WIDTH + GAP), -GRID_TOP - row * (CHOICE_HEIGHT + GAP))
        dialog.grid[index] = button
    end
    return dialog.grid[index]
end

-- Fills the grid with {label=, color=, isChosen=, pick=function} choices.
local function setChoices(dialog, choices)
    for i = 1, math.max(#choices, #dialog.grid) do
        local button, choice = choiceButton(dialog, i), choices[i]
        button:SetShown(choice ~= nil)
        if choice then
            button.label:SetText(choice.label)
            Widgets.choose(button, choice.isChosen, choice.color)
            button:SetScript("OnClick", choice.pick)
        end
    end
    local rows = math.ceil(#choices / COLUMNS)
    dialog:SetHeight(GRID_TOP + rows * (CHOICE_HEIGHT + GAP) + BUTTONS_HEIGHT)
end

-- step: "class", "spec", "talents" or "edit"
local function setStep(dialog, step, title, about)
    local isEdit = step == "edit"
    Widgets.choose(dialog.save, true)
    dialog.title:SetText(title)
    dialog.about:SetText(about or "")
    dialog.input:SetShown(isEdit)
    dialog.delete:SetShown(isEdit)
    dialog.save:SetShown(isEdit)
    dialog.back:SetShown(step == "spec")
end

-- A new profile: a class, then a specialization, and it opens the weights that came with it ---------------------------

local function createProfile(class, spec)
    local name = spec and spec.name or Format.className(class)
    local _, key = Profiles.create(SavedData.db, Session.char, spec, name, class)
    Session.view(key)
    close()
    UI.openTab("Weights")
end

local function askSpec(class)
    local dialog, choices = UI.prompt, {}
    setStep(dialog, "spec", Format.className(class), "Choose a specialization")
    local ownTree = class == Session.class and Session.talents.trees[Session.talents.active]
    for i, spec in ipairs(NS.specs[class]) do
        choices[i] = {
            label = spec.name,
            color = Theme.classColor(class),
            isChosen = i == ownTree,
            pick = function() createProfile(class, spec) end,
        }
    end
    choices[#choices + 1] = { label = "Empty", isChosen = false, pick = function() createProfile(class) end }
    setChoices(dialog, choices)
end

function ProfileDialog.askClass()
    local dialog, choices = UI.prompt, {}
    setStep(dialog, "class", "New profile", "Choose a class")
    for i, class in ipairs(Classes.order) do
        choices[i] = {
            label = Format.className(class),
            color = Theme.classColor(class),
            isChosen = class == Session.class,
            pick = function() askSpec(class) end,
        }
    end
    setChoices(dialog, choices)
    dialog:Show()
end

-- The profile for the talents -----------------------------------------------------------------------------------------

local function assignProfile(group, key)
    TalentProfiles.assign(SavedData.db, Session.char, Session.class, group, key)
    close()
    local isActive = group == Session.talents.active
    Session.view(not isActive and select(2, Session.activeProfile(group)) or nil)
    UI.setNotice()
    UI.refresh()
end

-- Asks which profile scores the gear with the primary or secondary talents. As an introduction it goes on with the
-- secondary ones.
function ProfileDialog.askTalents(group, isIntroduction)
    local dialog, talents, choices = UI.prompt, Session.talents, {}
    local points = talents.points[group] and "  " .. table.concat(talents.points[group], " / ") or ""
    setStep(
        dialog,
        "talents",
        Format.talentGroup(group) .. " talents" .. points,
        "Which profile scores your gear with these talents?"
    )
    local _, current, isPicked = Session.activeProfile(group)
    local function add(label, color, key)
        choices[#choices + 1] = {
            label = label,
            color = color,
            isChosen = isPicked and key == current or not isPicked and key == nil,
            pick = function()
                assignProfile(group, key)
                if isIntroduction and group == 1 and Talents.hasSecondary(talents) then
                    ProfileDialog.askTalents(2, true)
                end
            end,
        }
    end
    add("By talents", colors.accent)
    for _, key in ipairs(Session.visibleProfiles()) do
        local profile = SavedData.db.profiles[key]
        add(profile.name, Theme.classColor(profile.class), key)
    end
    setChoices(dialog, choices)
    dialog:Show()
end

-- Renaming and deleting -----------------------------------------------------------------------------------------------

function ProfileDialog.edit(key)
    local dialog = UI.prompt
    setStep(dialog, "edit", "Edit profile")
    setChoices(dialog, {})
    dialog:SetHeight(EDIT_HEIGHT)
    dialog.key, dialog.isSure = key, false
    dialog.delete.label:SetText("Delete")
    dialog.delete:SetShown(Profiles.canRemove(SavedData.db, key, Session.class))
    dialog.input:SetText(SavedData.db.profiles[key].name)
    dialog:Show()
    dialog.input:SetFocus()
end
