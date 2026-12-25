-- ShadyDealer: the look. ShadyDealer draws its own window and widgets in the
-- style of EllesmereUI's options panel (same palette, layout and controls).
-- It is not part of EllesmereUI. If EllesmereUI is installed, ShadyDealer only
-- reads its accent color and font file so the two match.
local _, SD = ...

local Style = {}
SD.Style = Style

-- EllesmereUI's palette
Style.BG       = { 0.069, 0.058, 0.047 }  -- panel background (#120F0C)
Style.ROW_ODD  = 0.10                      -- black row stripes
Style.ROW_EVEN = 0.20
Style.TEXT_DIM = 0.53
Style.TEXT_SECTION = 0.41
Style.BTN_BG   = { 0.089, 0.080, 0.072 }
Style.DD_BG    = { 0.103, 0.095, 0.088 }
Style.DEFAULT_ACCENT = { 220 / 255, 167 / 255, 127 / 255 } -- soft bronze, EUI's WoW Forever default
Style.CONTENT_PAD = 18

-- Read-only look at EllesmereUI, if it is installed.
local function EUI() return _G.EllesmereUI end

function Style.Accent()
    local E = EUI()
    if E and E.GetAccentColor then
        local ok, r, g, b = pcall(E.GetAccentColor)
        if ok and r then return r, g, b end
    end
    local a = Style.DEFAULT_ACCENT
    return a[1], a[2], a[3]
end

local accentWatchers = {}
-- fn(r, g, b) runs now, and again whenever the accent color may have changed.
function Style.OnAccent(fn)
    accentWatchers[#accentWatchers + 1] = fn
    fn(Style.Accent())
end

function Style.RepaintAccent()
    local r, g, b = Style.Accent()
    for _, fn in ipairs(accentWatchers) do pcall(fn, r, g, b) end
end

function Style.Init()
    -- Pick up a changed EllesmereUI accent each time our window opens.
end

local EUI_FONT = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\EUI Highway.ttf"

function Style.FontPath()
    local E = EUI()
    if E and E.GetFontPath then
        local ok, path = pcall(E.GetFontPath)
        if ok and path then return path end
    end
    if E then return EUI_FONT end
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

function Style.Font(fs, size, outline)
    fs:SetFont(Style.FontPath(), size, outline or "")
    if not fs:GetFont() then
        fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, outline or "")
    end
    if not outline then
        fs:SetShadowColor(0, 0, 0, 0.8)
        fs:SetShadowOffset(1, -1)
    end
    return fs
end

function Style.Text(parent, size, layer, outline)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    Style.Font(fs, size or 13, outline)
    fs:SetTextColor(1, 1, 1, 1)
    return fs
end

-- 1-pixel border. Returns a setter: setColor(r, g, b, a).
function Style.Border(frame, r, g, b, a)
    local edges = {}
    local function edge(p1, p2, w, h)
        local t = frame:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetColorTexture(r, g, b, a)
        t:SetPoint(p1); t:SetPoint(p2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
        edges[#edges + 1] = t
    end
    edge("TOPLEFT", "TOPRIGHT", nil, 1)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    edge("TOPLEFT", "BOTTOMLEFT", 1)
    edge("TOPRIGHT", "BOTTOMRIGHT", 1)
    return function(nr, ng, nb, na) for _, t in ipairs(edges) do t:SetColorTexture(nr, ng, nb, na) end end
end

-- Dark surface with a faint white edge.
function Style.Panel(frame, alpha)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(Style.BG[1], Style.BG[2], Style.BG[3], alpha or 0.92)
    frame.sdBg = bg
    frame.sdBorder = Style.Border(frame, 1, 1, 1, 0.08)
    return frame
end

-- Button: dark fill, faint border, accent border on hover.
function Style.Button(btn, text, size, onClick)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(Style.BTN_BG[1], Style.BTN_BG[2], Style.BTN_BG[3], 0.6)
    local setBorder = Style.Border(btn, 1, 1, 1, 0.3)
    local label = Style.Text(btn, size or 13)
    label:SetPoint("LEFT", 8, 0); label:SetPoint("RIGHT", -8, 0)
    label:SetText(text)
    label:SetTextColor(1, 1, 1, 0.85)
    label:SetWordWrap(false)
    btn.sdLabel = label
    btn:SetScript("OnEnter", function()
        local r, g, b = Style.Accent()
        setBorder(r, g, b, 0.9); label:SetTextColor(1, 1, 1, 1)
        bg:SetColorTexture(Style.BTN_BG[1], Style.BTN_BG[2], Style.BTN_BG[3], 0.9)
    end)
    btn:SetScript("OnLeave", function()
        setBorder(1, 1, 1, 0.3); label:SetTextColor(1, 1, 1, 0.85)
        bg:SetColorTexture(Style.BTN_BG[1], Style.BTN_BG[2], Style.BTN_BG[3], 0.6)
    end)
    -- no click of ours: leave the button's own alone (replacing a secure button's breaks it)
    if onClick then btn:SetScript("OnClick", function(self, button) onClick(self, button) end) end
    return btn
end

function Style.Tooltip(owner, title, lines)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local r, g, b = Style.Accent()
    GameTooltip:SetText(title, r, g, b)
    for _, line in ipairs(lines or {}) do
        if type(line) == "table" then
            GameTooltip:AddDoubleLine(line[1], line[2], 1, 1, 1, 1, 1, 1)
        else
            GameTooltip:AddLine(line, 1, 1, 1, true)
        end
    end
    GameTooltip:Show()
end

function Style.EscapeClose(frame)
    tinsert(UISpecialFrames, frame:GetName())
end

-- Confirm popup in the same style: title, message, accent confirm button.
local popup
function Style.Confirm(title, message, confirmText, onConfirm)
    if not popup then
        popup = CreateFrame("Frame", "ShadyDealerConfirm", UIParent)
        popup:SetSize(420, 170)
        popup:SetPoint("CENTER", 0, 120)
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:EnableMouse(true)
        Style.Panel(popup, 0.98)
        Style.EscapeClose(popup)
        popup.title = Style.Text(popup, 16)
        popup.title:SetPoint("TOP", 0, -20)
        popup.msg = Style.Text(popup, 13)
        popup.msg:SetPoint("TOPLEFT", 24, -52); popup.msg:SetPoint("TOPRIGHT", -24, -52)
        popup.msg:SetTextColor(1, 1, 1, 0.8)
        popup.yes = CreateFrame("Button", nil, popup)
        popup.yes:SetSize(150, 32); popup.yes:SetPoint("BOTTOMRIGHT", popup, "BOTTOM", -6, 20)
        Style.Button(popup.yes, "", 13, function() popup:Hide(); if popup.onConfirm then popup.onConfirm() end end)
        popup.no = CreateFrame("Button", nil, popup)
        popup.no:SetSize(150, 32); popup.no:SetPoint("BOTTOMLEFT", popup, "BOTTOM", 6, 20)
        Style.Button(popup.no, CANCEL or "Cancel", 13, function() popup:Hide() end)
    end
    local r, g, b = Style.Accent()
    popup.title:SetText(title)
    popup.title:SetTextColor(r, g, b)
    popup.msg:SetText(message)
    popup.yes.sdLabel:SetText(confirmText)
    popup.onConfirm = onConfirm
    popup:Show()
end

-- Ask for a name (a new profile): Enter or the button accepts, Escape cancels.
local prompt
function Style.Prompt(title, message, confirmText, onConfirm, default)
    if not prompt then
        prompt = CreateFrame("Frame", "ShadyDealerPrompt", UIParent)
        prompt:SetSize(420, 200)
        prompt:SetPoint("CENTER", 0, 120)
        prompt:SetFrameStrata("FULLSCREEN_DIALOG")
        prompt:EnableMouse(true)
        Style.Panel(prompt, 0.98)
        Style.EscapeClose(prompt)
        prompt.title = Style.Text(prompt, 16)
        prompt.title:SetPoint("TOP", 0, -20)
        prompt.msg = Style.Text(prompt, 13)
        prompt.msg:SetPoint("TOPLEFT", 24, -50); prompt.msg:SetPoint("TOPRIGHT", -24, -50)
        prompt.msg:SetTextColor(1, 1, 1, 0.8)
        local bg = CreateFrame("Frame", nil, prompt)
        bg:SetSize(300, 26)
        bg:SetPoint("BOTTOM", 0, 66)
        local t = bg:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints(); t:SetColorTexture(0.030, 0.023, 0.018, 0.6)
        Style.Border(bg, 1, 1, 1, 0.2)
        local box = CreateFrame("EditBox", nil, bg)
        box:SetAllPoints()
        box:SetAutoFocus(false)
        box:SetMaxLetters(32)
        box:SetTextInsets(8, 8, 0, 0)
        Style.Font(box, 13)
        box:SetTextColor(1, 1, 1, 0.95)
        prompt.box = box
        local function accept()
            local text = (box:GetText() or ""):match("^%s*(.-)%s*$")
            if text == "" then return end
            prompt:Hide()
            if prompt.onConfirm then prompt.onConfirm(text) end
        end
        box:SetScript("OnEnterPressed", accept)
        box:SetScript("OnEscapePressed", function() prompt:Hide() end)
        prompt.yes = CreateFrame("Button", nil, prompt)
        prompt.yes:SetSize(150, 32); prompt.yes:SetPoint("BOTTOMRIGHT", prompt, "BOTTOM", -6, 20)
        Style.Button(prompt.yes, "", 13, accept)
        prompt.no = CreateFrame("Button", nil, prompt)
        prompt.no:SetSize(150, 32); prompt.no:SetPoint("BOTTOMLEFT", prompt, "BOTTOM", 6, 20)
        Style.Button(prompt.no, CANCEL or "Cancel", 13, function() prompt:Hide() end)
        prompt.accept = accept
    end
    local r, g, b = Style.Accent()
    prompt.title:SetText(title)
    prompt.title:SetTextColor(r, g, b)
    prompt.msg:SetText(message)
    prompt.yes.sdLabel:SetText(confirmText)
    prompt.onConfirm = onConfirm
    prompt.box:SetText(default or "")
    prompt:Show()
    prompt.box:SetFocus()
    if prompt.box.HighlightText then prompt.box:HighlightText() end
    return prompt
end

-------------------------------------------------------------------------------
-- Widgets: SectionHeader, DualRow, WideButton. Same layout as EllesmereUI's
-- option rows, made compact: 18 px side padding, 32 px striped rows split into two halves.
-------------------------------------------------------------------------------
local W = {}
Style.Widgets = W

local PAD = Style.CONTENT_PAD
local ROW_H = 32
local rowCount = setmetatable({}, { __mode = "k" })

function W:SectionHeader(parent, text, yOffset)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, yOffset - 8)
    f:SetSize(parent:GetWidth() - PAD * 2, 18)
    local fs = Style.Text(f, 10)
    fs:SetPoint("LEFT", 0, 0)
    fs:SetText(text:upper())
    fs:SetTextColor(1, 1, 1, Style.TEXT_SECTION)
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.06)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", f, "RIGHT")
    rowCount[parent] = 0
    return f, 28
end

-- A short paragraph that wraps across the page.
function W:Note(parent, text, yOffset)
    local f = CreateFrame("Frame", nil, parent)
    local width = parent:GetWidth() - PAD * 2
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, yOffset - 4)
    local fs = Style.Text(f, 12)
    fs:SetPoint("TOPLEFT", 10, 0)
    fs:SetWidth(width - 20)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(true) end
    fs:SetText(text)
    fs:SetTextColor(1, 1, 1, 0.75)
    local h = math.max(16, math.ceil((fs.GetStringHeight and fs:GetStringHeight()) or 16))
    f:SetSize(width, h)
    return f, h + 12
end

local function HalfLabel(half, cfg, rightRoom)
    local fs = Style.Text(half, 12)
    fs:SetPoint("LEFT", 10, 0)
    fs:SetPoint("RIGHT", half, "RIGHT", -(rightRoom or 160), 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetText(cfg.text or "")
    fs:SetTextColor(1, 1, 1, 0.9)
    if cfg.tooltip then
        half:EnableMouse(true)
        half:SetScript("OnEnter", function(self) Style.Tooltip(self, cfg.text, { cfg.tooltip }) end)
        half:SetScript("OnLeave", GameTooltip_Hide)
    end
    return fs
end

local function Toggle(half, cfg)
    local btn = CreateFrame("Button", nil, half)
    btn:SetSize(30, 16)
    btn:SetPoint("RIGHT", -10, 0)
    local track = btn:CreateTexture(nil, "ARTWORK")
    track:SetAllPoints()
    local knob = btn:CreateTexture(nil, "OVERLAY")
    knob:SetSize(10, 10)
    knob:SetColorTexture(1, 1, 1, 1)
    local function paint()
        local on = cfg.getValue()
        knob:ClearAllPoints()
        if on then
            local r, g, b = Style.Accent()
            track:SetColorTexture(r, g, b, 0.75)
            knob:SetPoint("RIGHT", -3, 0)
        else
            track:SetColorTexture(0.267, 0.267, 0.267, 0.65)
            knob:SetPoint("LEFT", 3, 0)
        end
    end
    btn:SetScript("OnClick", function() cfg.setValue(not cfg.getValue()); paint() end)
    paint()
end

local SLIDER_W = 90
local function Slider(half, cfg)
    local s = CreateFrame("Slider", nil, half)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(SLIDER_W, 14)
    s:SetPoint("RIGHT", -56, 0)
    s:SetMinMaxValues(cfg.min, cfg.max)
    s:SetValueStep(cfg.step or 1)
    s:SetObeyStepOnDrag(true)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(1, 1, 1, 0.16)
    track:SetHeight(4)
    track:SetPoint("LEFT"); track:SetPoint("RIGHT")
    local fill = s:CreateTexture(nil, "ARTWORK")
    fill:SetHeight(4)
    fill:SetPoint("LEFT")
    s:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = s:GetThumbTexture()
    thumb:SetSize(6, 12)
    thumb:SetVertexColor(1, 1, 1, 1)
    -- The number box: shows the value, and you can click it and type one in
    -- (Enter or clicking away sets it, Escape puts the old one back).
    local boxBg = CreateFrame("Frame", nil, half)
    boxBg:SetSize(40, 18)
    boxBg:SetPoint("RIGHT", -10, 0)
    local bgt = boxBg:CreateTexture(nil, "BACKGROUND")
    bgt:SetAllPoints(); bgt:SetColorTexture(0.030, 0.023, 0.018, 0.25)
    local setBoxBorder = Style.Border(boxBg, 1, 1, 1, 0.1)
    local box = CreateFrame("EditBox", nil, boxBg)
    box:SetAllPoints()
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(4)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(2, 2, 0, 0)
    Style.Font(box, 11)
    box:SetTextColor(1, 1, 1, 0.9)
    local typedMax = cfg.typeMax or cfg.max
    local quiet = false
    local function paint(v)
        local r, g, b = Style.Accent()
        fill:SetColorTexture(r, g, b, 0.75)
        local pct = (math.min(v, cfg.max) - cfg.min) / math.max(1, cfg.max - cfg.min)
        fill:SetWidth(math.max(1, SLIDER_W * pct))
        if not box:HasFocus() then box:SetText(tostring(v)) end
    end
    local function commit()
        local n = tonumber(box:GetText())
        if n then
            local step = cfg.step or 1
            n = math.floor(n / step + 0.5) * step
            n = math.max(cfg.min, math.min(typedMax, n))
            if n ~= cfg.getValue() then cfg.setValue(n) end
            quiet = true
            s:SetValue(math.min(n, cfg.max))
            quiet = false
        end
        box:SetText(tostring(cfg.getValue()))
        paint(cfg.getValue())
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self:SetText(tostring(cfg.getValue())); self:ClearFocus() end)
    box:SetScript("OnEditFocusGained", function(self)
        Style.typing = true
        self:HighlightText()
        local r, g, b = Style.Accent()
        setBoxBorder(r, g, b, 0.9)
    end)
    box:SetScript("OnEditFocusLost", function(self)
        Style.typing = false
        self:HighlightText(0, 0)
        setBoxBorder(1, 1, 1, 0.1)
        commit()
    end)
    box:SetScript("OnEnter", function(self)
        local hint = ("Click and type a number (%d to %d), then press Enter."):format(cfg.min, typedMax)
        Style.Tooltip(self, cfg.text, { hint })
    end)
    box:SetScript("OnLeave", GameTooltip_Hide)
    cfg._box, cfg._slider = box, s
    s:SetValue(math.min(cfg.getValue(), cfg.max))
    paint(cfg.getValue())
    s:SetScript("OnValueChanged", function(_, v)
        if quiet then return end
        local step = cfg.step or 1
        v = math.floor(v / step + 0.5) * step
        -- a typed value above the slider's end stays until you move the slider
        if v == cfg.max and cfg.getValue() > cfg.max then paint(cfg.getValue()) return end
        paint(v)
        if v ~= cfg.getValue() then cfg.setValue(v) end
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d * (cfg.step or 1)) end)
end

local function SmallButton(half, text, width, onClick, fill)
    local b = CreateFrame("Button", nil, half)
    if fill then
        b:SetPoint("LEFT", 10, 0); b:SetPoint("RIGHT", -10, 0); b:SetHeight(22)
    else
        b:SetSize(width or 110, 22)
        b:SetPoint("RIGHT", -10, 0)
    end
    Style.Button(b, text, 11, onClick)
    return b
end

-- Dropdown: a box with the current choice and an arrow; click opens a list.
local menu
local function CloseMenu() if menu then menu:Hide() end end

local function OpenMenu(anchor, cfg, onPick)
    if not menu then
        menu = CreateFrame("Frame", "ShadyDealerDropdown", UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:EnableMouse(true)
        Style.Panel(menu, 0.98)
        menu.items = {}
        Style.EscapeClose(menu)
    end
    if menu:IsShown() and menu.anchor == anchor then menu:Hide() return end
    menu.anchor = anchor
    for _, it in ipairs(menu.items) do it:Hide() end
    local r, g, b = Style.Accent()
    local cur = cfg.getValue()
    for i, key in ipairs(cfg.order) do
        local it = menu.items[i]
        if not it then
            it = CreateFrame("Button", nil, menu)
            it:SetHeight(22)
            it.hl = it:CreateTexture(nil, "BACKGROUND"); it.hl:SetAllPoints()
            it.text = Style.Text(it, 12); it.text:SetPoint("LEFT", 10, 0)
            it:SetScript("OnEnter", function(self) self.hl:SetColorTexture(1, 1, 1, 0.06) end)
            it:SetScript("OnLeave", function(self) self.hl:SetColorTexture(1, 1, 1, 0) end)
            menu.items[i] = it
        end
        it:ClearAllPoints()
        it:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 22)
        it:SetPoint("RIGHT", -1, 0)
        it.text:SetText(cfg.values[key])
        if key == cur then it.text:SetTextColor(r, g, b) else it.text:SetTextColor(1, 1, 1, 0.85) end
        it.hl:SetColorTexture(1, 1, 1, 0)
        it:SetScript("OnClick", function() menu:Hide(); onPick(key) end)
        it:Show()
    end
    menu:SetSize(anchor:GetWidth(), #cfg.order * 22 + 2)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    menu:Show()
end

local function Dropdown(half, cfg)
    local b = CreateFrame("Button", nil, half)
    b:SetSize(cfg.dropdownWidth or 140, 22)
    b:SetPoint("RIGHT", -10, 0)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(Style.DD_BG[1], Style.DD_BG[2], Style.DD_BG[3], 0.9)
    local setBorder = Style.Border(b, 1, 1, 1, 0.15)
    local label = Style.Text(b, 11)
    label:SetPoint("LEFT", 8, 0); label:SetPoint("RIGHT", -20, 0)
    label:SetJustifyH("LEFT")
    local arrow = Style.Text(b, 12)
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetText("v")
    arrow:SetTextColor(1, 1, 1, 0.5)
    local function show() label:SetText(cfg.values[cfg.getValue()] or "") end
    show()
    b:SetScript("OnEnter", function() local r, g, bl = Style.Accent(); setBorder(r, g, bl, 0.9) end)
    b:SetScript("OnLeave", function() setBorder(1, 1, 1, 0.15) end)
    b:SetScript("OnClick", function(self)
        OpenMenu(self, cfg, function(key) cfg.setValue(key); show() end)
    end)
    b:SetScript("OnHide", CloseMenu)
end

local function BuildHalf(half, cfg)
    if not cfg or cfg.type == nil then return end
    if cfg.type == "button" then
        SmallButton(half, cfg.text, nil, cfg.onClick, true)
        return
    end
    -- the label gets whatever room the control on the right leaves
    local room = ({ label = 10, toggle = 50, slider = 156, dropdown = 160 })[cfg.type]
        or ((cfg.width or 110) + 20)
    HalfLabel(half, cfg, room)
    if cfg.type == "toggle" then Toggle(half, cfg)
    elseif cfg.type == "slider" then Slider(half, cfg)
    elseif cfg.type == "labeledButton" then SmallButton(half, cfg.buttonText, cfg.width, cfg.onClick)
    elseif cfg.type == "dropdown" then Dropdown(half, cfg)
    end
    if cfg.disabled and cfg.disabled() then half:SetAlpha(0.35) end
end

function W:DualRow(parent, yOffset, left, right)
    local row = CreateFrame("Frame", nil, parent)
    local width = parent:GetWidth() - PAD * 2
    row:SetSize(width, ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, yOffset)
    rowCount[parent] = (rowCount[parent] or 0) + 1
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, rowCount[parent] % 2 == 1 and Style.ROW_ODD or Style.ROW_EVEN)
    local l = CreateFrame("Frame", nil, row)
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMRIGHT", row, "BOTTOM", 0, 0)
    local r = CreateFrame("Frame", nil, row)
    r:SetPoint("TOPLEFT", row, "TOP", 0, 0); r:SetPoint("BOTTOMRIGHT")
    local div = row:CreateTexture(nil, "ARTWORK")
    div:SetColorTexture(1, 1, 1, 0.05)
    div:SetWidth(1)
    div:SetPoint("TOP", 0, -6); div:SetPoint("BOTTOM", 0, 6)
    BuildHalf(l, left)
    BuildHalf(r, right)
    return row, ROW_H
end

function W:WideButton(parent, text, yOffset, onClick, btnWidth)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(parent:GetWidth() - PAD * 2, 36)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, yOffset)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(btnWidth or 280, 26)
    b:SetPoint("CENTER")
    Style.Button(b, text, 12, onClick)
    return f, 36
end
