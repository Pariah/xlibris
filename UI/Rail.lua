-- The rail: a strip of logos at the left edge of every module's window, Xlibris's own on top. A click swaps one window
-- for the other in place, so the modules read as one window even though each keeps its own size and pages.
--   Xlibris.Attach(ADDON, frame, T)    adds the rail to a top-level window. Call it after the window's own OnShow is set.
-- W.Window does this by itself; a module that builds its own window calls it.
local ADDON, X = ...

local SIZE, GAP, STEP, PAD = 48, 8, 42, 6
X.RAIL_W = SIZE + GAP

-- A logo tinted with r, g, b: the module's own, or its first letter when it has none.
function X.Logo(parent, T, module, size)
    if module.logo then
        local t = parent:CreateTexture(nil, "ARTWORK")
        t:SetTexture(module.logo .. "64", nil, nil, "TRILINEAR")
        t:SetSize(size, size)
        return t, function(r, g, b, a) t:SetVertexColor(r, g, b, a or 1) end
    end
    local fs = T.Text(parent, "heavy", math.floor(size * 0.85), nil, "ARTWORK")
    fs:SetText(module.title:sub(1, 1):upper())
    return fs, function(r, g, b, a) fs:SetTextColor(r, g, b, a or 1) end
end

local shown -- the window on screen

-- Puts a window's top-left corner where another's is. Offsets count in the moved window's own units.
local function PlaceOver(frame, other)
    local left, top = other:GetLeft(), other:GetTop()
    if not (left and top) then return end
    local k = other:GetEffectiveScale() / frame:GetEffectiveScale()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * k, top * k)
end

-- Opens a module. Its window takes the place of ours when it has the rail; one whose settings live in someone else's
-- window (EUI Pariah) would leave ours open behind it, so that is closed here.
function X.OpenModule(m)
    local before = shown
    m:Open()
    if before and before:IsShown() and not m.attached then before:Hide() end
end

function X.Attach(addon, frame, T)
    local C = T.C
    local rail = CreateFrame("Frame", nil, frame)
    frame.rail = rail
    rail:SetPoint("TOPRIGHT", frame, "TOPLEFT", -GAP, 0)
    rail:EnableMouse(true)
    T.Shadow(rail)
    T.Box(rail, 10, C.sidebar, C.border)
    rail.buttons = {}

    local y = -PAD
    local function Add(key, module, tip, onClick)
        local b = CreateFrame("Button", nil, rail)
        b.key = key
        b:SetSize(36, 36)
        b:SetPoint("TOP", rail, "TOP", 0, y)
        y = y - STEP
        local here = key == addon
        local r, g, bl = module:Accent()
        b.bg = T.Round(b, 7, { r, g, bl, 0.12 })
        b.bg:SetShown(here)
        b.hover = T.Round(b, 7, C.hover, "BACKGROUND", 2)
        b.hover:SetShown(false)
        local logo, tint = X.Logo(b, T, module, 22)
        logo:SetPoint("CENTER")
        local function Paint(lit)
            if lit then tint(module:Accent()) else tint(T.RGBA(C.dim)) end
        end
        Paint(here)
        b:SetScript("OnEnter", function(self)
            Paint(true)
            if not here then self.hover:SetShown(true) end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(tip, 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            Paint(here)
            self.hover:SetShown(false)
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", function() if not here then onClick() end end)
        b.Repaint = function()
            local ar, ag, ab = module:Accent()
            b.bg:SetColor(ar, ag, ab, 0.12)
            Paint(here)
        end
        rail.buttons[#rail.buttons + 1] = b
        return b
    end

    local home = Add(ADDON, X.Self(), "Xlibris", function() X.OpenShelf() end)
    local rule = rail:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(T.RGBA(C.line))
    T.Hairline(rule)
    rule:SetPoint("TOPLEFT", rail, "TOPLEFT", 10, y - 1)
    rule:SetPoint("TOPRIGHT", rail, "TOPRIGHT", -10, y - 1)
    y = y - 8
    rail.home = home
    for _, m in ipairs(X.Modules()) do
        if m:CanOpen() then
            Add(m.key, m, m.title, function() X.OpenModule(m) end)
        end
        if m.key == addon then m.attached = true end
    end
    rail:SetSize(SIZE, -y - (STEP - 36) + PAD)

    -- the rail counts as part of the window at the screen's edge
    frame:SetClampRectInsets(-X.RAIL_W, 0, 0, 0)
    frame:HookScript("OnShow", function(self)
        local before = shown
        shown = self
        if before and before ~= self and before:IsShown() then
            PlaceOver(self, before)
            before:Hide()
        end
        for _, b in ipairs(rail.buttons) do b.Repaint() end
    end)
end
