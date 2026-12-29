-- The window frame every module shares: sidebar (brand, page nav, version + slash command), ruled header (eyebrow,
-- title, subtitle, close), page body, footer (hint left, "Reset page" right).
--   local win = W.Window{
--       global = "ScrublineOptions", width = 1120, height = 640,
--       group = "SCRUBLINE", slash = "/scrub", version = "0.1.0", brandVersion = true (also beside the name),
--       pages = { { key, name, icon }, ... },
--       build = function(O, ctx) end,   fill O.pages[key]; set O's OnShow / OnHide here. ctx = { width, height, px }
--       reopen = function(page) end,    open the window again on this page (after a new UI scale or resolution)
--   }
--   local O, new = win:Get()            the window, built (again) if it isn't there or was built for another pixel size
-- On O: .nav[i] (.bg .icon .text .count), .pages[key], .body, .eyebrow, .title, .subtitle, .hint, .resetPage, .status,
-- .version, .shadow, .page (the open page's key; kept through a rebuild).
--   O:Paint(key) -> index               marks the page in the nav and shows it
local _, X = ...

local SIDE_W, HEAD_H, FOOT_H = 210, 96, 52
X.SIDE_W, X.HEAD_H, X.FOOT_H = SIDE_W, HEAD_H, FOOT_H

-- Shrink to fit small screens, rail included (never grow past 1).
function X.FitScale(width, height)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    if not (sw and sh and sw > 0 and sh > 0) then return 1 end
    local fit = math.min(1, (sw - 40) / (width + X.RAIL_W), (sh - 40) / height)
    return fit > 0 and fit or 1
end

-- Built for another scale or pixel size than it would get now.
function X.Stale(frame, scale, T)
    return math.abs(frame:GetScale() - scale) > 1e-4 or math.abs(T.Px(frame) - frame.builtPx) > 1e-6
end

function X.AddWindow(T, W, title)
    local C = T.C

    local function Build(spec, scale)
        local w, h = spec.width, spec.height
        local O = CreateFrame("Frame", spec.global, UIParent)
        O:SetScale(scale) -- first: every border, inset and hairline below is worked out in whole pixels of it
        local px = T.Px(O)
        O.builtPx = px
        O:SetSize(w, h)
        O:SetPoint("CENTER", X.RAIL_W / 2, 0) -- the window and its rail, centred as one
        O:SetFrameStrata("DIALOG")
        O:SetToplevel(true)
        O:SetClampedToScreen(true)
        O:EnableMouse(true)
        O:SetMovable(true)
        O:RegisterForDrag("LeftButton")
        O:SetScript("OnDragStart", O.StartMoving)
        O:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            T.SnapToPixels(self)
        end)
        local listed
        for _, name in ipairs(UISpecialFrames) do listed = listed or name == spec.global end
        if not listed then tinsert(UISpecialFrames, spec.global) end
        O.shadow = T.Shadow(O)
        T.Box(O, 10, C.window, C.border)

        -- A rule along a sidebar pane's edge that stops one pixel short of the sidebar's right rule (no pixel drawn
        -- twice where they meet).
        local function SideRule(pane, edge)
            local t = pane:CreateTexture(nil, "BORDER")
            t:SetColorTexture(T.RGBA(C.line))
            T.Hairline(t)
            t:SetPoint(edge .. "LEFT")
            t:SetPoint(edge .. "RIGHT", -px, 0)
        end

        -- Panes sit inside the window's one-pixel border.
        local side = CreateFrame("Frame", nil, O)
        side:SetPoint("TOPLEFT", px, -px)
        side:SetPoint("BOTTOMLEFT", px, px)
        side:SetWidth(SIDE_W)
        T.Fill(side, C.sidebar)
        T.Line(side, "RIGHT", C.line)
        local brand = CreateFrame("Frame", nil, side)
        brand:SetPoint("TOPLEFT")
        brand:SetPoint("TOPRIGHT")
        brand:SetHeight(HEAD_H)
        brand:SetClipsChildren(true)
        SideRule(brand, "BOTTOM") -- the header draws its own in the same pixel row
        local version = spec.version and ("v" .. spec.version) or ""
        W.Brand(brand, SIDE_W, HEAD_H, 26, 18, spec.brandVersion and version or nil)
        local group = T.Text(side, "caps", 9.5, C.dim)
        group:SetPoint("TOPLEFT", 24, -(HEAD_H + 22))
        group:SetText(spec.group)
        O.nav = {}
        for i, pg in ipairs(spec.pages) do
            local b = CreateFrame("Button", nil, side)
            b:SetSize(SIDE_W - 24, 34)
            b:SetPoint("TOPLEFT", 12, -(HEAD_H + 40 + (i - 1) * 36))
            b.bg = T.Round(b, 6, C.accentSoft)
            b.hover = T.Round(b, 6, C.hover, "BACKGROUND", 2)
            b.hover:SetShown(false)
            b.icon = T.Icon(b, pg.icon, 16, C.dim)
            b.icon:SetPoint("LEFT", 12, 0)
            b.text = T.Text(b, "semibold", 13, C.quiet)
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 12, 0)
            b.text:SetText(pg.name)
            b.count = T.Text(b, "mono", 10.5, C.dim)
            b.count:SetPoint("RIGHT", -12, 0)
            b.count:SetJustifyH("RIGHT")
            b.count:SetText("")
            b.key = pg.key
            b:SetScript("OnClick", function() O:Open(pg.key) end)
            b:SetScript("OnEnter", function(self) if O.page ~= self.key then self.hover:SetShown(true) end end)
            b:SetScript("OnLeave", function(self) self.hover:SetShown(false) end)
            O.nav[i] = b
        end
        local sfoot = CreateFrame("Frame", nil, side)
        sfoot:SetPoint("BOTTOMLEFT")
        sfoot:SetPoint("BOTTOMRIGHT")
        sfoot:SetHeight(FOOT_H)
        SideRule(sfoot, "TOP")
        O.version = T.Text(sfoot, "mono", 11, C.dim)
        O.version:SetPoint("LEFT", 18, 0)
        O.version:SetText(version)
        O.status = T.Text(sfoot, "mono", 11, C.dim)
        O.status:SetPoint("RIGHT", -18, 0)
        O.status:SetJustifyH("RIGHT")
        O.status:SetText(spec.slash or "")

        -- Header: ruled paper with a double accent margin
        local head = CreateFrame("Frame", nil, O)
        head:SetPoint("TOPLEFT", side, "TOPRIGHT", 0, 0)
        head:SetPoint("TOPRIGHT", -px, -px)
        head:SetHeight(HEAD_H)
        head:SetClipsChildren(true)
        T.Fill(head, C.header)
        T.Line(head, "BOTTOM", C.line)
        for _, x in ipairs({ 14, 16 }) do
            local t = head:CreateTexture(nil, "BORDER")
            t:SetColorTexture(T.RGBA(C.accent, 0.30))
            T.Hairline(t, true)
            t:SetPoint("TOPLEFT", x, 0)
            t:SetPoint("BOTTOMLEFT", x, 0)
        end
        for _, y in ipairs({ 21, 43, 65, 87 }) do
            local t = head:CreateTexture(nil, "BORDER")
            t:SetColorTexture(1, 1, 1, 0.035)
            T.Hairline(t)
            t:SetPoint("TOPLEFT", 30, -y)
            t:SetPoint("TOPRIGHT", 0, -y)
        end
        O.eyebrow = T.Text(head, "mono", 10.5, C.dim)
        O.eyebrow:SetPoint("TOPLEFT", 34, -18)
        O.title = T.Text(head, "heavy", 22, C.text)
        O.title:SetPoint("TOPLEFT", O.eyebrow, "BOTTOMLEFT", 0, -6)
        O.subtitle = T.Text(head, "medium", 12.5, C.quiet)
        O.subtitle:SetPoint("TOPLEFT", O.title, "BOTTOMLEFT", 0, -5)
        local close = CreateFrame("Button", nil, head)
        close:SetSize(26, 26)
        close:SetPoint("TOPRIGHT", -12, -10)
        close.icon = T.Icon(close, "Close", 16, C.quiet, nil, true)
        close.icon:SetPoint("CENTER")
        close:SetScript("OnClick", function() O:Hide() end)
        close:SetScript("OnEnter", function(self) self.icon:SetVertexColor(T.RGBA(C.accent)) end)
        close:SetScript("OnLeave", function(self) self.icon:SetVertexColor(T.RGBA(C.quiet)) end)

        -- Footer
        local foot = CreateFrame("Frame", nil, O)
        foot:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT", 0, 0)
        foot:SetPoint("BOTTOMRIGHT", -px, px)
        foot:SetHeight(FOOT_H)
        T.Fill(foot, C.header)
        T.Line(foot, "TOP", C.line)
        O.foot = foot
        O.hint = T.Text(foot, "medium", 12, C.dim)
        O.hint:SetPoint("LEFT", 28, 0)
        O.resetPage = W.Button(foot, "Reset page", { style = "ghost", height = 28 })
        O.resetPage:SetPoint("RIGHT", -28, 0)
        O.resetPage:Hide()

        -- Pages
        local ctx = { width = w - SIDE_W - 2 * px, height = h - HEAD_H - FOOT_H - 2 * px, px = px }
        O.body = CreateFrame("Frame", nil, O)
        O.body:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
        O.body:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT")
        O.pages = {}
        for _, pg in ipairs(spec.pages) do
            local f = CreateFrame("Frame", nil, O.body)
            f:SetAllPoints()
            f:SetSize(ctx.width, ctx.height)
            f:SetClipsChildren(true)
            f:Hide()
            O.pages[pg.key] = f
        end

        function O:Paint(key)
            local index
            for i, pg in ipairs(spec.pages) do
                local on = pg.key == key
                if on then index = i end
                local b = self.nav[i]
                b.bg:SetShown(on)
                b.text:SetTextColor(T.RGBA(on and C.text or C.quiet))
                b.icon:SetVertexColor(T.RGBA(on and C.accent or C.dim))
                self.pages[pg.key]:SetShown(on)
            end
            return index
        end

        O:Hide() -- before the scripts are set: nothing runs until it is opened
        spec.build(O, ctx)
        X.Attach(T.addon, O, T)
        return O
    end

    function W.Window(spec)
        local win = {}
        function win:Get()
            local scale = X.FitScale(spec.width, spec.height)
            local O, page = self.frame, nil
            if O and X.Stale(O, scale, T) then
                page = O.page
                O:Hide()
                T.Forget(O)
                O = nil
            end
            local new = O == nil
            if new then
                O = Build(spec, scale)
                O.page = page
                self.frame = O
            end
            return O, new
        end
        T.OnRescale(function()
            local O = win.frame
            if O and O:IsShown() then spec.reopen(O.page) end
        end)
        return win
    end
    W.title = title
end
