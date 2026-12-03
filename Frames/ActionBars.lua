-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - action bar buttons
--
--  Per bar, from Edit Mode (kept per layout, see EditModePanel.lua):
--    * hide macro names / hide keybind text on its buttons, keybind text size
--    * a button's whole icon turns red when its target is out of range,
--      instead of only the keybind text
--    * on Action Bar 1: hide the gryphons
--  (Fading a bar until mouseover is in Fade.lua.)
--
--  Text and art are made invisible (alpha), never hidden or moved, so it is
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
--  Out-of-range: the whole icon turns red. Range answers that are hidden from
--  addons are left to Blizzard.
-------------------------------------------------------------------------------
local isSecret = issecretvalue or function() return false end
local RED = { 0.8, 0.15, 0.15 }

local function RangeTint(btn, checksRange, inRange)
    if not btn or isSecret(checksRange) or isSecret(inRange) then return end
    local icon = btn.icon or btn.Icon
    if not icon then return end
    local on = btn.__bbemBar and ns.GetOption(btn.__bbemBar, "rangeColor")
    if on and checksRange and inRange == false then
        btn.__bbemOutOfRange = true
        icon:SetVertexColor(RED[1], RED[2], RED[3])
    elseif btn.__bbemOutOfRange then
        btn.__bbemOutOfRange = nil
        -- back in range: let Blizzard put its own usable / out-of-mana color back
        if btn.UpdateUsable then btn:UpdateUsable() else icon:SetVertexColor(1, 1, 1) end
    end
end

-- Blizzard re-colors the icon for usable / mana changes; keep it red while out of range
local function KeepRed(btn)
    if btn and btn.__bbemOutOfRange then
        local icon = btn.icon or btn.Icon
        if icon then icon:SetVertexColor(RED[1], RED[2], RED[3]) end
    end
end

-------------------------------------------------------------------------------
function ns.RefreshActionBars()
    for name, prefix in pairs(BARS) do
        local bar = _G[name]
        if bar then
            local hideNames, hideKeys = ns.GetOption(name, "hideMacroNames"), ns.GetOption(name, "hideKeybinds")
            local keySize = (ns.GetOption(name, "keybindSize") or 100) / 100
            for _, b in ipairs(Buttons(prefix)) do
                local text = b.Name or _G[b:GetName() .. "Name"]
                if text then text:SetAlpha(hideNames and 0 or 1) end
                if b.HotKey then
                    b.HotKey:SetAlpha(hideKeys and 0 or 1)
                    if b.HotKey.SetTextScale then b.HotKey:SetTextScale(keySize) end
                end
            end
            local caps = bar.EndCaps
            if caps then
                local alpha = ns.GetOption(name, "hideGryphons") and 0 or 1
                if caps.LeftEndCap then caps.LeftEndCap:SetAlpha(alpha) end
                if caps.RightEndCap then caps.RightEndCap:SetAlpha(alpha) end
            end
        end
    end
end

-- true when this bar has gryphons to hide
function ns.HasGryphons(name)
    local bar = _G[name]
    return (bar and bar.EndCaps and (bar.EndCaps.LeftEndCap or bar.EndCaps.RightEndCap)) and true or false
end

ns.OnLogin(function()
    for name, prefix in pairs(BARS) do
        if _G[name] then
            for _, b in ipairs(Buttons(prefix)) do
                if not b.__bbemBar then
                    b.__bbemBar = name
                    if type(b.UpdateRangeIndicator) == "function" then hooksecurefunc(b, "UpdateRangeIndicator", RangeTint) end
                    if type(b.UpdateUsable) == "function" then hooksecurefunc(b, "UpdateUsable", KeepRed) end
                end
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
