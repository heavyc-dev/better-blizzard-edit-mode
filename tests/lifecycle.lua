-------------------------------------------------------------------------------
--  Edit Mode, pretended: enough of the game for Core/Init.lua and
--  UI/EditModePanel.lua to load and run unchanged, and to be driven through
--  what a player does in Edit Mode.
--
--  The manager below follows Blizzard's own (Blizzard_EditMode/Shared/
--  EditModeManager.lua and EditModeDialogs.lua, Forever client 1.60.1): the
--  same steps in the same order, with only the parts that draw left out. The
--  order is the point - it is what the addon's hooks depend on. When Blizzard
--  changes one of these functions, change it here first and see what breaks.
--
--  Two things the source does not settle are run both ways (see run.py):
--    reverse      the order "EditMode.SavedLayouts" listeners are told in
--    eventOnSave  whether saving sends EDIT_MODE_LAYOUTS_UPDATED at once
--
--  Run by tests/run.py, which sets INIT_SRC, PANEL_SRC and the frame lists.
-------------------------------------------------------------------------------
local unpack = unpack or table.unpack
local load_ = loadstring or load

local PRESET, ACCOUNT, CHARACTER = 0, 1, 2
local PRESETS = 2 -- Blizzard's own layouts come first in the manager's list

local function CopyTable(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = CopyTable(v) end
    return c
end

-- a button as Blizzard wires its own: the handler is fixed when the window
-- loads (GenerateClosure(self.Method, self)), so a later hooksecurefunc on that
-- method is NOT run by a click; scripts hooked on the button are
local function Button()
    local b = { on = false, hooks = {} }
    function b:SetEnabled(on) self.on = on and true or false end
    function b:SetOnClickHandler(fn) self.handler = fn end
    function b:HookScript(_, fn) table.insert(self.hooks, fn) end
    function b:Click()
        if self.handler then self.handler() end
        for _, fn in ipairs(self.hooks) do fn(self) end
    end
    return b
end

-- opts: reverse, eventOnSave, layouts ({ {name, type} }), active (name), db, cdb
function World(opts)
    opts = opts or {}
    local W = { printed = {}, popups = {}, applied = 0, time = 100 }
    local frames, callbacks = {}, {}

    ---------------------------------------------------------------- the game
    local saved, active = {}, 1
    for i, l in ipairs(opts.layouts or { { "Mine", ACCOUNT } }) do
        saved[i] = { layoutName = l[1], layoutType = l[2], systems = {} }
        if l[1] == opts.active then active = PRESETS + i end
    end
    if not opts.active then active = PRESETS + 1 end
    if opts.active == "Classic" then active = 2 elseif opts.active == "Modern" then active = 1 end

    local M -- the manager
    local function Fire(event, ...)
        if event == "EDIT_MODE_LAYOUTS_UPDATED" then M:OnEvent(event, ...) end -- registered long before any addon
        for _, f in ipairs(frames) do
            if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
        end
    end
    W.Fire = Fire

    _G.Enum = { EditModeLayoutType = { Preset = PRESET, Account = ACCOUNT, Character = CHARACTER } }
    _G.C_EditMode = {
        GetLayouts = function() return { layouts = CopyTable(saved), activeLayout = active } end,
        SaveLayouts = function(info)
            saved = {}
            for i = PRESETS + 1, #info.layouts do saved[#saved + 1] = CopyTable(info.layouts[i]) end
            if opts.eventOnSave then Fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false) end
        end,
        SetActiveLayout = function(index)
            active = index
            Fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
        end,
        OnLayoutAdded = function(index, activate)
            if activate then active = index end
            Fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
        end,
        OnLayoutDeleted = function(index)
            if active == index then active = 1 elseif active > index then active = active - 1 end
            Fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), false)
        end,
        OnEditModeExit = function() end,
        IsValidLayoutName = function() return true end,
    }

    ------------------------------------------------------- the frame library
    function _G.GetTime() return W.time end
    function _G.wipe(t) for k in pairs(t) do t[k] = nil end return t end
    function _G.hooksecurefunc(t, name, fn)
        local original = t[name]
        t[name] = function(...)
            local r = { original(...) }
            fn(...)
            return unpack(r)
        end
    end
    function _G.InCombatLockdown() return false end
    function _G.SetCVar() end
    function _G.geterrorhandler() return function(err) error(err, 0) end end
    function _G.print(...) W.printed[#W.printed + 1] = table.concat({ ... }, " ") end
    _G.SlashCmdList = {}
    local nothing = function() end
    function _G.CreateFrame()
        local f = { events = {}, scripts = {}, shown = true }
        function f:RegisterEvent(e) self.events[e] = true end
        function f:SetScript(n, fn) self.scripts[n] = fn end
        function f:HookScript() end
        function f:Hide() self.shown = false end
        function f:Show() self.shown = true end
        function f:IsShown() return self.shown end
        frames[#frames + 1] = f
        return setmetatable(f, { __index = function() return nothing end })
    end
    _G.UIParent = CreateFrame()

    _G.EventRegistry = {
        RegisterCallback = function(_, event, fn, owner)
            callbacks[event] = callbacks[event] or {}
            table.insert(callbacks[event], { fn = fn, owner = owner })
        end,
        UnregisterCallback = function(_, event, owner)
            local list = callbacks[event] or {}
            for i = #list, 1, -1 do
                if list[i].owner == owner then table.remove(list, i) end
            end
        end,
        TriggerEvent = function(_, event, ...)
            local list = {}
            for i, c in ipairs(callbacks[event] or {}) do list[i] = c end
            local from, to, step = 1, #list, 1
            if opts.reverse then from, to, step = #list, 1, -1 end
            for i = from, to, step do list[i].fn(list[i].owner, ...) end
        end,
    }

    _G.StaticPopupDialogs = {}
    function _G.StaticPopup_Show(which) W.popups[which] = true end
    function _G.StaticPopup_Hide(which)
        if not W.popups[which] then return end
        W.popups[which] = nil
        local def = StaticPopupDialogs[which]
        if def.OnHide then def.OnHide() end
    end
    -- press a popup's button: "OnAccept" (first), "OnCancel" (second), nil (third, or Escape)
    function W.Answer(which, button)
        assert(W.popups[which], "popup is not up: " .. which)
        local def = StaticPopupDialogs[which]
        if button and def[button] then def[button]() end
        StaticPopup_Hide(which)
    end

    ----------------------------------------- Blizzard's manager, step by step
    M = { hooks = { OnShow = {}, OnHide = {} }, registeredSystemFrames = {}, shown = false,
          SaveChangesButton = Button(), RevertAllChangesButton = Button() }
    _G.EditModeManagerFrame = M
    function M:IsShown() return self.shown end
    function M:HookScript(name, fn) table.insert(self.hooks[name], fn) end
    function M:GetFrameStrata() return "DIALOG" end
    function M:GetFrameLevel() return 1 end
    function M:Show()
        if self.shown then return end
        self.shown = true
        self:OnShow()
        for _, fn in ipairs(self.hooks.OnShow) do fn(self) end
    end
    function M:Hide()
        if not self.shown then return end
        self.shown = false
        self:OnHide()
        for _, fn in ipairs(self.hooks.OnHide) do fn(self) end
    end
    function M:IsEditModeLocked() return self.editModeLockState ~= nil end
    function M:IsEditModeActive() return self.editModeActive end
    function M:EnterEditMode()
        self.editModeActive = true
        self:ClearActiveChangesFlags()
        EventRegistry:TriggerEvent("EditMode.Enter")
    end
    function M:ExitEditMode()
        self.editModeActive = false
        self:RevertAllChanges()
        C_EditMode.OnEditModeExit()
        EventRegistry:TriggerEvent("EditMode.Exit")
    end
    function M:OnShow()
        if not self:IsEditModeLocked() then self:EnterEditMode() end
        self.editModeLockState = nil
    end
    function M:OnHide()
        if not self:IsEditModeLocked() then self:ExitEditMode() end
    end
    function M:OnEvent(_, layoutInfo, reconcile) self:UpdateLayoutInfo(layoutInfo, reconcile) end
    function M:SetHasActiveChanges(has)
        self.hasActiveChanges = has and true or false
        self.SaveChangesButton:SetEnabled(has)
        self.RevertAllChangesButton:SetEnabled(has)
    end
    function M:HasActiveChanges() return self.hasActiveChanges end
    function M:UpdateLayoutInfo(layoutInfo)
        self.layoutInfo = layoutInfo
        local savedLayouts = self.layoutInfo.layouts
        self.layoutInfo.layouts = {
            { layoutName = "Modern", layoutType = PRESET, systems = {} },
            { layoutName = "Classic", layoutType = PRESET, systems = {} },
        }
        for _, l in ipairs(savedLayouts) do table.insert(self.layoutInfo.layouts, l) end
        self:ClearActiveChangesFlags()
    end
    function M:GetActiveLayoutInfo()
        return self.layoutInfo and self.layoutInfo.layouts[self.layoutInfo.activeLayout]
    end
    function M:IsActiveLayoutPreset()
        local info = self:GetActiveLayoutInfo()
        return info and info.layoutType == PRESET
    end
    function M:SelectLayout(index)
        if index ~= self.layoutInfo.activeLayout then C_EditMode.SetActiveLayout(index) end
    end
    function M:MakeNewLayout(newLayoutInfo, layoutType, layoutName, isLayoutImported)
        self:RevertAllChanges()
        newLayoutInfo.layoutType = layoutType
        newLayoutInfo.layoutName = layoutName
        -- account layouts sit before character layouts
        local index = #self.layoutInfo.layouts + 1
        if layoutType == ACCOUNT then
            for i = PRESETS + 1, #self.layoutInfo.layouts do
                if self.layoutInfo.layouts[i].layoutType == CHARACTER then
                    index = i
                    break
                end
            end
        end
        local activateNewLayout = not EditModeUnsavedChangesDialog:HasPendingSelectedLayout()
        table.insert(self.layoutInfo.layouts, index, newLayoutInfo)
        self:SaveLayouts()
        C_EditMode.OnLayoutAdded(index, activateNewLayout, isLayoutImported)
    end
    function M:DeleteLayout(index)
        table.remove(self.layoutInfo.layouts, index)
        self:SaveLayouts()
        C_EditMode.OnLayoutDeleted(index)
    end
    function M:RenameLayout(index, layoutName)
        self.layoutInfo.layouts[index].layoutName = layoutName
        self:SaveLayouts()
    end
    function M:ClearActiveChangesFlags() self:SetHasActiveChanges(false) end
    function M:ImportLayout(newLayoutInfo, layoutType, layoutName)
        self:MakeNewLayout(newLayoutInfo, layoutType, layoutName, true)
    end
    function M:PrepareSystemsForSave() end
    function M:SaveLayouts()
        self:PrepareSystemsForSave()
        C_EditMode.SaveLayouts(self.layoutInfo)
        self:ClearActiveChangesFlags()
        EventRegistry:TriggerEvent("EditMode.SavedLayouts")
    end
    function M:SaveLayoutChanges()
        if self:IsActiveLayoutPreset() then self:ShowNewLayoutDialog() else self:SaveLayouts() end
    end
    function M:RevertAllChanges() self:UpdateLayoutInfo(C_EditMode.GetLayouts()) end
    function M:RevertSystemChanges() end
    function M:ShowNewLayoutDialog(layoutInfo)
        EditModeLayoutDialog:ShowNewLayoutDialog(layoutInfo or self:GetActiveLayoutInfo())
    end
    function M:ShowImportLayoutDialog() end
    function M:ShowRevertWarningDialog(index) EditModeUnsavedChangesDialog:ShowDialog(index) end
    do -- OnLoad: the handlers are taken now, before any addon has hooked anything
        local save, revert = M.SaveLayoutChanges, M.RevertAllChanges
        M.SaveChangesButton:SetOnClickHandler(function() save(M) end)
        M.RevertAllChangesButton:SetOnClickHandler(function() revert(M) end)
    end

    -- the box that names a new layout
    _G.EditModeLayoutDialog = { ShowNewLayoutDialog = function(self, info) self.info = info end }
    -- "You have unsaved changes": Save and Switch / Switch, or Save and Exit / Exit
    local U = {}
    _G.EditModeUnsavedChangesDialog = U
    function U:ShowDialog(index)
        self.selectedLayoutIndex = index
        self.shown = true
        EventRegistry:RegisterCallback("EditMode.SavedLayouts", self.OnProceed, self)
    end
    function U:HasPendingSelectedLayout() return self.selectedLayoutIndex ~= nil end
    function U:OnSaveAndProceed() M:SaveLayoutChanges() end
    function U:OnProceed()
        if self.selectedLayoutIndex then
            M:SelectLayout(self.selectedLayoutIndex)
            self:OnCancel()
        else
            M:Hide()
        end
    end
    function U:OnCancel()
        self.selectedLayoutIndex = nil
        EventRegistry:UnregisterCallback("EditMode.SavedLayouts", self)
        self.shown = false
    end
    callbacks["EditMode.Exit"] = { { owner = U, fn = function(self)
        if self.shown then self:OnCancel() else self.selectedLayoutIndex = nil end
    end } }

    -- the small box of the frame you clicked
    _G.EditModeSystemSettingsDialog = {
        Settings = {}, Title = {}, Buttons = { RevertChangesButton = Button() },
        UpdateDialog = nothing, UpdateButtons = nothing, HookScript = nothing,
        IsShown = function() return false end,
        GetFrameStrata = function() return "DIALOG" end, GetFrameLevel = function() return 1 end,
    }

    ---------------------------------------------- what a player does in it
    function W.Index(name)
        for i, l in ipairs(M.layoutInfo.layouts) do
            if l.layoutName == name then return i end
        end
        error("no such layout: " .. name)
    end
    function W.ActiveName() return M:GetActiveLayoutInfo().layoutName end
    function W.Open() M:Show() end
    function W.Save() M.SaveChangesButton:Click() end
    function W.RevertAll() M.RevertAllChangesButton:Click() end
    function W.MoveABlizzardFrame() M:SetHasActiveChanges(true) end
    -- the X on Edit Mode's window
    function W.Close()
        if M:HasActiveChanges() then M:ShowRevertWarningDialog() else M:Hide() end
    end
    -- a layout picked from the list
    function W.Pick(name)
        local index = W.Index(name)
        if M:HasActiveChanges() then M:ShowRevertWarningDialog(index) else M:SelectLayout(index) end
    end
    -- the naming box, filled in and accepted
    function W.Name(name, layoutType)
        M:MakeNewLayout(CopyTable(EditModeLayoutDialog.info), layoutType or ACCOUNT, name, false)
    end
    function W.CopyLayout(name) M:ShowNewLayoutDialog(M.layoutInfo.layouts[W.Index(name)]) end
    function W.Import(name)
        M:ShowImportLayoutDialog()
        M:ImportLayout({ systems = {} }, ACCOUNT, name)
    end
    function W.Rename(from, to) M:RenameLayout(W.Index(from), to) end
    function W.Delete(name) M:DeleteLayout(W.Index(name)) end
    function W.Printed(part)
        for _, line in ipairs(W.printed) do
            if line:find(part, 1, true) then return true end
        end
        return false
    end

    ------------------------------------------------------------- the addon
    local ns = CopyTable(LISTS)
    ns.moverFrames = { "UIErrorsFrame" }
    ns.RefreshFrames = function() W.applied = W.applied + 1 end
    W.ns = ns
    _G.BetterBlizzardEditModeDB, _G.BetterBlizzardEditModeCharDB = CopyTable(opts.db), CopyTable(opts.cdb)
    assert(load_(INIT_SRC, "Core/Init.lua"))("BetterBlizzardEditMode", ns)
    assert(load_(PANEL_SRC, "UI/EditModePanel.lua"))("BetterBlizzardEditMode", ns)
    Fire("ADDON_LOADED", "BetterBlizzardEditMode")
    Fire("PLAYER_LOGIN")
    if not opts.quietLogin then Fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), true) end
    W.M, W.U, W.db, W.cdb = M, U, ns.db, ns.cdb
    return W
end

local function eq(got, want, what)
    if got ~= want then error(("%s: expected %s, got %s"):format(what, tostring(want), tostring(got)), 2) end
end

local function At(t, ...)
    for _, k in ipairs({ ... }) do
        if type(t) ~= "table" then return nil end
        t = t[k]
    end
    return t
end

local UNSAVED = "BETTERBLIZZARDEDITMODE_UNSAVED"

-- every scenario; `mode` is { reverse, eventOnSave }
function RunScenarios(mode)
    local function New(opts)
        opts = opts or {}
        opts.reverse, opts.eventOnSave = mode.reverse, mode.eventOnSave
        return World(opts)
    end
    local W, ns

    -- outside Edit Mode a change is kept at once; inside, it is seen but only held
    W = New() ns = W.ns
    eq(ns.GetOption("PlayerFrame", "classColor"), true, "default")
    ns.SetLayoutValue("PlayerFrame", "barLength", 120)
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), 120, "kept at once outside Edit Mode")
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    eq(ns.GetOption("PlayerFrame", "barLength"), 150, "held value is what is seen")
    eq(W.db.layoutValues.Mine.PlayerFrame.barLength, 120, "held value is not kept yet")
    eq(W.M.SaveChangesButton.on, true, "Save lit for a change of ours")
    eq(W.M.RevertAllChangesButton.on, true, "Revert All lit for a change of ours")

    -- one press of Save keeps it and puts the buttons out
    W.Save()
    eq(W.db.layoutValues.Mine.PlayerFrame.barLength, 150, "saved")
    eq(ns.HasPendingChanges(), false, "nothing held after a save")
    eq(W.M.SaveChangesButton.on, false, "Save goes out after one save")
    eq(W.M.RevertAllChangesButton.on, false, "Revert All goes out after one save")

    -- Revert All puts it back and puts the buttons out; a value cleared goes to the default
    ns.SetLayoutValue("PlayerFrame", "barLength", 110)
    ns.SetLayoutValue("PlayerFrame", "classColor", false)
    W.RevertAll()
    eq(ns.GetOption("PlayerFrame", "barLength"), 150, "reverted")
    eq(ns.GetOption("PlayerFrame", "classColor"), true, "reverted to the default")
    eq(W.M.SaveChangesButton.on, false, "Save goes out after Revert All")
    eq(W.applied > 0, true, "a revert draws the frames again")
    ns.SetLayoutValue("PlayerFrame", "barLength", nil)
    eq(ns.GetOption("PlayerFrame", "barLength"), 100, "cleared: the default shows while held")
    W.Save()
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), nil, "cleared: nothing kept")

    -- Blizzard's own changes keep the buttons lit when ours are reverted for one frame
    W = New() ns = W.ns
    W.Open()
    W.MoveABlizzardFrame()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.M:RevertSystemChanges({ GetName = function() return "PlayerFrame" end })
    eq(ns.HasPendingChanges(), false, "a frame's Revert Changes drops that frame's")
    eq(W.M.SaveChangesButton.on, true, "Save stays lit for Blizzard's own changes")

    -- saving from one of Blizzard's layouts makes a new layout: the changes go into it
    W = New({ active = "Modern", db = { layoutValues = { Modern = { PlayerFrame = { classColor = false } } } } })
    ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    ns.SetLayoutValue("TargetFrame", "classColor", false)
    W.Save()
    eq(ns.HasPendingChanges(), true, "still held while the new layout is being named")
    W.Name("Fresh")
    eq(W.ActiveName(), "Fresh", "the new layout is the one you are on")
    eq(At(W.db, "layoutValues", "Fresh", "PlayerFrame", "barLength"), 150, "save from a preset: the change is in the new layout")
    eq(At(W.db, "layoutValues", "Fresh", "TargetFrame", "classColor"), false, "save from a preset: a switched-off option too")
    eq(At(W.db, "layoutValues", "Fresh", "PlayerFrame", "classColor"), false, "save from a preset: with what the preset had")
    eq(At(W.db, "layoutValues", "Modern", "PlayerFrame", "barLength"), nil, "save from a preset: the preset keeps its own")
    eq(ns.GetOption("PlayerFrame", "barLength"), 150, "save from a preset: and it is what you see")
    eq(ns.HasPendingChanges(), false, "save from a preset: nothing held after")
    eq(W.M.SaveChangesButton.on, false, "save from a preset: Save is out")

    -- what Revert All threw away does not turn up in a layout made later
    W = New() ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.RevertAll()
    W.time = W.time + 60
    W.CopyLayout("Mine")
    W.Name("Later")
    eq(At(W.db, "layoutValues", "Later", "PlayerFrame", "barLength"), nil, "reverted changes stay reverted")
    -- ...nor after a new change has been made
    W = New() ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.RevertAll()
    ns.SetLayoutValue("TargetFrame", "barLength", 130)
    W.Save()
    W.CopyLayout("Mine")
    W.Name("Soon")
    eq(At(W.db, "layoutValues", "Soon", "PlayerFrame", "barLength"), nil, "reverted changes are forgotten at the next change")
    eq(At(W.db, "layoutValues", "Soon", "TargetFrame", "barLength"), 130, "the copy has what was saved")

    -- switching layouts with only our changes held: they are dropped, and we say so
    W = New({ layouts = { { "Mine", ACCOUNT }, { "Other", ACCOUNT } } }) ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Pick("Other")
    eq(W.ActiveName(), "Other", "switched")
    eq(ns.HasPendingChanges(), false, "switch: nothing held on the new layout")
    eq(ns.GetOption("PlayerFrame", "barLength"), 100, "switch: the other layout shows its own")
    eq(W.M.SaveChangesButton.on, false, "switch: Save is out")
    eq(W.Printed("switched layouts"), true, "switch: said so")
    W.Save()
    eq(At(W.db, "layoutValues", "Other", "PlayerFrame", "barLength"), nil, "switch: nothing lands on the other layout")
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), nil, "switch: nor on the one left")

    -- Blizzard's and ours held, "Save and Switch": saved on the layout they were made on
    W = New({ layouts = { { "Mine", ACCOUNT }, { "Other", ACCOUNT } } }) ns = W.ns
    W.Open()
    W.MoveABlizzardFrame()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Pick("Other")
    eq(W.U.shown, true, "Blizzard asks before switching")
    W.U:OnSaveAndProceed()
    eq(W.ActiveName(), "Other", "save and switch: switched")
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), 150, "save and switch: saved where it was made")
    eq(At(W.db, "layoutValues", "Other", "PlayerFrame", "barLength"), nil, "save and switch: not on the layout switched to")
    eq(ns.HasPendingChanges(), false, "save and switch: nothing held")
    -- ..."Switch": dropped
    W = New({ layouts = { { "Mine", ACCOUNT }, { "Other", ACCOUNT } } }) ns = W.ns
    W.Open()
    W.MoveABlizzardFrame()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Pick("Other")
    W.U:OnProceed()
    eq(ns.HasPendingChanges(), false, "switch without saving: nothing held")
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), nil, "switch without saving: nothing kept")

    -- leaving with only ours held: we ask, with Blizzard's three answers
    W = New() ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Close()
    eq(W.popups[UNSAVED], true, "exit: asked")
    W.Answer(UNSAVED, "OnAccept")
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), 150, "exit, Save and Exit: saved")
    W = New() ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Close()
    W.Answer(UNSAVED, "OnCancel")
    eq(ns.HasPendingChanges(), false, "exit, Exit: dropped")
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), nil, "exit, Exit: nothing kept")
    W = New() ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Close()
    W.Answer(UNSAVED, nil)
    eq(ns.HasPendingChanges(), true, "exit, Cancel: still held")
    eq(W.Printed("still unsaved"), true, "exit, Cancel: said where they stand")
    W.Open()
    eq(W.M.SaveChangesButton.on, true, "exit, Cancel: Save is lit when Edit Mode is back")
    W.Save()
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), 150, "exit, Cancel: saved the next time")

    -- leaving with Blizzard's held too: Blizzard asks, once, for both
    W = New() ns = W.ns
    W.Open()
    W.MoveABlizzardFrame()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Close()
    eq(W.U.shown, true, "exit with Blizzard's changes: Blizzard asks")
    W.U:OnSaveAndProceed()
    eq(W.M:IsShown(), false, "Save and Exit: Edit Mode closed")
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), 150, "Save and Exit: ours saved too")
    eq(W.popups[UNSAVED], nil, "Save and Exit: not asked a second time")
    W = New() ns = W.ns
    W.Open()
    W.MoveABlizzardFrame()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Close()
    W.U:OnProceed()
    eq(ns.HasPendingChanges(), false, "Exit: ours dropped with Blizzard's")
    eq(W.popups[UNSAVED], nil, "Exit: not asked a second time")
    eq(At(W.db, "layoutValues", "Mine", "PlayerFrame", "barLength"), nil, "Exit: nothing kept")
    -- ...and from one of Blizzard's layouts, where saving means naming a new one
    W = New({ active = "Modern" }) ns = W.ns
    W.Open()
    W.MoveABlizzardFrame()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Close()
    W.U:OnSaveAndProceed()
    W.Name("Fresh")
    eq(W.M:IsShown(), false, "Save and Exit from a preset: Edit Mode closed")
    eq(At(W.db, "layoutValues", "Fresh", "PlayerFrame", "barLength"), 150, "Save and Exit from a preset: in the new layout")
    eq(W.popups[UNSAVED], nil, "Save and Exit from a preset: not asked a second time")

    -- hidden for a moment with Edit Mode still on: nothing has ended
    W = New() ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.M.editModeLockState = "hideSelections"
    W.M:Hide()
    eq(W.popups[UNSAVED], nil, "locked hide: no question")
    eq(ns.HasPendingChanges(), true, "locked hide: still held")
    ns.SetLayoutValue("TargetFrame", "barLength", 130)
    eq(At(W.db, "layoutValues", W.ActiveName(), "TargetFrame", "barLength"), nil, "locked hide: a change is held, not saved")

    -- layouts renamed, copied, imported, deleted
    W = New({ layouts = { { "Mine", ACCOUNT }, { "Other", ACCOUNT } },
              db = { layoutValues = { Mine = { PlayerFrame = { barLength = 140 } },
                                      Other = { PlayerFrame = { barLength = 120 } } } } })
    ns = W.ns
    W.Open()
    ns.SetLayoutValue("TargetFrame", "barLength", 130)
    W.Rename("Mine", "Renamed")
    eq(W.db.layoutValues.Mine, nil, "rename: old name gone")
    eq(At(W.db, "layoutValues", "Renamed", "PlayerFrame", "barLength"), 140, "rename: values follow")
    eq(At(W.db, "layoutValues", "Renamed", "TargetFrame", "barLength"), 130, "rename: a held change is saved with it")
    W.CopyLayout("Other") -- not the layout you are on
    W.Name("Copy")
    eq(At(W.db, "layoutValues", "Copy", "PlayerFrame", "barLength"), 120, "copy: the values of the layout copied")
    W.db.layoutValues.Copy.PlayerFrame.barLength = 110
    eq(W.db.layoutValues.Other.PlayerFrame.barLength, 120, "copy: its own table")
    W.Import("Imported")
    eq(W.db.layoutValues.Imported, nil, "import: starts with no options of ours")
    W.Delete("Other")
    eq(W.db.layoutValues.Other, nil, "delete: values go")
    eq(At(W.db, "layoutValues", "Renamed", "PlayerFrame", "barLength"), 140, "delete: the others stay")

    -- a character's own layout keeps its values with the character
    W = New({ layouts = { { "Mine", ACCOUNT }, { "Solo", CHARACTER } }, active = "Solo" }) ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.Save()
    eq(At(W.cdb, "layoutValues", "Solo", "PlayerFrame", "barLength"), 150, "character layout: kept with the character")
    eq(At(W.db, "layoutValues", "Solo"), nil, "character layout: not with the account")
    W.CopyLayout("Solo")
    W.Name("Shared", ACCOUNT)
    eq(At(W.db, "layoutValues", "Shared", "PlayerFrame", "barLength"), 150, "character layout copied as an account layout")
    W.Delete("Solo")
    eq(At(W.cdb, "layoutValues", "Solo"), nil, "character layout deleted: values go")
    -- one from before they were kept apart is taken over, even before the game has listed the layouts
    W = New({ layouts = { { "Solo", CHARACTER } }, active = "Solo", quietLogin = true,
              db = { schema = 1, layoutValues = { Solo = { PlayerFrame = { barLength = 130 } } } } })
    ns = W.ns
    W.M:UpdateLayoutInfo(C_EditMode.GetLayouts())
    eq(ns.GetOption("PlayerFrame", "barLength"), 130, "older character layout: its values are still there")
    eq(At(W.cdb, "layoutValues", "Solo", "PlayerFrame", "barLength"), 130, "older character layout: taken over")
    W.Fire("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts(), true)
    eq(W.cdb.schema, 1, "character settings marked as current")

    -- saved settings: format number, and features from before 0.9 undone once
    W = New({ db = { cvars = { foo = "1" }, bagView = true, layoutValues = {} } })
    eq(W.db.schema, 1, "account settings marked as current")
    eq(W.db.cvars, nil, "old settings cleared")
    eq(W.db.bagView, nil, "old settings cleared (2)")
    W = New({ db = { schema = 99, layoutValues = { Mine = { PlayerFrame = { barLength = 140 } } } } })
    eq(W.db.schema, 99, "settings from a newer version are left alone")
    eq(W.Printed("newer version"), true, "and we say so")
    eq(W.ns.GetOption("PlayerFrame", "barLength"), 140, "and still read")

    -- options as text
    W = New() ns = W.ns
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 120)
    ns.SetLayoutValue("PlayerFrame", "classColor", false)
    ns.SetLayoutValue("PlayerFrame", "barText", "percent")
    ns.SetLayoutValue("PlayerFrame", "nameSize", 100) -- the default: not written
    ns.SetLayoutValue("UIErrorsFrame", "pos", { x = 0, y = -140.5 })
    local text = ns.ExportExtras()
    eq(text, "!BBEM1!PlayerFrame:barLength=120,barText=percent,classColor=0;UIErrorsFrame:pos=0.0/-140.5", "options as text")
    local other = New({ db = { layoutValues = { Mine = { TargetFrame = { barLength = 150 } } } } })
    other.Open()
    local changed, left = other.ns.ImportExtras("  " .. text .. ";PlayerFrame:barLength=999,nope=1;Nobody:x=1\n")
    eq(changed, 5, "pasted: four set, one put back to its default")
    eq(left, 3, "pasted: out of range and unknown entries left out")
    eq(other.ns.GetOption("PlayerFrame", "barLength"), 120, "pasted: slider")
    eq(other.ns.GetOption("PlayerFrame", "classColor"), false, "pasted: switch")
    eq(other.ns.GetOption("PlayerFrame", "barText"), "percent", "pasted: choice")
    eq(other.ns.GetLayoutValue("UIErrorsFrame", "pos").y, -140.5, "pasted: a moved frame")
    eq(other.ns.GetOption("TargetFrame", "barLength"), 100, "pasted: what the text leaves out goes to its default")
    eq(other.ns.HasPendingChanges(), true, "pasted: held until Save")
    eq(other.db.layoutValues.Mine.TargetFrame.barLength, 150, "pasted: not kept yet")
    eq(other.ns.ExportExtras(), text, "pasted: reads back the same")
    eq(other.ns.ImportExtras(text), 0, "pasted twice: nothing to change")
    other.Save()
    eq(At(other.db, "layoutValues", "Mine", "TargetFrame", "barLength"), nil, "pasted and saved")
    eq(other.ns.ImportExtras("0 35 0 0 1 7 7 UIParent"), nil, "a layout string is not ours")
    eq(other.ns.ImportExtras(nil), nil, "nothing is not ours")
    eq(other.ns.ImportExtras("!BBEM1!"), 4, "an empty text puts everything back to its default")

    -- one refresh failing does not stop the others, and is kept to be shown
    W = New() ns = W.ns
    ns.RefreshParts = function() error("boom") end
    W.Open()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    local before = W.applied
    W.RevertAll()
    eq(W.applied > before, true, "the other refreshes still ran")
    eq(#ns.errorOrder, 1, "the error is kept")
    eq(ns.errorOrder[1]:find("RefreshParts", 1, true) ~= nil, true, "under the name of what failed")
    W.RevertAll()
    ns.SetLayoutValue("PlayerFrame", "barLength", 150)
    W.RevertAll()
    eq(#ns.errorOrder, 1, "the same error is listed once")
    eq(ns.errors[ns.errorOrder[1]] >= 2, true, "with a count")
    SlashCmdList.BETTERBLIZZARDEDITMODE("debug")
    eq(W.db.debug, true, "/bbem debug switches it on")
    eq(W.Printed("boom"), true, "and lists what was caught")
    SlashCmdList.BETTERBLIZZARDEDITMODE("debug")
    eq(W.db.debug, nil, "/bbem debug again switches it off")
end
