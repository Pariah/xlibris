-- The widgets every module shares, Ledger style. The accent only marks focus, the current choice and the main action.
--   local W = Xlibris.Widgets(T, "Scrubline")    a kit in that theme's colours; add the module's own widgets to it
--   W.Button(parent, text, o)              o: width, minWidth, height, style ("default" | "ghost" | "primary"), onClick,
--                                          tip; :SetText, :SetActive(bool); .alt (invisible) widens it
--   W.Switch(parent)                       bone pill switch; :SetOn(bool)
--   W.Segmented(parent, options, get, set) pill group; options { {key, text} }; :Refresh()
--   W.Scroll(parent, step)                 scroll frame; .content is the child to fill, :SetContentHeight(h)
--   W.Confirm(button, label, armed, fn, needed)
--                                          the first click arms ("Sure?"), a second within 4 s acts; when needed()
--                                          says no, one click acts. :Disarm() takes the question back
--   W.Card(parent), W.RowRule(row, px)     rounded box; a one-pixel rule along a row's top
--   W.Brand(frame, w, h, logoX, size, ver) sidebar brand block
--   W.Tip(owner, text | function(tooltip)), W.HideTip()
--   W.Window(spec)                         the window frame (Kit/Window.lua)
local _, X = ...

function X.Widgets(T, title)
    local C = T.C
    local W = {}

    function W.Tip(owner, text, anchor)
        if not text then return end
        GameTooltip:SetOwner(owner, anchor or "ANCHOR_TOP")
        if type(text) == "function" then text(GameTooltip) else GameTooltip:SetText(text, 1, 1, 1, 1, true) end
        GameTooltip:Show()
    end
    function W.HideTip() GameTooltip:Hide() end

    --------------------------------------------------------------------------------
    -- Buttons
    --------------------------------------------------------------------------------
    function W.Button(parent, text, o)
        o = o or {}
        local style = o.style or "default"
        local rest = style == "ghost" and C.quiet or C.text
        local b = CreateFrame("Button", nil, parent)
        b:SetHeight(o.height or 30)
        b.label = T.Text(b, style == "ghost" and "semibold" or "bold", 12.5, rest)
        b.label:SetText(text or "")
        b.label:SetPoint("CENTER")
        -- an invisible twin of the label: the button is as wide as the wider of the two (W.Confirm keeps its other text
        -- there, so arming it moves nothing)
        b.alt = T.Text(b, style == "ghost" and "semibold" or "bold", 12.5, rest)
        b.alt:SetAlpha(0)
        b.alt:SetPoint("CENTER")
        b.alt:SetText("")
        -- A font measures 0 until the game has loaded it, and a button made on a page that's already open gets no OnShow
        -- to measure again: ask again on the next frames until there is a width.
        local retry, tries = false, 0
        local function Fit()
            if o.width then return end
            local w = b.label:GetStringWidth()
            b:SetWidth(math.max(math.ceil(math.max(w, b.alt:GetStringWidth()) + 26), o.minWidth or 0))
            if w < 1 and (b.label:GetText() or "") ~= "" and not retry and tries < 60 then
                retry, tries = true, tries + 1
                C_Timer.After(0, function() retry = false; Fit() end)
            end
        end
        if o.width then b:SetWidth(o.width) end
        Fit()
        b:HookScript("OnShow", function() Fit(); C_Timer.After(0, Fit) end)
        local box, wash
        if style == "ghost" then
            box = T.Box(b, 6, C.window, C.border)
            wash = T.Round(b, 5, C.hover, "BORDER")
            wash:SetShown(false)
        elseif style == "primary" then
            box = T.Box(b, 6, C.accentSoft, C.accentLine)
        else
            box = T.Box(b, 6, C.control, C.border)
        end
        local function Paint(hover)
            if wash then
                wash:SetShown(hover)
            elseif style == "primary" then
                box:SetFill(hover and { C.accent[1], C.accent[2], C.accent[3], 0.18 } or C.accentSoft)
            else
                box:SetFill(hover and C.controlHover or C.control)
            end
            if style == "primary" then
                box:SetBorder(hover and C.accent or C.accentLine)
            else
                box:SetBorder(hover and C.borderHover or C.border)
            end
            b.label:SetTextColor(T.RGBA(hover and C.text or rest))
        end
        function b:SetText(t) self.label:SetText(t or ""); Fit() end
        function b:SetActive(on)
            self.active = on and true or false
            self:SetAlpha(on and 1 or 0.4)
            if not on then Paint(false) end
        end
        b.active = true
        b:SetScript("OnEnter", function(self)
            if self.active then Paint(true) end
            W.Tip(self, o.tip)
        end)
        b:SetScript("OnLeave", function()
            Paint(false)
            W.HideTip()
        end)
        b:SetScript("OnClick", function(self, button)
            if self.active and o.onClick then o.onClick(self, button) end
        end)
        return b
    end

    -- Swaps a button's click for one that asks twice. The button is as wide as the wider of its two texts, so arming it
    -- moves nothing.
    function W.Confirm(button, label, armed, fn, needed)
        -- the invisible twin always holds the text not showing
        local function Show(self, on)
            self.alt:SetText(on and label or armed)
            self:SetText(on and armed or label)
        end
        Show(button, false)
        local asked = 0
        function button:Disarm()
            if self.armed then
                self.armed = nil
                Show(self, false)
            end
        end
        button:SetScript("OnClick", function(self)
            if not self.active then return end
            if self.armed or (needed and not needed()) then
                self:Disarm()
                fn()
            else
                self.armed = true
                Show(self, true)
                asked = asked + 1
                local mine = asked
                C_Timer.After(4, function() if asked == mine then self:Disarm() end end)
            end
        end)
    end

    --------------------------------------------------------------------------------
    -- Switch: bone when on, dark track with a dim knob when off.
    --------------------------------------------------------------------------------
    function W.Switch(parent)
        local sw = CreateFrame("Frame", nil, parent)
        sw:SetSize(34, 18)
        sw.track = T.Round(sw, 9, C.toggleOff, "ARTWORK")
        sw.knob = sw:CreateTexture(nil, "OVERLAY")
        sw.knob:SetTexture(T.CIRCLE, nil, nil, "TRILINEAR")
        sw.knob:SetSize(12, 12)
        function sw:SetOn(on)
            self.on = on and true or false
            self.knob:ClearAllPoints()
            self.knob:SetPoint("LEFT", self, "LEFT", on and 19 or 3, 0)
            self.track:SetColor(T.RGBA(on and C.bone or C.toggleOff))
            self.knob:SetVertexColor(T.RGBA(on and C.window or C.dim))
        end
        sw:SetOn(false)
        return sw
    end

    --------------------------------------------------------------------------------
    -- Segmented pills. Pills size to their labels; fonts measure ~0 before they load, so measure again on show, on
    -- refresh and a frame later.
    --------------------------------------------------------------------------------
    function W.Segmented(parent, options, get, set)
        local f = CreateFrame("Frame", nil, parent)
        f:SetHeight(30)
        T.Box(f, 7, C.field, C.border)
        f.buttons = {}
        for i, opt in ipairs(options) do
            local b = CreateFrame("Button", nil, f)
            b.key = opt[1]
            b.edge = T.Box(b, 5, C.accentSoft, C.accentLine, "BACKGROUND", 2)
            b.text = T.Text(b, "semibold", 12, C.quiet)
            b.text:SetPoint("CENTER")
            b.text:SetText(opt[2])
            b:SetScript("OnClick", function(self) set(self.key); f:Refresh() end)
            b:SetScript("OnEnter", function(self) if self.key ~= get() then self.text:SetTextColor(T.RGBA(C.text)) end end)
            b:SetScript("OnLeave", function(self) if self.key ~= get() then self.text:SetTextColor(T.RGBA(C.quiet)) end end)
            f.buttons[i] = b
        end
        local function Layout()
            local x = 3
            for _, b in ipairs(f.buttons) do
                b:SetSize(math.max(math.ceil(b.text:GetStringWidth()) + 24, f.minPill or 44), 24)
                b:ClearAllPoints()
                b:SetPoint("LEFT", f, "LEFT", x, 0)
                x = x + b:GetWidth() + 2
            end
            f:SetWidth(x + 1)
        end
        Layout()
        f:HookScript("OnShow", function() Layout(); C_Timer.After(0, Layout) end)
        function f:Refresh()
            Layout()
            C_Timer.After(0, Layout)
            local cur = get()
            for _, b in ipairs(self.buttons) do
                local on = b.key == cur
                b.edge:SetShown(on)
                b.text:SetTextColor(T.RGBA(on and C.text or C.quiet))
            end
        end
        f:Refresh()
        return f
    end

    --------------------------------------------------------------------------------
    -- Scroll area with a thin thumb. The wheel moves 120 units a notch (step).
    --------------------------------------------------------------------------------
    function W.Scroll(parent, step)
        local sf = CreateFrame("ScrollFrame", nil, parent)
        local content = CreateFrame("Frame", nil, sf)
        content:SetSize(1, 1)
        sf:SetScrollChild(content)
        sf.content = content
        local bar = CreateFrame("Frame", nil, sf)
        bar:SetPoint("TOPRIGHT", -3, -3)
        bar:SetPoint("BOTTOMRIGHT", -3, 3)
        bar:SetWidth(4)
        local thumbFrame = CreateFrame("Frame", nil, bar)
        thumbFrame:SetWidth(4)
        local shape = T.Round(thumbFrame, 2, C.track, "OVERLAY")
        sf.contentHeight = 0
        local function Layout()
            local h, view = sf.contentHeight, sf:GetHeight()
            content:SetWidth(sf:GetWidth())
            local range = math.max(0, h - view)
            if sf:GetVerticalScroll() > range then sf:SetVerticalScroll(range) end
            local show = range > 0 and view > 0
            shape:SetShown(show)
            thumbFrame:SetShown(show)
            if show then
                local th = math.max(24, view * view / h)
                local pos = (view - 6 - th) * (sf:GetVerticalScroll() / range)
                thumbFrame:SetHeight(th)
                thumbFrame:ClearAllPoints()
                thumbFrame:SetPoint("TOP", bar, "TOP", 0, -pos)
            end
        end
        function sf:SetContentHeight(h)
            self.contentHeight = h
            content:SetHeight(math.max(h, 1))
            Layout()
        end
        sf:EnableMouseWheel(true)
        sf:SetScript("OnMouseWheel", function(self, delta)
            local range = math.max(0, self.contentHeight - self:GetHeight())
            self:SetVerticalScroll(math.min(range, math.max(0, self:GetVerticalScroll() - delta * (step or 120))))
            Layout()
        end)
        sf:SetScript("OnSizeChanged", Layout)
        return sf
    end

    --------------------------------------------------------------------------------
    -- Page furniture
    --------------------------------------------------------------------------------
    function W.Card(parent)
        local card = CreateFrame("Frame", nil, parent)
        T.Box(card, 8, C.card, C.cardBorder)
        return card
    end

    -- A one-pixel row rule inside a card, between its side borders.
    function W.RowRule(row, px)
        local t = row:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(T.RGBA(C.rowLine))
        T.Hairline(t)
        t:SetPoint("TOPLEFT", px, 0)
        t:SetPoint("TOPRIGHT", -px, 0)
        return t
    end

    --------------------------------------------------------------------------------
    -- Brand block: double accent margin, hairlines from 30% across, the ghost logo in the corner, logo + word.
    --------------------------------------------------------------------------------
    function W.Brand(frame, width, h, logoX, wordSize, version)
        for _, x in ipairs({ 12, 14 }) do
            local t = frame:CreateTexture(nil, "BORDER")
            t:SetColorTexture(T.RGBA(C.accent, 0.30))
            T.Hairline(t, true)
            t:SetPoint("TOPLEFT", x, 0)
            t:SetPoint("BOTTOMLEFT", x, 0)
        end
        for _, y in ipairs({ 20, 41, 62, 83 }) do
            local t = frame:CreateTexture(nil, "BORDER")
            T.Hairline(t)
            t:SetColorTexture(1, 1, 1, 1)
            t:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.035))
            t:SetPoint("TOPLEFT", frame, "TOPLEFT", width * 0.3, -y)
            t:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -y)
        end
        local ghost = frame:CreateTexture(nil, "BORDER")
        ghost:SetTexture(T.LOGO_BIG, nil, nil, "TRILINEAR")
        ghost:SetSize(h * 1.1, h * 1.1)
        ghost:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 18, 14)
        ghost:SetVertexColor(T.RGBA(C.accent, 0.07))
        local logo = frame:CreateTexture(nil, "ARTWORK")
        logo:SetTexture(T.LOGO, nil, nil, "TRILINEAR")
        logo:SetSize(26, 26)
        logo:SetPoint("LEFT", frame, "LEFT", logoX, 0)
        logo:SetVertexColor(T.RGBA(C.accent))
        local word = T.Text(frame, "heavy", wordSize or 18, C.text)
        word:SetPoint("LEFT", logo, "RIGHT", 10, 0)
        word:SetText(title)
        local ver = T.Text(frame, "mono", 10, C.dim)
        ver:SetPoint("BOTTOMLEFT", word, "BOTTOMRIGHT", 8, 2)
        ver:SetText(version or "")
        return logo, word
    end

    X.AddWindow(T, W, title)
    return W
end
