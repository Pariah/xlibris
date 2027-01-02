-- The launcher: a small free-standing icon. Left-click opens the Shelf, right-click pops out a grid with the logo of
-- every addon that can open. Drag it anywhere. Its settings are a page of Xlibris's window (UI/Shelf.lua).
--   XlibrisDB = { launcher = { [option] = value }, place = { point, relPoint, x, y } }     shared by every character
--   X.Launcher.Get(key), .Set(key, value), .Reset()
-- Options: shown, side ("left" | "right": where the grid goes when there is room), by ("rows" | "columns": which of the
-- two counts is used, the other side follows), rows, columns, size ("small" | "medium" | "large"), names.
local ADDON, X = ...
local T = X.T
local C = T.C

local L = {}
X.Launcher = L

local DEFAULTS = { shown = true, side = "right", by = "rows", rows = 2, columns = 5, size = "medium", names = false }
local CHOICES = {
    side = { left = true, right = true }, by = { rows = true, columns = true },
    size = { small = true, medium = true, large = true },
}
local SIZES = { small = { 30, 18 }, medium = { 36, 22 }, large = { 46, 28 } } -- a button, the logo in it
local HOME = { "LEFT", "LEFT", 24, 120 }
local PAD, GAP, AWAY, EDGE = 6, 4, 6, 4 -- inside the grid, between logos, grid to icon, grid to the screen's edge
local NAME_H = 16

local db = { launcher = {} } -- replaced by the saved table on ADDON_LOADED
local button, panel

local function Valid(key, v)
    if type(v) ~= type(DEFAULTS[key]) then return false end
    if CHOICES[key] then return CHOICES[key][v] == true end
    return type(v) ~= "number" or (v >= 1 and v == math.floor(v))
end

function L.Get(key)
    local v = db.launcher[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

--------------------------------------------------------------------------------
-- The grid
--------------------------------------------------------------------------------
-- How many logos go in each row, longest first. By rows, they are shared out so the number of rows is always the one
-- asked for (5 in 4 rows: 2 1 1 1), as long as there are that many logos.
function L.Rows(n, by, count)
    local rows = {}
    if by == "columns" then
        while n > 0 do
            rows[#rows + 1] = math.min(n, count)
            n = n - count
        end
    else
        local r = math.min(n, count)
        for i = 1, r do rows[i] = math.floor(n / r) + (i <= n % r and 1 or 0) end
    end
    return rows
end

local function Tile(m)
    local b = CreateFrame("Button", nil, panel)
    b.module = m
    b.wash = T.Round(b, 7, C.hover, "BACKGROUND", 2)
    b.wash:SetShown(false)
    b.logo, b.Tint = X.Logo(b, T, m, 22)
    b.name = T.Text(b, "semibold", 10.5, C.quiet)
    b.name:SetText(m.title)
    b:SetScript("OnEnter", function(self)
        local r, g, bl = m:Accent()
        self.wash:SetColor(r, g, bl, 0.16)
        self.wash:SetShown(true)
        self.name:SetTextColor(T.RGBA(C.text))
    end)
    b:SetScript("OnLeave", function(self)
        self.wash:SetShown(false)
        self.name:SetTextColor(T.RGBA(C.quiet))
    end)
    b:SetScript("OnClick", function()
        panel:Hide()
        X.OpenModule(m)
    end)
    return b
end

-- On the side asked for, or the other when it doesn't fit there and the other has more room. Level with the icon's top,
-- pushed up by as much as would hang off the bottom. Too wide for either side: under the icon, or over it, and along as
-- far as the screen's edge makes it.
local function PlacePanel()
    local left, top = button:GetLeft(), button:GetTop()
    if not (left and top) then return end
    local w, h = panel:GetSize()
    local roomLeft = left - AWAY - EDGE
    local wide, bw = UIParent:GetWidth(), button:GetWidth()
    local roomRight = wide - left - bw - AWAY - EDGE
    local right = L.Get("side") == "right"
    local room, other = right and roomRight or roomLeft, right and roomLeft or roomRight
    if w > room and other > room then right = not right end
    local up = math.max(0, EDGE - (top - h))
    panel:ClearAllPoints()
    if w > math.max(room, other) then
        local x = right and left or left + bw - w
        x = math.max(EDGE, math.min(x, wide - EDGE - w)) - left
        if top - button:GetHeight() - AWAY - EDGE >= h then
            panel:SetPoint("TOPLEFT", button, "BOTTOMLEFT", x, -AWAY)
        else
            panel:SetPoint("BOTTOMLEFT", button, "TOPLEFT", x, AWAY)
        end
    elseif right then
        panel:SetPoint("TOPLEFT", button, "TOPRIGHT", AWAY, up)
    else
        panel:SetPoint("TOPRIGHT", button, "TOPLEFT", -AWAY, up)
    end
    T.SnapToPixels(panel)
end

-- Names go under the logos, or beside them when the grid is a single column: then it reads as a list.
local function Layout(tries)
    local list = {}
    for _, m in ipairs(X.Modules()) do if m:CanOpen() then list[#list + 1] = m end end
    for _, b in pairs(panel.tiles) do b:Hide() end
    local side, logo = SIZES[L.Get("size")][1], SIZES[L.Get("size")][2]
    local by, names = L.Get("by"), L.Get("names")
    local rows = L.Rows(#list, by, L.Get(by))
    local beside = names and rows[1] == 1
    local widest, unmeasured = 0, false
    for _, m in ipairs(list) do
        local b = panel.tiles[m.key] or Tile(m)
        panel.tiles[m.key] = b
        local w = b.name:GetStringWidth()
        widest, unmeasured = math.max(widest, w), unmeasured or w < 1
    end
    local w, h = side, side
    if beside then
        w = side + math.ceil(widest) + 12
    elseif names then
        w, h = math.max(side, math.ceil(widest) + 12), side + NAME_H
    end
    -- more across than the screen is wide: as many as fit
    local most = math.max(1, math.floor((UIParent:GetWidth() - 2 * (EDGE + PAD) + GAP) / (w + GAP)))
    if (rows[1] or 0) > most then rows = L.Rows(#list, "columns", most) end
    local i = 0
    for r, n in ipairs(rows) do
        for c = 1, n do
            i = i + 1
            local m = list[i]
            local b = panel.tiles[m.key]
            b:SetSize(w, h)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", PAD + (c - 1) * (w + GAP), -PAD - (r - 1) * (h + GAP))
            if m.logo then b.logo:SetSize(logo, logo) else b.logo:SetFont(T.UI.heavy, math.floor(logo * 0.85), "") end
            b.logo:ClearAllPoints()
            b.name:ClearAllPoints()
            if beside then
                b.logo:SetPoint("CENTER", b, "LEFT", side / 2, 0)
                b.name:SetPoint("LEFT", b, "LEFT", side, 0)
            else
                b.logo:SetPoint("CENTER", b, "TOP", 0, -side / 2)
                b.name:SetPoint("BOTTOM", b, "BOTTOM", 0, 6)
            end
            b.name:SetShown(names)
            b.Tint(m:Accent())
            b:Show()
        end
    end
    local cols = math.max(rows[1] or 1, 1)
    local lines = math.max(#rows, 1)
    panel:SetSize(2 * PAD + cols * w + (cols - 1) * GAP, 2 * PAD + lines * h + (lines - 1) * GAP)
    PlacePanel()
    -- a font measures 0 until the game has loaded it
    tries = tries or 0
    if names and unmeasured and tries < 60 then
        C_Timer.After(0, function() if panel and panel:IsShown() then Layout(tries + 1) end end)
    end
end

local function BuildPanel()
    panel = CreateFrame("Frame", "XlibrisLauncherGrid", UIParent)
    panel:Hide()
    panel:SetFrameStrata("FULLSCREEN_DIALOG") -- over the addons' windows
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    T.Shadow(panel)
    T.Box(panel, 10, C.sidebar, C.border)
    panel.tiles = {}
    local listed
    for _, name in ipairs(UISpecialFrames) do listed = listed or name == "XlibrisLauncherGrid" end
    if not listed then tinsert(UISpecialFrames, "XlibrisLauncherGrid") end -- Escape closes it
    panel:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    panel:SetScript("OnHide", function(self)
        self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        button.Paint()
    end)
    -- a click anywhere else closes it; one on the icon is the icon's own business
    panel:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() and not button:IsMouseOver() then self:Hide() end
    end)
end

local function Close() if panel then panel:Hide() end end

local function Toggle()
    if panel and panel:IsShown() then return panel:Hide() end
    if not panel then BuildPanel() end
    Layout()
    panel:Show()
    button.Paint()
end

--------------------------------------------------------------------------------
-- The icon
--------------------------------------------------------------------------------
local function PlaceButton()
    local p = db.place or HOME
    button:ClearAllPoints()
    button:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    T.SnapToPixels(button)
end

local function BuildButton()
    local b = CreateFrame("Button", "XlibrisLauncher", UIParent)
    button = b
    b.builtPx = T.Px(b)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:SetMovable(true)
    b:RegisterForDrag("LeftButton")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    T.Shadow(b)
    T.Box(b, 8, C.sidebar, C.border)
    b.hover = T.Round(b, 7, C.hover, "BACKGROUND", 2)
    b.logo = b:CreateTexture(nil, "ARTWORK")
    b.logo:SetTexture(T.LOGO, nil, nil, "TRILINEAR")
    b.logo:SetPoint("CENTER")
    b.logo:SetVertexColor(T.RGBA(C.accent))
    function b.Paint() b.hover:SetShown(b.over or (panel ~= nil and panel:IsShown())) end
    b.Paint()
    b:SetScript("OnEnter", function() b.over = true; b.Paint() end)
    b:SetScript("OnLeave", function() b.over = false; b.Paint() end)
    b:SetScript("OnHide", function() b.over = false; Close() end)
    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then return Toggle() end
        Close()
        X.ToggleShelf()
    end)
    b:SetScript("OnDragStart", function(self)
        Close()
        self:StartMoving()
    end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SetUserPlaced(false) -- XlibrisDB remembers the place, not the client's layout file
        T.SnapToPixels(self)
        local point, _, relPoint, x, y = self:GetPoint(1)
        db.place = { point, relPoint, x, y }
    end)
end

local function Apply()
    if not L.Get("shown") then
        if button then button:Hide() end
        return
    end
    if not button then BuildButton() end
    local size = SIZES[L.Get("size")]
    button:SetSize(size[1], size[1])
    button.logo:SetSize(size[2], size[2])
    PlaceButton()
    button:Show()
    if panel and panel:IsShown() then Layout() end
end

function L.Set(key, value)
    if not Valid(key, value) then return end
    db.launcher[key] = value
    Apply()
end

-- Every option back to its default, and the icon back where it started.
function L.Reset()
    db.launcher, db.place = {}, nil
    Apply()
end

-- Borders are a whole pixel, worked out when a box is made: a new scale or resolution needs new boxes.
T.OnRescale(function()
    if not button then return end
    if math.abs(T.Px(button) - button.builtPx) > 1e-6 then
        button:Hide()
        T.Forget(button)
        if panel then T.Forget(panel) end
        button, panel = nil, nil
    end
    Apply()
end)

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, name)
    if event == "PLAYER_LOGIN" then return Apply() end
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    local saved = type(XlibrisDB) == "table" and XlibrisDB or {}
    if type(saved.launcher) ~= "table" then saved.launcher = {} end
    for key, v in pairs(saved.launcher) do
        if not Valid(key, v) then saved.launcher[key] = nil end
    end
    local p = saved.place
    if type(p) ~= "table" or type(p[1]) ~= "string" or type(p[2]) ~= "string" or type(p[3]) ~= "number"
        or type(p[4]) ~= "number" then
        saved.place = nil
    end
    XlibrisDB, db = saved, saved
end)
