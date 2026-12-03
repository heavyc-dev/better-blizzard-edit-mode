-------------------------------------------------------------------------------
--  Better Blizzard UI - setup window (/bbui setup; shown once at first login)
--
--  A few short steps in one of Blizzard's own window frames: pick a layout,
--  then tick what you want. Every tick takes effect straight away, so you see
--  it behind the window. Nothing here is required: closing it at any point
--  leaves the defaults, and the same switches live in the options panel.
-------------------------------------------------------------------------------
local _, ns = ...

local WIDTH, HEIGHT = 440, 460
local LEFT, TOP = 24, -64

-- the steps after the layout one: which sections of ns.sections share a page
local PAGES = {
    { title = "Unit frames", intro = "Your own, your target's and your party's frames.",
      sections = { "Unit frames" } },
    { title = "Party and raid", intro = "Icons on your group's frames that you can click to cast.",
      sections = { "Party & raid" } },
    { title = "Cast bar and bags", sections = { "Cast bar", "Bags" } },
    { title = "Nameplates and tooltips", sections = { "Nameplates", "Tooltips" } },
}

local win, step, chosenLayout
local pages = {}

local function Tooltip(owner, title, text)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        GameTooltip:AddLine(text, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", GameTooltip_Hide)
end

local function Label(button, text)
    local fs = button.Text or button.text
    if not fs then
        fs = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("LEFT", button, "RIGHT", 2, 0)
    end
    fs:SetFontObject("GameFontHighlight")
    fs:SetText(text)
    return fs
end

local function Heading(page, text, y, font)
    local fs = page:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    fs:SetPoint("TOPLEFT", LEFT, y)
    fs:SetWidth(WIDTH - LEFT * 2)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function NewPage(title, intro)
    local page = CreateFrame("Frame", nil, win)
    page:SetAllPoints()
    page:Hide()
    Heading(page, title, TOP + 28, "GameFontNormalLarge")
    local y = TOP
    if intro then
        local fs = Heading(page, intro, y, "GameFontHighlight")
        y = y - fs:GetStringHeight() - 12
    end
    return page, y
end

-- step 1: where things sit
local function LayoutPage()
    local page, y = NewPage("Layout",
        "Where your bars and frames sit. A layout is an ordinary Edit Mode layout, so you can keep adjusting it in Edit Mode, and your own layouts stay in Edit Mode's list.")
    local radios = {}
    local function Pick(key)
        chosenLayout = key
        for k, r in pairs(radios) do r:SetChecked(k == (key or "")) end
    end
    local function Radio(key, name, description)
        local r = CreateFrame("CheckButton", nil, page, "UIRadioButtonTemplate")
        r:SetPoint("TOPLEFT", LEFT, y)
        Label(r, name)
        r:SetScript("OnClick", function() Pick(key) end)
        radios[key or ""] = r
        y = y - 22
        local fs = Heading(page, description, y, "GameFontDisableSmall")
        fs:SetPoint("TOPLEFT", LEFT + 22, y)
        fs:SetWidth(WIDTH - LEFT * 2 - 22)
        y = y - fs:GetStringHeight() - 14
    end
    Radio(nil, "Keep my current layout", "Nothing moves.")
    for _, key in ipairs(ns.layoutOrder) do
        local l = ns.layouts[key]
        Radio(key, l.name, l.description .. " Applied when you finish; the interface reloads once.")
    end
    Pick(nil)
    return page
end

-- the other steps: checkboxes for the named sections
local function SettingsPage(def)
    local page, y = NewPage(def.title, def.intro)
    page.boxes = {}
    for _, title in ipairs(def.sections) do
        for _, section in ipairs(ns.sections) do
            if section.title == title then
                if #def.sections > 1 then
                    Heading(page, title, y)
                    y = y - 20
                end
                for _, item in ipairs(section.items) do
                    local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
                    cb:SetSize(26, 26)
                    cb:SetPoint("TOPLEFT", LEFT, y)
                    Label(cb, item[2])
                    Tooltip(cb, item[2], item[3])
                    cb:SetScript("OnClick", function(self)
                        ns.db[item[1]] = self:GetChecked() and true or false
                        ns.RefreshSetting(item)
                    end)
                    page.boxes[item[1]] = cb
                    y = y - 28
                end
                y = y - 10
            end
        end
    end
    return page
end

local function ShowStep(n)
    step = n
    for i, page in ipairs(pages) do page:SetShown(i == n) end
    for key, cb in pairs(pages[n].boxes or {}) do cb:SetChecked(ns.db[key]) end
    win.back:SetEnabled(n > 1)
    win.next:SetText(n == #pages and "Finish" or NEXT or "Next")
    win.count:SetFormattedText("Step %d of %d", n, #pages)
end

local function Finish()
    ns.db.setupDone = true
    -- a layout reloads the interface; if it can't run now the window stays up
    if chosenLayout and not ns.ApplyLayout(chosenLayout) then return end
    win:Hide()
    ns.Print("Set up. Change anything later in Options > AddOns > Better Blizzard UI, or /bbui setup.")
end

local function Build()
    win = CreateFrame("Frame", "BetterBlizzardUISetup", UIParent, "BasicFrameTemplateWithInset")
    win:SetSize(WIDTH, HEIGHT)
    win:SetPoint("CENTER", 0, 40)
    win:SetFrameStrata("DIALOG")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetClampedToScreen(true)
    win:SetScript("OnHide", function() ns.db.setupDone = true end) -- closing counts: never ask twice
    tinsert(UISpecialFrames, "BetterBlizzardUISetup") -- Esc closes it
    local title = win.TitleText or win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if not win.TitleText then title:SetPoint("TOP", 0, -6) end
    title:SetText("Better Blizzard UI")

    pages[1] = LayoutPage()
    for _, def in ipairs(PAGES) do pages[#pages + 1] = SettingsPage(def) end

    win.next = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    win.next:SetSize(100, 22)
    win.next:SetPoint("BOTTOMRIGHT", -12, 12)
    win.next:SetScript("OnClick", function()
        if step == #pages then Finish() else ShowStep(step + 1) end
    end)
    win.back = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    win.back:SetSize(100, 22)
    win.back:SetPoint("RIGHT", win.next, "LEFT", -6, 0)
    win.back:SetText(BACK or "Back")
    win.back:SetScript("OnClick", function() ShowStep(step - 1) end)
    win.count = win:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    win.count:SetPoint("BOTTOMLEFT", 16, 17)
end

function ns.ShowSetup()
    if not win then Build() end
    ShowStep(1)
    win:Show()
end

-- once, at the first login with the addon; never in combat
ns.OnLogin(function()
    if ns.db.setupDone then return end
    C_Timer.After(3, function()
        if not ns.db.setupDone and not InCombatLockdown() then ns.ShowSetup() end
    end)
end)
