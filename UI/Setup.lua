-------------------------------------------------------------------------------
--  Better Blizzard UI - setup window (/bbui setup; shown once at first login)
--
--  A few short steps in one of Blizzard's own window frames: pick a layout
--  from pictures of each, then tick what you want. Every tick takes effect straight away, so you see
--  it behind the window. Nothing here is required: closing it at any point
--  leaves the defaults, and the same switches live in the options panel.
-------------------------------------------------------------------------------
local _, ns = ...

local WIDTH, HEIGHT = 448, 620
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

-- step 1: where things sit. One card per layout with a small picture of the
-- screen; click one to select it.
local CARD_W, CARD_H, PREVIEW_W = 196, 150, 180
local PREVIEW_H = PREVIEW_W * 56 / 100
local KIND_COLOR = {
    bar  = { 0.90, 0.72, 0.25 }, unit = { 0.30, 0.75, 0.30 }, cast = { 0.35, 0.62, 1.00 },
    map  = { 0.55, 0.55, 0.55 }, chat = { 0.40, 0.40, 0.40 }, xp   = { 0.55, 0.30, 0.75 },
}
local BORDER, BORDER_ON = { 0.5, 0.5, 0.5 }, { 1, 0.82, 0 }

local function Card(page, key, name, description, preview)
    local card = CreateFrame("Button", nil, page, "BackdropTemplate")
    card:SetSize(CARD_W, CARD_H)
    card:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    card:SetBackdropColor(0, 0, 0, 0.6)
    local screen = CreateFrame("Frame", nil, card)
    screen:SetSize(PREVIEW_W, PREVIEW_H)
    screen:SetPoint("TOP", 0, -8)
    local bg = screen:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.09, 0.11, 1)
    local unit = PREVIEW_W / 100
    for _, r in ipairs(preview or {}) do
        local t = screen:CreateTexture(nil, "ARTWORK")
        local c = KIND_COLOR[r[1]] or KIND_COLOR.chat
        t:SetColorTexture(c[1], c[2], c[3], 0.9)
        t:SetSize(r[4] * unit, r[5] * unit)
        t:SetPoint("BOTTOMLEFT", r[2] * unit, r[3] * unit)
    end
    if not preview then
        local fs = screen:CreateFontString(nil, "ARTWORK", "GameFontDisable")
        fs:SetPoint("CENTER")
        fs:SetText("As it is now")
    end
    local label = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("BOTTOM", 0, 12)
    label:SetText(name)
    card:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    Tooltip(card, name, description)
    card.key = key
    return card
end

local function LayoutPage()
    local page, y = NewPage("Layout",
        "Pick where your bars and frames sit. You can keep adjusting any of them in Edit Mode afterwards.")
    page.cards = {}
    local function Pick(key)
        chosenLayout = key
        for _, card in ipairs(page.cards) do
            local c = card.key == key and BORDER_ON or BORDER
            card:SetBackdropBorderColor(c[1], c[2], c[3])
        end
        if win.next then win.next:SetText(key and "Apply layout" or NEXT or "Next") end
    end
    local function Add(key, name, description, preview)
        local card = Card(page, key, name, description, preview)
        local i = #page.cards
        card:SetPoint("TOPLEFT", LEFT + (i % 2) * (CARD_W + 8), y - math.floor(i / 2) * (CARD_H + 8))
        card:SetScript("OnClick", function() Pick(key) end)
        page.cards[i + 1] = card
    end
    Add(nil, "Keep my current layout", "Nothing moves.")
    for _, key in ipairs(ns.layoutOrder) do
        local l = ns.layouts[key]
        Add(key, l.name, l.description .. " The interface reloads once to apply it, then setup carries on.",
            l.preview)
    end
    page.Pick = Pick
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
    if n == 1 then pages[1].Pick(nil) end
    win.count:SetFormattedText("Step %d of %d", n, #pages)
end

local function Finish()
    ns.db.setupDone = true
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
        if step == #pages then
            Finish()
        elseif step == 1 and chosenLayout then
            -- applying reloads the interface: carry on at step 2 afterwards.
            -- If it can't run right now the window stays where it is.
            ns.db.setupStep = 2
            if not ns.ApplyLayout(chosenLayout) then ns.db.setupStep = nil end
        else
            ShowStep(step + 1)
        end
    end)
    win.back = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    win.back:SetSize(100, 22)
    win.back:SetPoint("RIGHT", win.next, "LEFT", -6, 0)
    win.back:SetText(BACK or "Back")
    win.back:SetScript("OnClick", function() ShowStep(step - 1) end)
    win.count = win:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    win.count:SetPoint("BOTTOMLEFT", 16, 17)
end

function ns.ShowSetup(atStep)
    if not win then Build() end
    ShowStep(atStep or 1)
    win:Show()
end

-- once, at the first login with the addon; never in combat
ns.OnLogin(function()
    local resume = ns.db.setupStep -- a layout was just applied: carry on
    ns.db.setupStep = nil
    if ns.db.setupDone and not resume then return end
    C_Timer.After(resume and 1 or 3, function()
        if not InCombatLockdown() then ns.ShowSetup(resume) end
    end)
end)
