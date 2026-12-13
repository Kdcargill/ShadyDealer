-- ShadyDealer: the navigation arrow. When you look for a vendor, a small window
-- pops up with an arrow that turns to point at the vendor, the distance, and
-- who and where they are. It closes itself when you arrive.
local _, SD = ...
local Style = SD.Style

local ARROW_TEX = "Interface\\AddOns\\ShadyDealer\\media\\arrow.tga"
local ARRIVE_YARDS = 8
local UPDATE_EVERY = 0.05

local frame, target
local elapsed = 0

local function WorldPosOf(mapID, x, y)
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x / 100, y / 100))
    if ok and cont and pos then return cont, pos.x, pos.y end
end

local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint(1)
    local a = SD.db.arrow
    a.point, a.relPoint, a.x, a.y = point, relPoint, x, y
end

local function Build()
    frame = CreateFrame("Frame", "ShadyDealerArrow", UIParent)
    frame:SetSize(190, 150)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
    Style.Panel(frame, 0.85)

    frame.title = Style.Text(frame, 11)
    frame.title:SetPoint("TOPLEFT", 10, -8)
    frame.title:SetText("SHADYDEALER")
    frame.title:SetTextColor(1, 1, 1, Style.TEXT_SECTION)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", -4, -4)
    local x = Style.Text(close, 13)
    x:SetPoint("CENTER"); x:SetText("x"); x:SetTextColor(1, 1, 1, 0.6)
    close:SetScript("OnClick", function() SD:HideArrow() end)
    close:SetScript("OnEnter", function() x:SetTextColor(1, 1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetTextColor(1, 1, 1, 0.6) end)

    frame.arrow = frame:CreateTexture(nil, "ARTWORK")
    frame.arrow:SetTexture(ARROW_TEX)
    frame.arrow:SetSize(56, 56)
    frame.arrow:SetPoint("TOP", 0, -24)

    frame.distance = Style.Text(frame, 16)
    frame.distance:SetPoint("TOP", frame.arrow, "BOTTOM", 0, -2)

    frame.name = Style.Text(frame, 12)
    frame.name:SetPoint("TOP", frame.distance, "BOTTOM", 0, -4)
    frame.name:SetWidth(176)
    frame.name:SetWordWrap(false)

    frame.where = Style.Text(frame, 11)
    frame.where:SetPoint("TOP", frame.name, "BOTTOM", 0, -2)
    frame.where:SetWidth(176)
    frame.where:SetWordWrap(false)
    frame.where:SetTextColor(1, 1, 1, Style.TEXT_DIM)

    Style.OnAccent(function(r, g, b) frame.arrow:SetVertexColor(r, g, b) end)

    frame:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < UPDATE_EVERY then return end
        elapsed = 0
        SD:UpdateArrow()
    end)
    frame:Hide()
end

local function ApplyPosition()
    local a = SD.db.arrow
    frame:ClearAllPoints()
    frame:SetPoint(a.point, UIParent, a.relPoint, a.x, a.y)
    frame:SetScale(a.scale or 1)
end

-- Another profile: the arrow moves to where that profile keeps it.
SD:OnChange(function(why)
    if why == "position" and frame then ApplyPosition() end
end)

-- v: a vendor from SD:FindVendors (name, title, map, x, y).
function SD:ShowArrow(v)
    if not self.db.arrow.shown then return end
    if not frame then Build() end
    local cont, wx, wy = WorldPosOf(v.map, v.x, v.y)
    target = { name = v.name, title = v.title, map = v.map, cont = cont, wx = wx, wy = wy,
               zone = self:ZoneName(v.map), x = v.x, y = v.y }
    frame.name:SetText(v.name)
    frame.arrived = nil
    ApplyPosition()
    frame:Show()
    self:UpdateArrow()
end

function SD:HideArrow()
    target = nil
    if frame then frame:Hide() end
    -- the step-by-step guide may still be following the route
    if not (self.StepsOpen and self:StepsOpen()) then self:StopRoute() end
end

function SD:ArrowTarget() return target end

local function Arrived()
    frame.arrived = true
    local r, g, b = Style.Accent()
    frame.arrow:SetRotation(0)
    frame.arrow:SetVertexColor(r, g, b, 0.35)
    frame.distance:SetText("You're here")
    frame.where:SetText(target.title ~= "" and target.title or target.zone)
    C_Timer.After(6, function()
        if frame.arrived then SD:HideArrow() end
    end)
end

-- A place to point at: { name, title, map, x, y, cont, wx, wy, zone } from a vendor entry.
function SD:MakeTarget(v)
    local cont, wx, wy = WorldPosOf(v.map, v.x, v.y)
    return { name = v.name, title = v.title, map = v.map, cont = cont, wx = wx, wy = wy,
             zone = self:ZoneName(v.map), x = v.x, y = v.y }
end

-- Which way and how far: "ok" (dist yards, rotation for an arrow texture, or nil
-- when facing is unknown), "here" (within ARRIVE_YARDS), "other" (other continent)
-- or "nopos" (no position, e.g. in an instance).
function SD:ReadWay(t)
    local pc, px, py = self:PlayerWorldPos()
    if not pc or not t.cont then return "nopos" end
    if pc ~= t.cont then return "other" end
    local north, west = t.wx - px, t.wy - py   -- world x points north, world y points west
    local dist = math.sqrt(north * north + west * west)
    if dist <= ARRIVE_YARDS then return "here", dist end
    local facing = GetPlayerFacing and GetPlayerFacing()
    -- angle to the target, counterclockwise from north, like GetPlayerFacing
    return "ok", dist, facing and (math.atan2(west, north) - facing) or nil
end

function SD:DistanceText(dist)
    return dist >= 1000 and ("%.1fk yd"):format(dist / 1000) or ("%d yd"):format(dist)
end

function SD:UpdateArrow()
    if not (frame and target) then return end
    if frame.arrived then return end
    -- Shortest Path Forever's route: point at its next bend and say the step
    if self:Routing() then
        local state, text, rotation, step = self:Aim(target)
        if state == "here" then Arrived() return end
        if state == "ok" then
            local r, g, b = Style.Accent()
            frame.arrow:SetAlpha(1)
            frame.arrow:SetVertexColor(r, g, b, 1)
            frame.arrow:SetRotation(rotation or 0)
            frame.distance:SetText(text)
            frame.where:SetText(step or ("%s %.0f, %.0f"):format(target.zone, target.x, target.y))
            return
        end
    end
    local pc, px, py = self:PlayerWorldPos()
    local facing = GetPlayerFacing and GetPlayerFacing()
    local r, g, b = Style.Accent()
    if not pc or not target.cont then
        frame.arrow:SetAlpha(0.25)
        frame.distance:SetText("No position")
        frame.where:SetText("Leave the instance to see the way")
        return
    end
    if pc ~= target.cont then
        frame.arrow:SetAlpha(0.25)
        frame.distance:SetText("Other continent")
        frame.where:SetText(("%s %.0f, %.0f"):format(target.zone, target.x, target.y))
        return
    end
    -- World x points north, world y points west.
    local north, west = target.wx - px, target.wy - py
    local dist = math.sqrt(north * north + west * west)
    if dist <= ARRIVE_YARDS then Arrived() return end
    frame.where:SetText(("%s %.0f, %.0f"):format(target.zone, target.x, target.y))
    frame.distance:SetText(dist >= 1000 and ("%.1fk yd"):format(dist / 1000) or ("%d yd"):format(dist))
    frame.arrow:SetAlpha(1)
    frame.arrow:SetVertexColor(r, g, b, 1)
    if facing then
        -- angle to the target, counterclockwise from north, like GetPlayerFacing
        local bearing = math.atan2(west, north)
        frame.arrow:SetRotation(bearing - facing)
    else
        frame.arrow:SetRotation(0)
        frame.where:SetText("Direction unknown here")
    end
end
