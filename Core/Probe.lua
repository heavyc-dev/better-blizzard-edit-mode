-------------------------------------------------------------------------------
--  Better Blizzard UI - /bbui probe
--  Support tool: writes how this client builds the player frame, the target
--  frame and Edit Mode's settings box (every part's name, size, anchors and
--  art) into the saved settings, readable from the SavedVariables file after a
--  /reload. Nothing else uses it.
-------------------------------------------------------------------------------
local _, ns = ...

local MAX_DEPTH, MAX_LINES = 6, 900

local function Num(v) return type(v) == "number" and ("%.1f"):format(v) or tostring(v) end

local function Describe(obj, key)
    local parts = { key, obj:GetObjectType() }
    local name = obj.GetName and obj:GetName()
    if name then parts[#parts + 1] = "name=" .. name end
    parts[#parts + 1] = ("size=%sx%s"):format(Num(obj:GetWidth()), Num(obj:GetHeight()))
    parts[#parts + 1] = "shown=" .. tostring(obj:IsShown())
    for i = 1, obj:GetNumPoints() do
        local p, rel, rp, x, y = obj:GetPoint(i)
        local relName = rel and ((rel.GetName and rel:GetName()) or (rel.GetDebugName and rel:GetDebugName())) or "nil"
        parts[#parts + 1] = ("pt%d=%s>%s.%s(%s,%s)"):format(i, tostring(p), tostring(relName), tostring(rp), Num(x), Num(y))
    end
    if obj.GetAtlas and obj:GetAtlas() then parts[#parts + 1] = "atlas=" .. tostring(obj:GetAtlas()) end
    if obj.GetTexture and not (obj.GetAtlas and obj:GetAtlas()) and obj:GetObjectType() ~= "FontString" then
        parts[#parts + 1] = "tex=" .. tostring(obj:GetTexture())
    end
    if obj.GetDrawLayer then parts[#parts + 1] = "layer=" .. tostring(obj:GetDrawLayer()) end
    return table.concat(parts, " ")
end

local function Walk(obj, key, depth, out, seen)
    if #out >= MAX_LINES or seen[obj] then return end
    seen[obj] = true
    local ok, line = pcall(Describe, obj, key)
    out[#out + 1] = ("  "):rep(depth) .. (ok and line or (key .. " ?"))
    if depth >= MAX_DEPTH then return end
    -- named parts first (their key is what code refers to), then the rest
    local keyed = {}
    for k, v in pairs(obj) do
        if type(k) == "string" and type(v) == "table" and type(v.GetObjectType) == "function" and k ~= "__index" then
            keyed[#keyed + 1] = k
        end
    end
    table.sort(keyed)
    for _, k in ipairs(keyed) do
        local v = obj[k]
        if v.GetParent and v:GetParent() == obj then Walk(v, k, depth + 1, out, seen) end
    end
    if obj.GetRegions then
        for _, r in ipairs({ obj:GetRegions() }) do Walk(r, "(region)", depth + 1, out, seen) end
    end
    if obj.GetChildren then
        for _, c in ipairs({ obj:GetChildren() }) do Walk(c, "(child)", depth + 1, out, seen) end
    end
end

function ns.Probe()
    local out = { ("client %s build %s"):format(tostring(select(4, GetBuildInfo())), tostring(select(2, GetBuildInfo()))) }
    if ns.lengthError then out[#out + 1] = "lengthError: " .. ns.lengthError end
    for _, name in ipairs({ "PlayerFrame", "TargetFrame", "EditModeSystemSettingsDialog" }) do
        local f = _G[name]
        if f then
            local methods = {}
            for k, v in pairs(getmetatable(f) and f or {}) do
                if type(v) == "function" then methods[#methods + 1] = k end
            end
            table.sort(methods)
            out[#out + 1] = name .. " methods: " .. table.concat(methods, " "):sub(1, 1500)
            Walk(f, name, 0, out, {})
        else
            out[#out + 1] = name .. ": not found"
        end
    end
    ns.db.probe = out
    ns.Print("Probe saved (%d lines). /reload so it can be read.", #out)
end
