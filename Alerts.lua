-- ShadyDealer: the on-screen alert text. Alerts used to go through the game's
-- red error text (UIErrorsFrame), which can't be moved or restyled. This is our
-- own: the menu's font, in the accent color, a few lines that fade out, and a
-- place you can drag (Settings > Alerts > Move, or /sd alerts).
local _, SD = ...
local Style = SD.Style

local MAX_LINES = 3
local SHOW_FOR = 5      -- seconds fully visible
local FADE_FOR = 1.5    -- then fades out over this long
local SAMPLE = "Low on Flash Powder 8/20. Click the coin pouch on the bar for the nearest vendor."

local frame, mover
local lines = {}        -- newest first: { fs = FontString, born = GetTime() }

local function Opts() return SD.db.alertText end

local function ApplyPosition()
    local a = Opts()
    frame:ClearAllPoints()
    frame:SetPoint(a.point, UIParent, a.relPoint, a.x, a.y)
end

-- Where the alert area's middle is, in whole pixels from the middle of the screen
-- (0, 0 is the middle; right and up are positive).
local function Center()
    local cx, cy = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not (cx and cy and ux and uy) then
        local a = Opts()
        return a.point == "CENTER" and a.x or 0, a.point == "CENTER" and a.y or 0
    end
    return math.floor(cx - ux + 0.5), math.floor(cy - uy + 0.5)
end

local function UpdateCoords()
    if mover and mover.coords then
        local x, y = Center()
        mover.coords:SetText(("X %d   Y %d"):format(x, y))
    end
end

-- Kept by its middle, measured from the middle of the screen.
local function SetCenter(x, y)
    local a = Opts()
    a.point, a.relPoint, a.x, a.y = "CENTER", "CENTER", x, y
    ApplyPosition()
    UpdateCoords()
end

local function SavePosition()
    SetCenter(Center())
end

-- Lay the lines out top down, newest on top.
local function Layout()
    local size = Opts().size or 16
    for i, line in ipairs(lines) do
        line.fs:ClearAllPoints()
        line.fs:SetPoint("TOP", frame, "TOP", 0, -((i - 1) * (size + 6)))
    end
end

local function ApplyFont()
    local size = Opts().size or 16
    for _, line in ipairs(lines) do Style.Font(line.fs, size, "OUTLINE") end
    if mover then Style.Font(mover.sample, size, "OUTLINE") end
    frame:SetHeight(MAX_LINES * (size + 6))
    Layout()
end

local function OnUpdate()
    local now = GetTime()
    for i = #lines, 1, -1 do
        local line = lines[i]
        local age = now - line.born
        if age >= SHOW_FOR + FADE_FOR then
            line.fs:Hide()
            table.remove(lines, i)
        elseif age > SHOW_FOR then
            line.fs:SetAlpha(1 - (age - SHOW_FOR) / FADE_FOR)
        end
    end
    if #lines == 0 then frame:SetScript("OnUpdate", nil) end
end

local function Build()
    if frame then return end
    frame = CreateFrame("Frame", "ShadyDealerAlerts", UIParent)
    frame:SetSize(700, MAX_LINES * 22)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(false)   -- clicks go through it, except while moving it
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
    ApplyPosition()
    ApplyFont()
end

-- Show one alert line. r, g, b: its color (the accent by default).
function SD:ShowAlertText(msg, r, g, b)
    Build()
    if not (r and g and b) then r, g, b = Style.Accent() end
    local line = table.remove(lines, MAX_LINES)   -- reuse the oldest once full
    if line then line.fs:Hide() end
    local fs = line and line.fs or frame:CreateFontString(nil, "OVERLAY")
    Style.Font(fs, Opts().size or 16, "OUTLINE")
    fs:SetWidth(frame:GetWidth())
    fs:SetJustifyH("CENTER")
    fs:SetText(msg)
    fs:SetTextColor(r, g, b, 1)
    fs:SetAlpha(1)
    fs:Show()
    table.insert(lines, 1, { fs = fs, born = GetTime() })
    Layout()
    frame:SetScript("OnUpdate", OnUpdate)
end

-------------------------------------------------------------------------------
-- Moving it: a panel over the alert area with a sample line, drag it, Done.
-------------------------------------------------------------------------------
local function BuildMover()
    if mover then return end
    mover = CreateFrame("Frame", "ShadyDealerAlertMover", frame)
    mover:SetAllPoints(frame)
    Style.Panel(mover, 0.6)
    mover.sample = mover:CreateFontString(nil, "OVERLAY")
    Style.Font(mover.sample, Opts().size or 16, "OUTLINE")
    mover.sample:SetPoint("TOP", 0, 0)
    mover.sample:SetWidth(700)
    mover.sample:SetText(SAMPLE)
    mover.hint = Style.Text(mover, 12)
    mover.hint:SetPoint("BOTTOM", 0, 6)
    mover.hint:SetText("ShadyDealer alerts show here. Drag to move.")
    mover.hint:SetTextColor(1, 1, 1, 0.7)

    local done = CreateFrame("Button", nil, mover)
    done:SetSize(70, 22)
    done:SetPoint("TOPLEFT", mover, "BOTTOMLEFT", 0, -4)
    Style.Button(done, "Done", 12, function() SD:MoveAlertText(false) end)
    local reset = CreateFrame("Button", nil, mover)
    reset:SetSize(100, 22)
    reset:SetPoint("LEFT", done, "RIGHT", 6, 0)
    Style.Button(reset, "Put it back", 12, function() SD:ResetAlertText() end)

    -- Arrows that nudge it 1 pixel (Shift: 10): up and down together beside the right
    -- edge at the bottom, left and right under the bottom right corner, with where it is
    -- next to them.
    local r, g, b = Style.Accent()
    local nudge = {}
    for _, d in ipairs({ { "down", 0, -1, math.pi }, { "up", 0, 1, 0 },
                         { "right", 1, 0, -math.pi / 2 }, { "left", -1, 0, math.pi / 2 } }) do
        local name, dx, dy, rot = d[1], d[2], d[3], d[4]
        local btn = CreateFrame("Button", "ShadyDealerAlertNudge_" .. name, mover)
        btn:SetSize(22, 22)
        if name == "down" then btn:SetPoint("BOTTOMLEFT", mover, "BOTTOMRIGHT", 4, 0)
        elseif name == "up" then btn:SetPoint("BOTTOM", nudge.down, "TOP", 0, 4)
        elseif name == "right" then btn:SetPoint("TOPRIGHT", mover, "BOTTOMRIGHT", 0, -4)
        else btn:SetPoint("RIGHT", nudge.right, "LEFT", -4, 0) end
        Style.Button(btn, "", 12, function() SD:NudgeAlertText(dx, dy, IsShiftKeyDown() and 10 or 1) end)
        btn.icon = btn:CreateTexture(nil, "OVERLAY")
        btn.icon:SetTexture("Interface\\AddOns\\ShadyDealer\\media\\arrow.tga")
        btn.icon:SetSize(16, 16)
        btn.icon:SetPoint("CENTER")
        btn.icon:SetRotation(rot)
        btn.icon:SetVertexColor(r, g, b)
        local onEnter = btn:GetScript("OnEnter")
        btn:SetScript("OnEnter", function(self)
            if onEnter then onEnter(self) end
            Style.Tooltip(self, "Move " .. name, { "Click: 1 pixel.", "Shift-click: 10 pixels." })
        end)
        local onLeave = btn:GetScript("OnLeave")
        btn:SetScript("OnLeave", function(self)
            if onLeave then onLeave(self) end
            if GameTooltip then GameTooltip:Hide() end
        end)
        nudge[name] = btn
    end
    mover.coords = Style.Text(mover, 12)
    mover.coords:SetPoint("RIGHT", nudge.left, "LEFT", -10, 0)
    mover.coords:SetTextColor(1, 1, 1, 0.85)
    -- keep the numbers right while it's dragged
    mover:SetScript("OnUpdate", UpdateCoords)
end

-- What's showing, newest first, and the font of the newest line (for /sd status and the tests).
function SD:AlertTextLines()
    local out = {}
    for i, line in ipairs(lines) do out[i] = line.fs:GetText() end
    return out, lines[1] and { lines[1].fs:GetFont() }
end

function SD:AlertMoverShown() return mover ~= nil and mover:IsShown() end

-- on: true shows the mover, false hides it, nil toggles.
function SD:MoveAlertText(on)
    Build()
    BuildMover()
    if on == nil then on = not mover:IsShown() end
    local r, g, b = Style.Accent()
    mover.sample:SetTextColor(r, g, b, 1)
    mover:SetShown(on)
    frame:EnableMouse(on)
    UpdateCoords()
    -- above the settings window while moving it, back under it after
    frame:SetFrameStrata(on and "FULLSCREEN_DIALOG" or "HIGH")
end

function SD:ResetAlertText()
    local a = Opts()
    a.point, a.relPoint, a.x, a.y = "TOP", "TOP", 0, -160
    if frame then ApplyPosition(); UpdateCoords() end
end

-- Nudge it: dx, dy are -1, 0 or 1; step is how many pixels (1, or 10 with Shift).
function SD:NudgeAlertText(dx, dy, step)
    Build()
    local x, y = Center()
    step = step or 1
    SetCenter(x + dx * step, y + dy * step)
end

-- Its place as X, Y from the middle of the screen.
function SD:AlertTextCoords()
    Build()
    return Center()
end

function SD:SetAlertTextSize(size)
    Opts().size = size
    if frame then ApplyFont() end
end

-- Another profile: the alert text moves and resizes to that profile's.
SD:OnChange(function(why)
    if not frame then return end
    if why == "position" then ApplyPosition() end
    if why == "settings" or why == "profile" then ApplyFont() end
end)
