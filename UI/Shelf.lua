-- Xlibris's own window: the Shelf (every module, what it does, Open, its switch), the launcher's settings and About. /xl.
local ADDON, X = ...
local T = X.Theme(ADDON)
local W = X.Widgets(T, "Xlibris")
local C = T.C
X.T, X.W = T, W

local PAD_L, PAD_R, INNER = 32, 34, 18
local ROW_H, ROW_TOP, ROW_BOTTOM = 66, 14, 13
local TEXT_X = INNER + 28 + 16
local PAGES = {
    { key = "shelf", name = "Shelf", icon = "Shelf" },
    { key = "launcher", name = "Launcher", icon = "Launcher" },
    { key = "about", name = "About", icon = "About" },
}
local HEADS = {
    shelf = { "Shelf", "Everything on it, and a switch for each." },
    launcher = { "Launcher", "Left-click the icon for the Shelf, right-click for your addons. Drag it anywhere." },
    about = { "About", "One look and one window for Xpariah's addons." },
}

-- Xlibris as an entry on the rail, shaped like a module.
local self_ = { key = ADDON, title = "Xlibris", logo = X.LogoOf(ADDON) }
function self_:Accent() return C.accent[1], C.accent[2], C.accent[3] end
function X.Self() return self_ end

local function Heading(parent, y, n, text)
    local num = T.Text(parent, "mono", 11, C.dim)
    num:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD_L, y)
    num:SetText(("%02d"):format(n))
    local fs = T.Text(parent, "caps", 11, C.quiet)
    fs:SetPoint("LEFT", num, "RIGHT", 10, 0)
    fs:SetText(text:upper())
    local rule = parent:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(T.RGBA(C.line))
    T.Hairline(rule)
    rule:SetPoint("LEFT", fs, "RIGHT", 10, 0)
    rule:SetPoint("RIGHT", parent, "RIGHT", -PAD_R, 0)
    return y - 26
end

--------------------------------------------------------------------------------
-- Shelf
--------------------------------------------------------------------------------
local Shelf = {}

local function Row(card, i, m, width, px)
    local row = CreateFrame("Frame", nil, card)
    row:SetSize(width, ROW_H)
    if i > 1 then W.RowRule(row, px) end
    row.module = m
    row.logo, row.Tint = X.Logo(row, T, m, 28)
    row.logo:SetPoint("LEFT", INNER, 0)
    row.name = T.Text(row, "semibold", 13.5, C.label)
    row.name:SetPoint("TOPLEFT", TEXT_X, -ROW_TOP)
    row.name:SetText(m.title)
    row.ver = T.Text(row, "mono", 10.5, C.dim)
    row.ver:SetPoint("BOTTOMLEFT", row.name, "BOTTOMRIGHT", 8, 1)
    row.ver:SetText(m.version and ("v" .. m.version) or "")
    row.notes = T.Text(row, "medium", 11.5, C.dim)
    row.notes:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
    row.notes:SetWidth(width - TEXT_X - 230)
    row.notes:SetWordWrap(true)
    row.notes:SetSpacing(2)
    row.toggle = CreateFrame("Button", nil, row)
    row.toggle:SetSize(34 + INNER, 40)
    row.toggle:SetPoint("RIGHT", -INNER, 0)
    row.switch = W.Switch(row.toggle)
    row.switch:SetPoint("RIGHT")
    row.toggle:SetScript("OnClick", function()
        m:SetEnabled(not m:Enabled())
        X.shelf:Rebuild()
    end)
    row.toggle:SetScript("OnEnter", function(b)
        W.Tip(b, (m:Enabled() and "Turn off" or "Turn on") .. " for every character. Takes effect when the UI reloads.")
    end)
    row.toggle:SetScript("OnLeave", W.HideTip)
    row.open = W.Button(row, "Open", { height = 28, minWidth = 64, tip = m.slash, onClick = function()
        m:Open()
        if not m.attached and X.shelf:IsShown() then X.shelf:Hide() end
    end })
    row.open:SetPoint("RIGHT", row.toggle, "LEFT", -8, 0)
    row.state = T.Text(row, "medium", 11.5, C.dim)
    row.state:SetPoint("RIGHT", row.toggle, "LEFT", -8, 0)

    function row:Refresh()
        local on, loaded, problem = m:Enabled(), m:Loaded(), m:Problem()
        self.switch:SetOn(on)
        if on then self.Tint(m:Accent()) else self.Tint(T.RGBA(C.disabled)) end
        self.name:SetTextColor(T.RGBA(on and C.label or C.quiet))
        self.notes:SetText(problem and ("Not running: " .. problem .. ".") or m.notes)
        self.notes:SetTextColor(T.RGBA(problem and C.low or C.dim))
        local pending = m:Pending()
        self.open:SetShown(loaded and on and m:CanOpen())
        self.state:SetText(pending and (on and "On after a reload" or "Off after a reload") or (not on and "Off") or "")
        self.state:SetTextColor(T.RGBA(pending and C.accent or C.dim))
    end
    function row:Measure()
        return math.max(ROW_H, math.ceil(ROW_TOP + self.name:GetStringHeight() + 4 + self.notes:GetStringHeight() + ROW_BOTTOM))
    end
    return row
end

function Shelf.Build(page, ctx)
    local scroll = W.Scroll(page)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    page.scroll = scroll
    local body = scroll.content
    body:SetWidth(ctx.width)
    local width = ctx.width - PAD_L - PAD_R
    page.top = Heading(body, -22, 1, "Modules")
    page.card = W.Card(body)
    page.card:SetPoint("TOPLEFT", body, "TOPLEFT", PAD_L, page.top)
    page.card:SetWidth(width)
    page.rows = {}
    for i, m in ipairs(X.Modules()) do page.rows[i] = Row(page.card, i, m, width, ctx.px) end
    page.empty = T.Text(page.card, "medium", 12.5, C.dim)
    page.empty:SetPoint("LEFT", INNER, 0)
    page.empty:SetText("Nothing on the shelf yet. Modules are separate addons that need Xlibris.")
    page.empty:SetShown(#page.rows == 0)
end

-- Rows grow to fit their notes. Text sizes are only right once the fonts have loaded, so this runs again a frame later.
function Shelf.Layout(page)
    local y = 0
    for _, row in ipairs(page.rows) do
        local h = row:Measure()
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", page.card, "TOPLEFT", 0, -y)
        row:SetHeight(h)
        y = y + h
    end
    page.card:SetHeight(math.max(y, ROW_H))
    page.scroll:SetContentHeight(-page.top + math.max(y, ROW_H) + 26)
end

function Shelf.Refresh(page)
    for _, row in ipairs(page.rows) do row:Refresh() end
    Shelf.Layout(page)
    C_Timer.After(0, function() Shelf.Layout(page) end)
end

--------------------------------------------------------------------------------
-- Launcher settings (the launcher itself is UI/Launcher.lua)
--------------------------------------------------------------------------------
local Launcher = {}
local SET_H, MOST = 60, 12

function Launcher.Build(page, ctx)
    local scroll = W.Scroll(page)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    local body = scroll.content
    body:SetWidth(ctx.width)
    local width = ctx.width - PAD_L - PAD_R
    page.rows = {}
    local y, card, n = -22, nil, 0

    local function Section(i, text)
        y = Heading(body, y, i, text)
        card, n = W.Card(body), 0
        card:SetPoint("TOPLEFT", PAD_L, y)
    end
    local function Close()
        card:SetSize(width, n * SET_H)
        y = y - n * SET_H - 26
    end
    local function Setting(key, name, desc)
        local row = CreateFrame("Button", nil, card)
        row:SetPoint("TOPLEFT", 0, -n * SET_H)
        row:SetSize(width, SET_H)
        n = n + 1
        if n > 1 then W.RowRule(row, ctx.px) end
        row.label = T.Text(row, "semibold", 13, C.label)
        row.label:SetPoint("TOPLEFT", INNER, -13)
        row.label:SetText(name)
        row.desc = T.Text(row, "medium", 11.5, C.dim)
        row.desc:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
        row.desc:SetText(desc)
        page.rows[key] = row
        return row
    end
    local function Toggle(key, name, desc)
        local row = Setting(key, name, desc)
        row.switch = W.Switch(row)
        row.switch:SetPoint("RIGHT", -INNER, 0)
        row:SetScript("OnClick", function()
            X.Launcher.Set(key, not X.Launcher.Get(key))
            X.shelf:Rebuild()
        end)
        row:SetScript("OnEnter", function(self) self.label:SetTextColor(T.RGBA(C.text)) end)
        row:SetScript("OnLeave", function(self) self.label:SetTextColor(T.RGBA(C.label)) end)
        function row:Refresh() self.switch:SetOn(X.Launcher.Get(key)) end
    end
    local function Pick(key, name, desc, options, get, set)
        local row = Setting(key, name, desc)
        row.seg = W.Segmented(row, options, get or function() return X.Launcher.Get(key) end, function(v)
            if set then set(v) else X.Launcher.Set(key, v) end
            X.shelf:Rebuild()
        end)
        row.seg:SetPoint("RIGHT", -INNER, 0)
        function row:Refresh() self.seg:Refresh() end
        return row
    end

    Section(1, "Icon")
    Toggle("shown", "Show the icon", "It floats on its own. /xl works either way.")
    Pick("size", "Size", "The icon, and the logos that pop out of it.",
        { { "small", "Small" }, { "medium", "Medium" }, { "large", "Large" } })
    Close()
    Section(2, "Your addons")
    Pick("side", "Opens to the", "Swaps sides when it won't fit on the screen.", { { "left", "Left" }, { "right", "Right" } })
    Pick("by", "Set the number of", "The other one follows from how many addons you have.",
        { { "rows", "Rows" }, { "columns", "Columns" } })
    local counts = {}
    for i = 1, math.max(1, math.min(#X.Modules(), MOST)) do counts[i] = { i, tostring(i) } end
    local count = Pick("count", "Rows", "", counts,
        function() return math.min(X.Launcher.Get(X.Launcher.Get("by")), #counts) end,
        function(v) X.Launcher.Set(X.Launcher.Get("by"), v) end)
    function count:Refresh()
        local rows = X.Launcher.Get("by") == "rows"
        self.label:SetText(rows and "Rows" or "Columns")
        self.desc:SetText(rows and "How many logos down." or "How many logos across.")
        self.seg:Refresh()
    end
    Toggle("names", "Names", "Under each logo, or beside it in a single column.")
    Close()
    scroll:SetContentHeight(-y)
end

function Launcher.Refresh(page)
    for _, row in pairs(page.rows) do row:Refresh() end
end

--------------------------------------------------------------------------------
-- About
--------------------------------------------------------------------------------
local About = {}

function About.Build(page, ctx)
    local scroll = W.Scroll(page)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    local body = scroll.content
    body:SetWidth(ctx.width)
    local width = ctx.width - PAD_L - PAD_R
    local y = Heading(body, -22, 1, "What it does")
    local fs = T.Text(body, "medium", 13, C.quiet)
    fs:SetPoint("TOPLEFT", PAD_L, y)
    fs:SetWidth(math.min(width, 620))
    fs:SetWordWrap(true)
    fs:SetSpacing(4)
    fs:SetText("Xlibris holds the parts Xpariah's addons share: the fonts, the look and the window they open in. "
        .. "The strip of logos beside a window jumps between them. " .. T.Code(C.label)
        .. "Each addon keeps its own settings and its own commands.|r")
    y = y - 84
    y = Heading(body, y, 2, "Commands")
    local entries = { { "/xl", "Opens the Shelf. /xlibris works too." } }
    for _, m in ipairs(X.Modules()) do
        if m.slash then entries[#entries + 1] = { m.slash, "Opens " .. m.title .. "." } end
    end
    local card = W.Card(body)
    card:SetPoint("TOPLEFT", PAD_L, y)
    card:SetSize(width, #entries * 44)
    for i, e in ipairs(entries) do
        local row = CreateFrame("Frame", nil, card)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 44)
        row:SetSize(width, 44)
        if i > 1 then W.RowRule(row, ctx.px) end
        local k = T.Text(row, "mono", 12, C.text)
        k:SetPoint("LEFT", INNER, 0)
        k:SetText(e[1])
        local v = T.Text(row, "medium", 13, C.quiet)
        v:SetPoint("LEFT", INNER + 150, 0)
        v:SetText(e[2])
    end
    scroll:SetContentHeight(-y + #entries * 44 + 26)
end
function About.Refresh() end

--------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------
local BUILDERS = { shelf = Shelf, launcher = Launcher, about = About }

local win = W.Window({
    global = "XlibrisWindow", width = 1000, height = 640,
    group = "XLIBRIS", slash = "/xl", version = X.version, brandVersion = true, pages = PAGES,
    reopen = function(page) X.OpenShelf(page) end,
    build = function(O, ctx)
        for _, pg in ipairs(PAGES) do BUILDERS[pg.key].Build(O.pages[pg.key], ctx) end
        O.reload = W.Button(O.foot, "Reload UI", { style = "primary", height = 28, onClick = function() ReloadUI() end })
        O.reload:SetPoint("RIGHT", -28, 0)
        W.Confirm(O.resetPage, "Reset page", "Sure? Reset", function()
            X.Launcher.Reset()
            O:Rebuild()
        end)
        O.resetPage:HookScript("OnEnter", function(self)
            W.Tip(self, "Every launcher setting back to its default, and the icon back where it started.")
        end)
        function O:Rebuild()
            if not self:IsShown() then return end
            local index = self:Paint(self.page)
            local head = HEADS[self.page]
            self.eyebrow:SetText(("%s%02d|r · Xlibris"):format(T.Code(C.accent), index))
            self.title:SetText(head[1])
            self.subtitle:SetText(head[2])
            local on, pending = 0, 0
            for _, m in ipairs(X.Modules()) do
                if m:Enabled() then on = on + 1 end
                if m:Pending() then pending = pending + 1 end
            end
            self.nav[1].count:SetText(("%d / %d"):format(on, #X.Modules()))
            local settings = self.page == "launcher" -- Reset page sits where Reload UI does
            self.resetPage:SetShown(settings)
            self.reload:SetShown(pending > 0 and not settings)
            self.hint:SetText(settings and "Changes apply at once." or pending > 0 and "Reload the UI to finish the change." or "Xlibris · MIT")
            BUILDERS[self.page].Refresh(self.pages[self.page])
        end
        function O:Open(key)
            self.page = BUILDERS[key] and key or "shelf"
            self.resetPage:Disarm()
            self:Rebuild()
        end
        O:SetScript("OnShow", function(self) T.Repixel(self) end)
        X.shelf = O
    end,
})

function X.OpenShelf(page)
    local O = win:Get()
    O:Show()
    O:Raise()
    T.SnapToPixels(O)
    O:Open(page or O.page)
end

function X.ToggleShelf()
    if win.frame and win.frame:IsShown() then win.frame:Hide() else X.OpenShelf() end
end
