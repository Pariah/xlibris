-- The Ledger look every module shares: warm charcoal, hairline rules, Manrope and IBM Plex Mono.
--   local T = Xlibris.Theme(ADDON)     a module's theme: the shared functions, plus its own accent, logo and icons
-- T.C is the module's own copy of the colours (add to it freely). T.Icon looks in the module's Media\Icons.
-- Media/ holds the only copies of the fonts (SIL OFL, licences beside them, Plex unmodified), the corner disc and the
-- shadows.
local ADDON, X = ...

local Base = {}
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
Base.KIT = MEDIA
Base.CIRCLE = MEDIA .. "Textures\\Circle32"

local Hex = X.Hex
Base.Hex = Hex

local function Colours()
    return {
        sidebar = Hex("0F0F0E"), inset = Hex("121110"), window = Hex("151413"), header = Hex("171615"),
        card = Hex("1A1918"), field = Hex("1B1A18"), control = Hex("201F1D"), controlHover = Hex("292725"),
        text = Hex("ECE8E1"), label = Hex("E2DDD4"), quiet = Hex("A39E95"), dim = Hex("8A857B"), disabled = Hex("6B665E"),
        bone = Hex("D9D2C3"), track = Hex("34322F"), toggleOff = Hex("2E2C29"),
        line = { 1, 1, 1, 0.07 }, border = { 1, 1, 1, 0.10 }, borderHover = { 1, 1, 1, 0.18 },
        rowLine = { 1, 1, 1, 0.045 }, cardBorder = { 1, 1, 1, 0.06 }, hover = { 1, 1, 1, 0.05 }, stripe = { 1, 1, 1, 0.022 },
        good = Hex("7CCB8E"), warn = Hex("E3B460"), low = Hex("E07A5F"),
    }
end
local C = Colours()

function Base.RGBA(c, a) return c[1], c[2], c[3], a or c[4] or 1 end

-- "|cffRRGGBB" for a token.
function Base.Code(c)
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

Base.UI = {
    medium = MEDIA .. "Fonts\\Manrope-Medium.ttf",
    semibold = MEDIA .. "Fonts\\Manrope-SemiBold.ttf",
    bold = MEDIA .. "Fonts\\Manrope-Bold.ttf",
    heavy = MEDIA .. "Fonts\\Manrope-ExtraBold.ttf",
    caps = MEDIA .. "Fonts\\Manrope-BoldTracked.ttf", -- letter-spaced, for small all-caps labels
    mono = MEDIA .. "Fonts\\IBMPlexMono-Medium.ttf",
}

-- A flat font string in one of the Base.UI faces. Left-aligned, single line, no shadow.
function Base.Text(parent, face, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(Base.UI[face] or Base.UI.medium, size, "")
    fs:SetTextColor(Base.RGBA(color or C.text))
    fs:SetShadowOffset(0, 0)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    return fs
end

-- One screen pixel in a region's own units: the pixel-to-UI factor over the effective scale. Exactly one pixel
-- (PixelUtil.GetNearestPixelSize(1, ...) gives two once a UI unit covers more than 1.5 pixels).
function Base.Px(region)
    local factor = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()
    if type(factor) ~= "number" or factor <= 0 or factor == math.huge then
        local h = GetPhysicalScreenSize and select(2, GetPhysicalScreenSize())
        factor = type(h) == "number" and h > 0 and 768 / h or nil
    end
    local scale = region:GetEffectiveScale()
    if not factor or type(scale) ~= "number" or scale <= 0 then return 1 end
    return factor / scale
end

--------------------------------------------------------------------------------
-- Pixel-true parts: every hairline and text shadow is filed under its top-level window and sized again by
-- Base.Repixel(window) after that window's scale changes (fit-to-screen, the game's UI scale, a new resolution).
--------------------------------------------------------------------------------
local tracked = {} -- window -> { [region] = "row" | "column" | "shadow" }

local function TopOf(region)
    local r = region
    while true do
        local up = r:GetParent()
        if not up or up == UIParent then return r end
        r = up
    end
end

local function Fit(region, kind)
    local px = Base.Px(region)
    if kind == "row" then
        region:SetHeight(px)
    elseif kind == "column" then
        region:SetWidth(px)
    else
        region:SetShadowOffset(px, -px)
    end
end

local function Track(region, kind)
    local top = TopOf(region)
    local set = tracked[top]
    if not set then
        set = setmetatable({}, { __mode = "k" })
        tracked[top] = set
    end
    set[region] = kind
    Fit(region, kind)
end

-- Makes tex a one-pixel line (one tall, or one wide with column): edges rounded to whole pixels, grid snapping off,
-- so a solid line neither fades nor doubles.
function Base.Hairline(tex, column)
    if tex.SetRoundLayoutToNearestPixel then tex:SetRoundLayoutToNearestPixel(true) end
    if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false) end
    if tex.SetTexelSnappingBias then tex:SetTexelSnappingBias(0) end
    Track(tex, column and "column" or "row")
    return tex
end

-- A text shadow exactly one pixel down-right, kept there through scale changes.
function Base.TextShadow(fs, alpha)
    fs:SetShadowColor(0, 0, 0, alpha or 0.5)
    Track(fs, "shadow")
    return fs
end

function Base.Repixel(window)
    for top, set in pairs(tracked) do
        if not window or top == window then
            for region, kind in pairs(set) do Fit(region, kind) end
        end
    end
end

function Base.Forget(window) tracked[window] = nil end

-- Puts a window on whole pixels: rounds its size, then moves its one anchor by however far its left and top edges are
-- off the pixel grid.
function Base.SnapToPixels(frame)
    if frame:GetNumPoints() ~= 1 then return end
    local px = Base.Px(frame)
    local function Grid(v) return math.floor(v / px + 0.5) * px end
    local w, h = frame:GetSize()
    if w and h and w > 0 and h > 0 then
        local gw, gh = Grid(w), Grid(h)
        if math.abs(gw - w) + math.abs(gh - h) > 1e-4 then frame:SetSize(gw, gh) end
    end
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    local dx, dy = Grid(left) - left, Grid(top) - top
    if math.abs(dx) + math.abs(dy) < 1e-4 then return end
    local point, rel, relPoint, x, y = frame:GetPoint(1)
    frame:SetPoint(point, rel, relPoint, (x or 0) + dx, (y or 0) + dy)
end

-- Base.OnRescale(fn): fn runs once after the UI scale or the resolution changes (next frame), before every window is
-- repixelled.
local rescaleHooks = {}
function Base.OnRescale(fn) rescaleHooks[#rescaleHooks + 1] = fn end
do
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("UI_SCALE_CHANGED")
    watch:RegisterEvent("DISPLAY_SIZE_CHANGED")
    local queued
    watch:SetScript("OnEvent", function()
        if queued then return end
        queued = true
        C_Timer.After(0, function()
            queued = false
            for _, fn in ipairs(rescaleHooks) do fn() end
            Base.Repixel()
        end)
    end)
end

--------------------------------------------------------------------------------
-- Drop shadow baked by _dev/shadow.py: eight slices, no middle; numbers match the bake (128px image, window edge 32px
-- in, 60px corner slices, half a UI unit per image pixel).
--------------------------------------------------------------------------------
local SHADOW_OUT, SHADOW_CORNER, SHADOW_CUT = 16, 30, 60 / 128

local Shadow = {}
Shadow.__index = Shadow
function Shadow:SetShown(on) for _, t in ipairs(self) do t:SetShown(on) end end

-- square: for a window with square corners.
function Base.Shadow(frame, square)
    local file = MEDIA .. "Textures\\" .. (square and "ShadowSquare128" or "Shadow128")
    local lo, hi = SHADOW_CUT, 1 - SHADOW_CUT
    local o, c = SHADOW_OUT, SHADOW_CORNER
    local s = setmetatable({}, Shadow)
    local function Slice(l, r, t, b)
        local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        tex:SetTexture(file, nil, nil, "LINEAR")
        tex:SetTexCoord(l, r, t, b)
        s[#s + 1] = tex
        return tex
    end
    local function Corner(point, l, r, t, b, x, y)
        local tex = Slice(l, r, t, b)
        tex:SetSize(c, c)
        tex:SetPoint(point, frame, point, x, y)
        return tex
    end
    local tl = Corner("TOPLEFT", 0, lo, 0, lo, -o, o)
    local tr = Corner("TOPRIGHT", hi, 1, 0, lo, o, o)
    local bl = Corner("BOTTOMLEFT", 0, lo, hi, 1, -o, -o)
    local br = Corner("BOTTOMRIGHT", hi, 1, hi, 1, o, -o)
    local function Edge(l, r, t, b, a, aPoint, z, zPoint)
        local tex = Slice(l, r, t, b)
        tex:SetPoint("TOPLEFT", a, aPoint)
        tex:SetPoint("BOTTOMRIGHT", z, zPoint)
    end
    Edge(lo, hi, 0, lo, tl, "TOPRIGHT", tr, "BOTTOMLEFT")
    Edge(lo, hi, hi, 1, bl, "TOPRIGHT", br, "BOTTOMLEFT")
    Edge(0, lo, lo, hi, tl, "BOTTOMLEFT", bl, "TOPRIGHT")
    Edge(hi, 1, lo, hi, tr, "BOTTOMLEFT", br, "TOPRIGHT")
    return s
end

function Base.Fill(frame, c, layer, sub)
    local tex = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    tex:SetColorTexture(Base.RGBA(c))
    return tex
end

-- A 1-pixel rule along one edge of a frame.
function Base.Line(frame, edge, c, layer)
    local tex = frame:CreateTexture(nil, layer or "BORDER")
    tex:SetColorTexture(Base.RGBA(c or C.line))
    if edge == "TOP" or edge == "BOTTOM" then
        tex:SetPoint(edge .. "LEFT")
        tex:SetPoint(edge .. "RIGHT")
        Base.Hairline(tex)
    else
        tex:SetPoint("TOP" .. edge)
        tex:SetPoint("BOTTOM" .. edge)
        Base.Hairline(tex, true)
    end
    return tex
end

--------------------------------------------------------------------------------
-- Rounded rectangles: four corners cut from the disc plus three bands, never overlapping (translucent colours stay
-- even). Base.Box adds a 1-pixel border: the border shape, then a fill one pixel inside it. That pixel is baked in when
-- the box is made, so a window must have its final scale before it builds boxes.
--------------------------------------------------------------------------------
local Shape = {}
Shape.__index = Shape
function Shape:SetColor(r, g, b, a)
    for _, t in ipairs(self.round) do t:SetVertexColor(r, g, b, a or 1) end
    for _, t in ipairs(self.flat) do t:SetColorTexture(r, g, b, a or 1) end
end
function Shape:SetShown(on)
    for _, t in ipairs(self.round) do t:SetShown(on) end
    for _, t in ipairs(self.flat) do t:SetShown(on) end
end
function Shape:Show() self:SetShown(true) end
function Shape:Hide() self:SetShown(false) end

local CORNERS = {
    { "TOPLEFT", 1, -1, 0, 0.5, 0, 0.5 },
    { "TOPRIGHT", -1, -1, 0.5, 1, 0, 0.5 },
    { "BOTTOMLEFT", 1, 1, 0, 0.5, 0.5, 1 },
    { "BOTTOMRIGHT", -1, 1, 0.5, 1, 0.5, 1 },
}

-- corners: nil for all four rounded, or a set like { TOPLEFT = true } (the others stay square).
function Base.Round(parent, radius, color, layer, sub, inset, corners)
    inset, layer, sub = inset or 0, layer or "BACKGROUND", sub or 0
    local r = radius
    local s = setmetatable({ round = {}, flat = {} }, Shape)
    for _, c in ipairs(CORNERS) do
        local t = parent:CreateTexture(nil, layer, nil, sub)
        t:SetSize(r, r)
        t:SetPoint(c[1], parent, c[1], c[2] * inset, c[3] * inset)
        if not corners or corners[c[1]] then
            t:SetTexture(Base.CIRCLE, nil, nil, "TRILINEAR")
            t:SetTexCoord(c[4], c[5], c[6], c[7])
            s.round[#s.round + 1] = t
        else
            s.flat[#s.flat + 1] = t
        end
    end
    local function Band(p1, x1, y1, p2, x2, y2)
        local t = parent:CreateTexture(nil, layer, nil, sub)
        t:SetPoint("TOPLEFT", parent, p1, x1, y1)
        t:SetPoint("BOTTOMRIGHT", parent, p2, x2, y2)
        s.flat[#s.flat + 1] = t
    end
    Band("TOPLEFT", inset + r, -inset, "BOTTOMRIGHT", -inset - r, inset)
    Band("TOPLEFT", inset, -inset - r, "BOTTOMLEFT", inset + r, inset + r)
    Band("TOPRIGHT", -inset - r, -inset - r, "BOTTOMRIGHT", -inset, inset + r)
    s:SetColor(Base.RGBA(color))
    return s
end

-- A wash of colour along a rounded box's left edge that fades to nothing `width` in: two left corners and a band at
-- full strength (radius wide), then a horizontal gradient. Give it the box's fill radius and inset so it sits inside
-- the border. :SetColor(c, alpha), :SetShown(on).
local Glow = {}
Glow.__index = Glow
function Glow:SetColor(c, a)
    for _, t in ipairs(self.solid) do t:SetVertexColor(c[1], c[2], c[3], a) end
    self.band:SetColorTexture(c[1], c[2], c[3], a)
    self.fade:SetGradient("HORIZONTAL", CreateColor(c[1], c[2], c[3], a), CreateColor(c[1], c[2], c[3], 0))
end
function Glow:SetShown(on)
    for _, t in ipairs(self.solid) do t:SetShown(on) end
    self.band:SetShown(on)
    self.fade:SetShown(on)
end

function Base.Glow(parent, radius, inset, width, c, a, layer, sub)
    layer, sub = layer or "BACKGROUND", sub or 2
    local r = radius
    local g = setmetatable({ solid = {} }, Glow)
    for i = 1, 3, 2 do
        local cn = CORNERS[i]
        local t = parent:CreateTexture(nil, layer, nil, sub)
        t:SetSize(r, r)
        t:SetPoint(cn[1], parent, cn[1], cn[2] * inset, cn[3] * inset)
        t:SetTexture(Base.CIRCLE, nil, nil, "TRILINEAR")
        t:SetTexCoord(cn[4], cn[5], cn[6], cn[7])
        g.solid[#g.solid + 1] = t
    end
    g.band = parent:CreateTexture(nil, layer, nil, sub)
    g.band:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset - r)
    g.band:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", inset + r, inset + r)
    g.fade = parent:CreateTexture(nil, layer, nil, sub)
    g.fade:SetColorTexture(1, 1, 1, 1)
    g.fade:SetPoint("TOPLEFT", parent, "TOPLEFT", inset + r, -inset)
    g.fade:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", inset + math.max(width, r + 1), inset)
    g:SetColor(c, a)
    return g
end

local Box = {}
Box.__index = Box
function Box:SetFill(c) self.fill:SetColor(Base.RGBA(c)) end
function Box:SetBorder(c) self.edge:SetColor(Base.RGBA(c)) end
function Box:SetShown(on) self.fill:SetShown(on); self.edge:SetShown(on) end

function Base.Box(parent, radius, fill, border, layer, sub, corners)
    local px = Base.Px(parent)
    sub = sub or 0
    return setmetatable({
        edge = Base.Round(parent, radius, border or C.border, layer, sub, 0, corners),
        fill = Base.Round(parent, math.max(radius - px, 1), fill, layer, sub + 1, px, corners),
    }, Box)
end

--------------------------------------------------------------------------------
-- One theme per module. Shared functions come from Base; anything the module sets on T is its own.
--------------------------------------------------------------------------------
function X.Theme(addon)
    local T = setmetatable({ C = Colours(), addon = addon }, { __index = Base })
    local a = X.AccentOf(addon)
    T.C.accent = a
    T.C.accentSoft = { a[1], a[2], a[3], 0.10 }
    T.C.accentLine = { a[1], a[2], a[3], 0.45 }
    T.MEDIA = "Interface\\AddOns\\" .. addon .. "\\Media\\"
    local logo = X.LogoOf(addon)
    if logo then T.LOGO, T.LOGO_BIG = logo .. "64", logo .. "256" end
    -- A white icon from the module's Media\\Icons, tinted. shared: from Xlibris's own.
    function T.Icon(parent, name, size, color, layer, shared)
        local t = parent:CreateTexture(nil, layer or "ARTWORK")
        t:SetTexture((shared and MEDIA or T.MEDIA) .. "Icons\\" .. name, nil, nil, "TRILINEAR")
        t:SetSize(size, size)
        t:SetVertexColor(Base.RGBA(color or C.quiet))
        return t
    end
    return T
end
