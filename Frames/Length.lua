-------------------------------------------------------------------------------
--  Better Blizzard Edit Mode - bar length on the player, target and focus frames
--
--  Makes the health and power bars longer without making the frame taller,
--  using Blizzard's own frame art. The art is one fixed picture, so it is
--  drawn in three pieces from the same picture: the end with the portrait, a
--  band cut from the middle of the bars, and the far end. Only the band is
--  stretched, so the portrait ring and both ends stay crisp. The frame grows
--  away from its portrait.
--
--  Only the frame's outline is stretched. The combat flash and the rested
--  glow are left as Blizzard draws them (an attempt to stretch those too
--  looked wrong in game and was taken back out).
--
--  100% is Blizzard's frame, untouched (the pieces are hidden and the original
--  art shown). Anything Blizzard resets (new target type, leaving a vehicle)
--  is measured again and stretched again. Out of combat only.
--
--  The value is kept per Edit Mode layout (see EditModePanel.lua).
-------------------------------------------------------------------------------
local _, ns = ...

local FRAMES = {
    PlayerFrame = { art = "PlayerFrameContainer", global = { "PlayerName" } }, -- name stays centered on the bars
    TargetFrame = { art = "TargetFrameContainer", also = { "ReputationColor" } },
    -- the focus frame is built like the target frame
    FocusFrame  = { art = "TargetFrameContainer", also = { "ReputationColor" } },
    -- the classic party frames: one value for all four, each stretched alike
    PartyFrame  = { members = 4 },
}

-- the frames a name stands for, each with its piece of frame art
local function Targets(name)
    local def, list = FRAMES[name], {}
    local frame = _G[name]
    if not frame then return list end
    if def.members then
        for i = 1, def.members do
            local m = frame["MemberFrame" .. i]
            if m then list[#list + 1] = { m, m.Texture } end
        end
    else
        local art = frame[def.art]
        list[1] = { frame, art and art.FrameTexture }
    end
    return list
end

local function Bars(frame)
    return frame.healthbar or frame.HealthBar, frame.manabar or frame.ManaBar
end

-- what we last set on a region, so a value Blizzard has since changed is
-- recognised as its new starting point
local state = setmetatable({}, { __mode = "k" })

local function Widen(r, extra, growLeft, widened)
    if not r or r:GetNumPoints() ~= 1 then return end -- sized by its anchors: follows its parent
    local st = state[r] or {}
    state[r] = st
    local w = r:GetWidth()
    if not st.setW or math.abs(w - st.setW) > 0.5 then st.origW = w end
    local p, rel, rp, x, y = r:GetPoint(1)
    if not st.setX or p ~= st.point or math.abs(x - st.setX) > 0.5 then st.origX, st.point = x, p end
    -- keep the portrait end where it is: move the anchor only when it is on
    -- the side the frame grows towards
    -- (a part hung on another part that grows is carried along by it already)
    local shift = 0
    local left, right = p:find("LEFT"), p:find("RIGHT")
    if widened and widened[rel] then shift = 0
    elseif growLeft and left then shift = -extra
    elseif not growLeft and right then shift = extra
    elseif not left and not right then shift = (growLeft and -1 or 1) * extra / 2 end
    st.setW, st.setX = st.origW + extra, st.origX + shift
    r:SetWidth(st.setW)
    r:SetPoint(p, rel, rp, st.setX, y)
end

-- the bar, the container Blizzard keeps it in (when that is about the bar's
-- size, not the whole frame) and their masks
local function BarParts(bar, parts)
    if not bar then return end
    parts[#parts + 1] = bar
    local holder = bar:GetParent()
    local own = { bar }
    if holder and holder:GetWidth() < bar:GetWidth() * 1.3 then
        parts[#parts + 1] = holder
        own[2] = holder
    end
    for _, f in ipairs(own) do
        for _, region in ipairs({ f:GetRegions() }) do
            if region:IsObjectType("MaskTexture") then parts[#parts + 1] = region end
        end
    end
end

-- a named part of the frame, wherever above the health bar Blizzard keeps it
local function Named(frame, key)
    local hb = Bars(frame)
    local f = hb and hb:GetParent()
    while f do
        if f[key] then return f[key] end
        if f == frame then return end
        f = f:GetParent()
    end
end

local function Pieces(tex)
    local st = state[tex] or {}
    state[tex] = st
    if not st.pieces then
        st.pieces = {}
        local layer, sub = tex:GetDrawLayer()
        for i = 1, 3 do st.pieces[i] = tex:GetParent():CreateTexture(nil, layer, nil, sub) end
        -- Blizzard swaps the art (target type) and hides it (vehicles)
        hooksecurefunc(tex, "SetAtlas", function() ns.RefreshBarLength() end)
        local function Mirror() for _, p in ipairs(st.pieces) do p:SetShown(st.on and tex:IsShown()) end end
        hooksecurefunc(tex, "Show", Mirror)
        hooksecurefunc(tex, "Hide", Mirror)
        hooksecurefunc(tex, "SetShown", Mirror)
        st.Mirror = Mirror
    end
    return st
end

local function Restore(frame, def)
    local parts = {}
    local health, mana = Bars(frame)
    BarParts(health, parts)
    BarParts(mana, parts)
    for _, key in ipairs(def.also or {}) do parts[#parts + 1] = Named(frame, key) end
    for _, name in ipairs(def.global or {}) do parts[#parts + 1] = _G[name] end
    for _, r in ipairs(parts) do Widen(r, 0) end
    return parts
end

local function ApplyTo(frame, tex, def, percent)
    local hb = Bars(frame)
    if not (tex and hb and tex.GetAtlas and C_Texture and C_Texture.GetAtlasInfo) then return false end

    -- back to Blizzard's own sizes first, so everything is measured clean
    local parts = Restore(frame, def)
    local st = Pieces(tex)
    local info = tex:GetAtlas() and C_Texture.GetAtlasInfo(tex:GetAtlas())
    local w, h = tex:GetSize()
    local extra = hb:GetWidth() * (percent - 100) / 100
    if extra < 0.5 or not info or not (tex:GetLeft() and hb:GetLeft()) or w <= 0 then
        st.on = false
        tex:SetAlpha(1)
        st.Mirror()
        return true
    end

    -- the band to stretch: the middle 40% of the health bar, as a share of the art
    local ts, bs = tex:GetEffectiveScale(), hb:GetEffectiveScale()
    local barLeft = (hb:GetLeft() * bs - tex:GetLeft() * ts) / ts
    local barW = hb:GetWidth() * bs / ts
    local a = math.max(0, math.min(1, (barLeft + barW * 0.3) / w))
    local b = math.max(a, math.min(1, (barLeft + barW * 0.7) / w))
    local growLeft = barLeft + barW / 2 < w / 2 -- bars on the left: the portrait is on the right
    local extraArt = extra * bs / ts

    local l, r, t, bt = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    local file = info.file or info.filename
    local widths = { a * w, (b - a) * w + extraArt, (1 - b) * w }
    local cuts = { 0, a, b, 1 }
    for i, p in ipairs(st.pieces) do
        p:SetTexture(file)
        p:SetTexCoord(l + (r - l) * cuts[i], l + (r - l) * cuts[i + 1], t, bt)
        p:SetSize(widths[i], h)
        -- color only: a texture's alpha is part of its vertex color, and the
        -- original's is 0 while the pieces stand in for it
        local cr, cg, cb = tex:GetVertexColor()
        p:SetVertexColor(cr, cg, cb, 1)
        p:ClearAllPoints()
    end
    local left, mid, right = st.pieces[1], st.pieces[2], st.pieces[3]
    if growLeft then
        right:SetPoint("TOPRIGHT", tex, "TOPRIGHT")
        mid:SetPoint("TOPRIGHT", right, "TOPLEFT")
        left:SetPoint("TOPRIGHT", mid, "TOPLEFT")
    else
        left:SetPoint("TOPLEFT", tex, "TOPLEFT")
        mid:SetPoint("TOPLEFT", left, "TOPRIGHT")
        right:SetPoint("TOPLEFT", mid, "TOPRIGHT")
    end
    st.on = true
    tex:SetAlpha(0)
    st.Mirror()
    local widened = {}
    for _, part in ipairs(parts) do widened[part] = true end
    for _, part in ipairs(parts) do Widen(part, extra, growLeft, widened) end
    return true
end

-- true when this client's frame is one we know how to stretch
function ns.CanSetBarLength(name)
    if not FRAMES[name] then return false end
    local t = Targets(name)[1]
    return (t and t[2] and t[2].GetAtlas and Bars(t[1])) and true or false
end

local function Apply(name)
    local percent = ns.GetLayoutValue(name, "barLength") or 100
    for _, t in ipairs(Targets(name)) do ApplyTo(t[1], t[2], FRAMES[name], percent) end
end

local pending
function ns.RefreshBarLength()
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = nil
        ns.RunOutOfCombat("barLength", function()
            for name in pairs(FRAMES) do
                local ok, err = pcall(Apply, name)
                if not ok then ns.lengthError = tostring(err) end
            end
        end)
    end)
end

ns.OnLogin(function()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_TARGET_CHANGED")
    ev:RegisterEvent("PLAYER_FOCUS_CHANGED")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:SetScript("OnEvent", ns.RefreshBarLength)
    for _, fn in ipairs({ "PlayerFrame_UpdateArt", "PlayerFrame_ToPlayerArt" }) do
        if _G[fn] then hooksecurefunc(fn, ns.RefreshBarLength) end
    end
    ns.RefreshBarLength()
end)
