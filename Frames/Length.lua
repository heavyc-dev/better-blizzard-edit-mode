-------------------------------------------------------------------------------
--  Better Blizzard UI - bar length on the player, target and focus frames
--
--  Makes the health and power bars longer without making the frame taller,
--  using Blizzard's own frame art. Each piece of art (the frame, its combat
--  flash, the rested glow) is one fixed picture, so it is shown in three
--  parts cut from that same picture: the end with the portrait, a band from
--  the middle of the bars, and the far end. Only the band is stretched, so
--  the portrait ring and both ends stay crisp. The frame grows away from its
--  portrait.
--
--  Blizzard's own texture stays in charge: it is cropped to the portrait end,
--  and the two added parts copy its color, alpha and visibility every frame,
--  so pulsing and flashing carry across the whole length.
--
--  100% is Blizzard's frame, untouched. Anything Blizzard resets (new target
--  type, leaving a vehicle) is measured again and stretched again.
--
--  The value is kept per Edit Mode layout (see EditModePanel.lua).
-------------------------------------------------------------------------------
local _, ns = ...

-- art: the textures to cut, as key paths from the frame. also / global: other
-- parts that follow the bars.
local FRAMES = {
    PlayerFrame = {
        art = {
            { "PlayerFrameContainer", "FrameTexture" },
            { "PlayerFrameContainer", "FrameFlash" },
            { "PlayerFrameContainer", "AlternatePowerFrameTexture" },
            { "PlayerFrameContent", "PlayerFrameContentMain", "StatusTexture" },
        },
        global = { "PlayerName" }, -- stays centered on the bars
    },
    TargetFrame = {
        art = {
            { "TargetFrameContainer", "FrameTexture" },
            { "TargetFrameContainer", "Flash" },
        },
        also = { "ReputationColor" },
    },
}
FRAMES.FocusFrame = FRAMES.TargetFrame -- the focus frame is built like the target frame

local state = setmetatable({}, { __mode = "k" })
local function State(r)
    local st = state[r]
    if not st then
        st = {}
        state[r] = st
    end
    return st
end

local function Resolve(frame, path)
    local f = frame
    for _, key in ipairs(path) do
        f = f and f[key]
    end
    return f
end

-------------------------------------------------------------------------------
--  Bars and what hangs off them: wider by `extra`, the portrait end fixed.
--  What we last set is remembered, so a value Blizzard has since changed is
--  recognised as its new starting point.
-------------------------------------------------------------------------------
local retryAfterCombat

local function Widen(r, extra, growLeft, widened)
    if not r or r:GetNumPoints() ~= 1 then return end -- sized by its anchors: follows its parent
    if InCombatLockdown() and r.IsProtected and r:IsProtected() then
        retryAfterCombat = true
        return
    end
    local st = State(r)
    local w = r:GetWidth()
    if not st.setW or math.abs(w - st.setW) > 0.5 then st.origW = w end
    local p, rel, rp, x, y = r:GetPoint(1)
    if not st.setX or p ~= st.point or math.abs(x - st.setX) > 0.5 then st.origX, st.point = x, p end
    -- keep the portrait end where it is: move the anchor only when it is on
    -- the side the frame grows towards (a part hung on another part that
    -- grows is carried along by it already)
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
    local f = frame.healthbar and frame.healthbar:GetParent()
    while f do
        if f[key] then return f[key] end
        if f == frame then return end
        f = f:GetParent()
    end
end

local function Parts(frame, def)
    local parts = {}
    BarParts(frame.healthbar, parts)
    BarParts(frame.manabar, parts)
    for _, key in ipairs(def.also or {}) do parts[#parts + 1] = Named(frame, key) end
    for _, name in ipairs(def.global or {}) do parts[#parts + 1] = _G[name] end
    return parts
end

-------------------------------------------------------------------------------
--  Art: one texture shown as three
-------------------------------------------------------------------------------
local sliced = {} -- textures currently cut, for the per-frame copy below

local function AtlasCoords(tex)
    local atlas = tex.GetAtlas and tex:GetAtlas()
    local info = atlas and C_Texture.GetAtlasInfo(atlas)
    if not info then return end
    return info.file or info.filename, info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
end

-- back to how Blizzard has it
local function Unslice(tex)
    local st = State(tex)
    if not st.cut then return end
    st.cut = nil
    sliced[tex] = nil
    for _, p in ipairs(st.pieces) do p:Hide() end
    local file, l, r, t, b = AtlasCoords(tex)
    if file then tex:SetTexCoord(l, r, t, b) end
    -- size and anchor: only where they are still ours (Blizzard may have set
    -- new ones along with new art)
    if math.abs(tex:GetWidth() - st.setW) < 0.5 then tex:SetSize(st.w, st.h) end
    local p, _, _, x = tex:GetPoint(1)
    if tex:GetNumPoints() == 1 and p == st.corner and math.abs(x - st.setX) < 0.5 then
        tex:ClearAllPoints()
        tex:SetPoint(unpack(st.point))
    end
end

local function Slice(tex, hb, extra)
    Unslice(tex)
    if extra < 0.5 then return end
    local file, l, r, t, b = AtlasCoords(tex)
    local parent = tex:GetParent()
    if not (file and tex:GetLeft() and hb:GetLeft() and parent:GetLeft()) or tex:GetNumPoints() ~= 1 then return end
    local st = State(tex)
    if not st.pieces then
        st.pieces = {}
        local layer, sub = tex:GetDrawLayer()
        for i = 1, 2 do st.pieces[i] = parent:CreateTexture(nil, layer, nil, sub) end
        hooksecurefunc(tex, "SetAtlas", function() ns.RefreshBarLength() end) -- new art: cut it again
    end

    -- the band to stretch: the middle 40% of the health bar, as a share of the art
    local w, h = tex:GetSize()
    local ratio = hb:GetEffectiveScale() / tex:GetEffectiveScale()
    local barLeft, barW = hb:GetLeft() * ratio - tex:GetLeft(), hb:GetWidth() * ratio
    local from = math.max(0, math.min(1, (barLeft + barW * 0.3) / w))
    local to = math.max(from, math.min(1, (barLeft + barW * 0.7) / w))
    local growLeft = barLeft + barW / 2 < w / 2 -- bars on the left: the portrait is on the right
    local function Coords(texture, a, z) texture:SetTexCoord(l + (r - l) * a, l + (r - l) * z, t, b) end

    -- Blizzard's texture becomes the portrait end, pinned by its outer corner
    st.w, st.h, st.point = w, h, { tex:GetPoint(1) }
    local y = tex:GetTop() - parent:GetTop()
    local mid, far = st.pieces[1], st.pieces[2]
    for _, p in ipairs(st.pieces) do
        p:SetTexture(file)
        p:SetBlendMode(tex:GetBlendMode())
        p:ClearAllPoints()
    end
    if growLeft then
        st.corner, st.setX, st.setW = "TOPRIGHT", tex:GetRight() - parent:GetRight(), (1 - to) * w
        Coords(tex, to, 1)
        mid:SetPoint("TOPRIGHT", tex, "TOPLEFT")
        far:SetPoint("TOPRIGHT", mid, "TOPLEFT")
        Coords(far, 0, from)
        far:SetSize(from * w, h)
    else
        st.corner, st.setX, st.setW = "TOPLEFT", tex:GetLeft() - parent:GetLeft(), from * w
        Coords(tex, 0, from)
        mid:SetPoint("TOPLEFT", tex, "TOPRIGHT")
        far:SetPoint("TOPLEFT", mid, "TOPRIGHT")
        Coords(far, to, 1)
        far:SetSize((1 - to) * w, h)
    end
    Coords(mid, from, to)
    mid:SetSize((to - from) * w + extra * ratio, h)
    tex:ClearAllPoints()
    tex:SetPoint(st.corner, parent, st.corner, st.setX, y)
    tex:SetWidth(st.setW)
    st.cut = true
    sliced[tex] = st
end

-- the added parts look exactly like Blizzard's texture does this frame
local copier = CreateFrame("Frame")
copier:SetScript("OnUpdate", function()
    for tex, st in pairs(sliced) do
        local shown, alpha = tex:IsShown(), tex:GetAlpha()
        local cr, cg, cb = tex:GetVertexColor()
        for _, p in ipairs(st.pieces) do
            p:SetShown(shown)
            if shown then p:SetVertexColor(cr, cg, cb, alpha) end
        end
    end
end)

-------------------------------------------------------------------------------
local function Apply(name)
    local frame, def = _G[name], FRAMES[name]
    local hb = frame and frame.healthbar
    if not hb then return end
    local percent = ns.GetLayoutValue(name, "barLength") or 100

    -- back to Blizzard's own sizes first, so everything is measured clean
    local parts = Parts(frame, def)
    for _, part in ipairs(parts) do Widen(part, 0) end
    local arts = {}
    for _, path in ipairs(def.art) do
        local tex = Resolve(frame, path)
        if tex then
            Unslice(tex)
            arts[#arts + 1] = tex
        end
    end
    local extra = hb:GetWidth() * (percent - 100) / 100
    if extra < 0.5 or not (arts[1] and arts[1]:GetLeft() and hb:GetLeft()) then return end

    local growLeft = hb:GetLeft() + hb:GetWidth() / 2 < arts[1]:GetLeft() + arts[1]:GetWidth() / 2
    for _, tex in ipairs(arts) do Slice(tex, hb, extra) end
    local widened = {}
    for _, part in ipairs(parts) do widened[part] = true end
    for _, part in ipairs(parts) do Widen(part, extra, growLeft, widened) end
end

-- true when this client's frame is one we know how to stretch
function ns.CanSetBarLength(name)
    local frame, def = _G[name], FRAMES[name]
    local tex = frame and def and Resolve(frame, def.art[1])
    return (tex and tex.GetAtlas and frame.healthbar and C_Texture and C_Texture.GetAtlasInfo) and true or false
end

local pending
function ns.RefreshBarLength()
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = nil
        retryAfterCombat = nil
        for name in pairs(FRAMES) do
            if ns.CanSetBarLength(name) then
                local ok, err = pcall(Apply, name)
                if not ok then ns.lengthError = tostring(err) end
            end
        end
        -- a part the game locks in combat: finish when the fight is over
        if retryAfterCombat then ns.RunOutOfCombat("barLength", ns.RefreshBarLength) end
    end)
end

ns.OnLogin(function()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_TARGET_CHANGED")
    ev:RegisterEvent("PLAYER_FOCUS_CHANGED")
    ev:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
    ev:SetScript("OnEvent", ns.RefreshBarLength)
    for _, fn in ipairs({ "PlayerFrame_UpdateArt", "PlayerFrame_ToPlayerArt" }) do
        if _G[fn] then hooksecurefunc(fn, ns.RefreshBarLength) end
    end
    ns.RefreshBarLength()
end)
