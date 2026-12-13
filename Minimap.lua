-- ShadyDealer: the minimap button.
-- A standard round minimap button named ShadyDealerMinimapButton on the Minimap.
-- EllesmereUI's minimap (and other button collectors) gather named buttons on
-- the Minimap into their buttons section, and EllesmereUI labels it "ShadyDealer".
local _, SD = ...
local Style = SD.Style

local ICON = "Interface\\AddOns\\ShadyDealer\\media\\icon"
local button

local function Radius()
    return (Minimap:GetWidth() / 2) + 5
end

-- Place the button on the minimap's edge at the saved angle, unless another
-- addon (EllesmereUI's buttons section) has taken it over.
local function Place()
    if not button or button:GetParent() ~= Minimap then return end
    local a = math.rad(SD.db.minimap.angle or 225)
    local r = Radius()
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function DragUpdate()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    cx, cy = cx / scale, cy / scale
    SD.db.minimap.angle = math.deg(math.atan2(cy - my, cx - mx)) % 360
    Place()
end

local function ShowTooltip(self)
    local lines = {}
    local n = 0
    for itemID, count in pairs(SD:ShoppingList()) do
        n = n + 1
        if n <= 6 then lines[#lines + 1] = { SD:ItemName(itemID), count } end
    end
    if n == 0 then lines[#lines + 1] = "Your supplies are stocked." end
    lines[#lines + 1] = " "
    lines[#lines + 1] = "Left-click: open ShadyDealer"
    lines[#lines + 1] = "Right-click: show the way to the nearest vendor"
    lines[#lines + 1] = "Drag: move around the minimap"
    Style.Tooltip(self, "ShadyDealer", lines)
end

local function Create()
    button = CreateFrame("Button", "ShadyDealerMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- Same parts and sizes as LibDBIcon buttons, so collectors restyle it like the rest.
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER")
    button.background = bg

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT")
    button.border = border

    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            SD:GoToBestVendor()
        else
            SD:OpenOptions()
        end
    end)
    button:SetScript("OnEnter", ShowTooltip)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetScript("OnMouseDown", function() icon:SetSize(18, 18) end)
    button:SetScript("OnMouseUp", function() icon:SetSize(20, 20) end)
    button:SetScript("OnDragStart", function(self)
        if self:GetParent() ~= Minimap then return end -- a collector owns it now
        self:SetScript("OnUpdate", DragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        icon:SetSize(20, 20)
    end)
end

function SD:ApplyMinimapButton()
    if not button then return end
    if self.db.minimap.hide or not self.isRogue then button:Hide() else button:Show() end
    Place()
end

function SD:InitMinimapButton()
    if not Minimap then return end
    Create()
    self:ApplyMinimapButton()
    self:OnChange(function(why)
        if why == "settings" then SD:ApplyMinimapButton() end
    end)
end

-- The game's addon compartment (the puzzle-piece menu by the minimap).
function ShadyDealer_OnAddonCompartmentClick(_, mouse)
    if mouse == "RightButton" then SD:GoToBestVendor() else SD:OpenOptions() end
end
