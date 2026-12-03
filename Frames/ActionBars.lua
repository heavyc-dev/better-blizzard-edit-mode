-------------------------------------------------------------------------------
--  Better Blizzard UI - action bars
--
--  Per bar, from Edit Mode (kept per layout, see EditModePanel.lua):
--    * hide macro names / hide keybind text on its buttons
--    * show the bar only while the mouse is over it
--    * on Action Bar 1: hide the gryphons
--  For every bar (one switch in the options panel):
--    * a button's whole icon turns red when its target is out of range,
--      instead of only the keybind text
--
--  Text and bars are made invisible (alpha), never hidden or moved, so it is
--  all safe in combat and nothing of Blizzard's is disturbed.
-------------------------------------------------------------------------------
local _, ns = ...

-- Edit Mode bar frame -> its buttons' name prefix
local BARS = {
    MainActionBar = "ActionButton", MainMenuBar = "ActionButton",
    MultiBarBottomLeft = "MultiBarBottomLeftButton", MultiBarBottomRight = "MultiBarBottomRightButton",
    MultiBarRight = "MultiBarRightButton", MultiBarLeft = "MultiBarLeftButton",
    MultiBar5 = "MultiBar5Button", MultiBar6 = "MultiBar6Button", MultiBar7 = "MultiBar7Button",
}
ns.actionBars = BARS

local function Buttons(prefix)
    local list = {}
    for i = 1, 12 do list[#list + 1] = _G[prefix .. i] end
    return list
end

-------------------------------------------------------------------------------
--  Fade until mouseover: checked a few times a second, eased in and out
-------------------------------------------------------------------------------
local faded = {} -- bar frame -> true
local fader = CreateFrame("Frame")
fader:Hide()

local function WantShown(bar)
    if bar:IsMouseOver() then return true end
    local emf = EditModeManagerFrame
    if emf and emf.IsEditModeActive and emf:IsEditModeActive() then return true end
    if GetCursorInfo() then return true end -- dragging a spell or item onto it
    local flyout = SpellFlyout
    return (flyout and flyout:IsShown() and flyout:IsMouseOver()) and true or false
end

fader:SetScript("OnUpdate", function(_, elapsed)
    for bar in pairs(faded) do
        local target = WantShown(bar) and 1 or 0
        local alpha = bar:GetAlpha()
        if alpha ~= target then
            local step = elapsed / 0.2 -- 0.2s from one end to the other
            bar:SetAlpha(target > alpha and math.min(1, alpha + step) or math.max(0, alpha - step))
        end
    end
end)

-------------------------------------------------------------------------------
--  Out-of-range: the whole icon turns red. Range answers that are hidden from
--  addons are left to Blizzard.
-------------------------------------------------------------------------------
local isSecret = issecretvalue or function() return false end
local RED = { 0.8, 0.15, 0.15 }

local function RangeTint(btn, checksRange, inRange)
    if not btn or isSecret(checksRange) or isSecret(inRange) then return end
    local icon = btn.icon or btn.Icon
    if not icon then return end
    if ns.db.rangeColor and checksRange and inRange == false then
        btn.__bbuiOutOfRange = true
        icon:SetVertexColor(RED[1], RED[2], RED[3])
    elseif btn.__bbuiOutOfRange then
        btn.__bbuiOutOfRange = nil
        -- back in range: let Blizzard put its own usable / out-of-mana color back
        if btn.UpdateUsable then btn:UpdateUsable() else icon:SetVertexColor(1, 1, 1) end
    end
end

-- Blizzard re-colors the icon for usable / mana changes; keep it red while out of range
local function KeepRed(btn)
    if btn and btn.__bbuiOutOfRange then
        local icon = btn.icon or btn.Icon
        if icon then icon:SetVertexColor(RED[1], RED[2], RED[3]) end
    end
end

-------------------------------------------------------------------------------
function ns.RefreshActionBars()
    local any = false
    for name, prefix in pairs(BARS) do
        local bar = _G[name]
        if bar then
            local hideNames, hideKeys = ns.GetLayoutValue(name, "hideMacroNames"), ns.GetLayoutValue(name, "hideKeybinds")
            for _, b in ipairs(Buttons(prefix)) do
                local text = b.Name or _G[b:GetName() .. "Name"]
                if text then text:SetAlpha(hideNames and 0 or 1) end
                if b.HotKey then b.HotKey:SetAlpha(hideKeys and 0 or 1) end
            end
            local fade = ns.GetLayoutValue(name, "fadeOut") and true or false
            if fade then
                faded[bar], any = true, true
            elseif faded[bar] then
                faded[bar] = nil
                bar:SetAlpha(1)
            end
            local caps = bar.EndCaps
            if caps then
                local alpha = ns.GetLayoutValue(name, "hideGryphons") and 0 or 1
                if caps.LeftEndCap then caps.LeftEndCap:SetAlpha(alpha) end
                if caps.RightEndCap then caps.RightEndCap:SetAlpha(alpha) end
            end
        end
    end
    fader:SetShown(any)
end

-- true when this bar has gryphons to hide
function ns.HasGryphons(name)
    local bar = _G[name]
    return (bar and bar.EndCaps and (bar.EndCaps.LeftEndCap or bar.EndCaps.RightEndCap)) and true or false
end

ns.OnLogin(function()
    for _, prefix in pairs(BARS) do
        for _, b in ipairs(Buttons(prefix)) do
            if not b.__bbuiRange then
                b.__bbuiRange = true
                if type(b.UpdateRangeIndicator) == "function" then hooksecurefunc(b, "UpdateRangeIndicator", RangeTint) end
                if type(b.UpdateUsable) == "function" then hooksecurefunc(b, "UpdateUsable", KeepRed) end
            end
        end
    end
    if ActionButton_UpdateRangeIndicator then hooksecurefunc("ActionButton_UpdateRangeIndicator", RangeTint) end
    if ActionButton_UpdateUsable then hooksecurefunc("ActionButton_UpdateUsable", KeepRed) end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:RegisterEvent("UPDATE_BINDINGS")
    ev:SetScript("OnEvent", function() C_Timer.After(0, ns.RefreshActionBars) end)
    ns.RefreshActionBars()
end)
