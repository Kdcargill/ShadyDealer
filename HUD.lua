-- ShadyDealer: the tracker bar.
-- Icons for each tracked supply with its count; poison icons put that poison on a
-- weapon (left-click main hand, right-click off hand); weapon timers; a vendor button.
local _, SD = ...
local Style = SD.Style

local bar, handle, restock
local buttons = {}       -- [key] = button
local order = {}         -- buttons laid out, in order
local layoutPending = false

local function SetCountColor(btn, have, low)
    if have == 0 then
        btn.count:SetTextColor(1, 0.25, 0.25)
        btn.icon:SetDesaturated(true)
    elseif low then
        btn.count:SetTextColor(1, 0.55, 0.2)
        btn.icon:SetDesaturated(false)
    else
        btn.count:SetTextColor(1, 1, 1)
        btn.icon:SetDesaturated(false)
    end
end

local function Decorate(btn)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetPoint("TOPLEFT", 1, -1)
    btn.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.setBorder = Style.Border(btn, 0, 0, 0, 1)
    btn.count = Style.Text(btn, 11, "OVERLAY", "OUTLINE")
    btn.count:SetPoint("BOTTOMRIGHT", -1, 2)
    btn.tag = Style.Text(btn, 8, "OVERLAY", "OUTLINE")
    btn.tag:SetPoint("TOPLEFT", 1, -1)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(btn.icon)
    hl:SetColorTexture(1, 1, 1, 0.12)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    return btn
end

-------------------------------------------------------------------------------
-- Button kinds
-------------------------------------------------------------------------------
local function SupplyTooltip(btn)
    local entry = btn.entry
    local item = SD:EntryItem(entry)
    local lines = {
        { "In bags", SD:Have(entry) },
        { "Keeping", SD:Target(entry) },
    }
    if entry.note then lines[#lines + 1] = entry.note end
    if entry.isPoison then
        lines[#lines + 1] = "Left-click: put it on your main hand."
        lines[#lines + 1] = "Right-click: put it on your off hand."
        lines[#lines + 1] = "Middle-click: make more."
        if SD:IsFree(SD:BestRank(entry)) then lines[#lines + 1] = "Needs no reagents (Reagent Economy)." end
    elseif entry.kind == "vendor" then
        lines[#lines + 1] = "Click: mark the nearest seller on your map."
    elseif entry.cook and not SD:BestRank(entry) then
        lines[#lines + 1] = "Without Cooking and the recipe: buy it at the Auction House."
        lines[#lines + 1] = "Click: the steps to get it. At the Auction House: click to buy it."
    elseif entry.kind == "craft" then
        lines[#lines + 1] = entry.cook and "Click: cook more." or "Click: make more."
        lines[#lines + 1] = "At the Auction House: click to shop for the reagents."
    end
    Style.Tooltip(btn, SD:ItemName(item), lines)
end

local function SupplyButton(entry)
    local b = CreateFrame("Button", nil, bar)
    Decorate(b)
    b.entry = entry
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function()
        if entry.kind == "vendor" then SD:WaypointForItem(entry.item)
        elseif entry.kind == "craft" and SD:IsAuctionHouseOpen() then SD:ShopForEntry(entry)
        elseif entry.kind == "craft" then SD:Craft(entry) end
    end)
    b:SetScript("OnEnter", SupplyTooltip)
    return b
end

-- Secure: using a poison on a weapon is a protected action.
local function PoisonButton(entry)
    local b = CreateFrame("Button", "ShadyDealerPoison_" .. entry.key, bar, "SecureActionButtonTemplate")
    Decorate(b)
    b.entry = entry
    -- Both: the game runs secure buttons on the press or on the release, depending on the
    -- "ActionButtonUseKeyDown" setting (on by default). Up only never fires with it on.
    b:RegisterForClicks("AnyUp", "AnyDown")
    -- The classic poison macro: use the vial, then the weapon slot it goes on.
    b:SetAttribute("type1", "macro")
    b:SetAttribute("type2", "macro")
    -- Middle-click makes more (not a secure action).
    b:SetScript("PostClick", function(_, button, down)
        if button == "MiddleButton" and not down and not InCombatLockdown() then SD:Craft(entry) end
    end)
    b:SetScript("OnEnter", SupplyTooltip)
    return b
end

local function WeaponButton(slot)
    local b = CreateFrame("Button", nil, bar)
    Decorate(b)
    b.slot = slot
    b.tag:SetText(slot == 16 and "MH" or "OH")
    b:SetScript("OnEnter", function(self)
        local st = SD:WeaponStatus()[slot]
        local lines = {}
        if not st then
            lines[1] = "No weapon in this hand."
        elseif st.has then
            lines[1] = { "Time left", ("%d min"):format(math.ceil(st.ms / 60000)) }
            if st.charges > 0 then lines[2] = { "Charges", st.charges } end
        else
            lines[1] = "No poison on this weapon."
        end
        Style.Tooltip(self, slot == 16 and "Main hand poison" or "Off hand poison", lines)
    end)
    return b
end

local function ShopButton()
    local b = CreateFrame("Button", nil, bar)
    Decorate(b)
    b.icon:SetTexture(133784) -- coin pouch
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" or IsShiftKeyDown() then
            SD:OpenOptions("Vendors", "Nearest Vendor")
        else
            SD:GoToBestVendor()
        end
    end)
    b:SetScript("OnEnter", function(self)
        local lines = {}
        for itemID, n in pairs(SD:ShoppingList()) do lines[#lines + 1] = { SD:ItemName(itemID), n } end
        if #lines == 0 then lines[1] = "Nothing to buy." end
        lines[#lines + 1] = "Click: mark the nearest vendor for all of it."
        lines[#lines + 1] = "Right-click: vendor list."
        Style.Tooltip(self, "Shopping list", lines)
    end)
    return b
end

-------------------------------------------------------------------------------
-- Layout (out of combat only: the poison buttons are secure)
-------------------------------------------------------------------------------
-- Saved by the top-left corner, so new rows grow downward and the bar stays put.
local function SavePosition()
    local left, top = bar:GetLeft(), bar:GetTop()
    if not (left and top) then return end
    local hud = SD.db.hud
    hud.point, hud.relPoint, hud.x, hud.y = "TOPLEFT", "BOTTOMLEFT", left, top
end

local function ApplyPosition()
    if InCombatLockdown() then layoutPending = true return end
    local hud = SD.db.hud
    bar:ClearAllPoints()
    bar:SetPoint(hud.point, UIParent, hud.relPoint, hud.x, hud.y)
    if hud.point ~= "TOPLEFT" then -- an old or reset position: re-save it by the top-left corner
        SavePosition()
        if hud.point == "TOPLEFT" then
            bar:ClearAllPoints()
            bar:SetPoint(hud.point, UIParent, hud.relPoint, hud.x, hud.y)
        end
    end
end

function SD:LayoutHUD()
    if not bar then return end
    if InCombatLockdown() then layoutPending = true return end
    layoutPending = false
    local hud = self.db.hud
    for _, b in pairs(buttons) do b:Hide() end
    wipe(order)

    if not (self.isRogue and hud.shown) then bar:Hide() return end

    if self:ShowWeaponIcons() then
        for _, slot in ipairs({ 16, 17 }) do
            if self:WeaponStatus()[slot] then order[#order + 1] = buttons["weapon" .. slot] end
        end
    end
    -- Order: weapons, supplies, the vendor button, then all the poisons together.
    local shopPlaced = not hud.showShop
    for _, entry in ipairs(self:AllEntries()) do
        if entry.isPoison and not shopPlaced then
            order[#order + 1] = buttons.shop
            shopPlaced = true
        end
        -- Blinding Powder shows (if switched on) once you know Blind, even before you learn
        -- the recipe, to shop for Fadeleaf. Without Blind it stays hidden.
        local show = self:Target(entry) > 0 and self:Available(entry)
        if entry.key == "blinding" then
            show = hud.showBlinding and self:Target(entry) > 0 and self:KnowsEntrySpell(entry)
        end
        if show then
            local b = buttons[entry.key]
            if not b then
                b = entry.isPoison and PoisonButton(entry) or SupplyButton(entry)
                buttons[entry.key] = b
            end
            if entry.isPoison then
                local use = "/use item:" .. self:ApplyItem(entry)
                b:SetAttribute("macrotext1", use .. "\n/use 16")
                b:SetAttribute("macrotext2", use .. "\n/use 17")
            end
            order[#order + 1] = b
        end
    end
    if not shopPlaced then order[#order + 1] = buttons.shop end
    -- Pick Lock sits next to the vendor button, before the poisons.
    if hud.showPickLock ~= false and self:KnowsPickLock() then
        local at = #order + 1
        for i, b in ipairs(order) do
            if b == buttons.shop then at = i + 1 break end
            if b.entry and b.entry.isPoison then at = i break end
        end
        table.insert(order, at, buttons.picklock)
    end

    -- Two blocks, `columns` icons across (5 by default): everything else on top, the
    -- poisons below, starting on their own row. More than fit flow down into new rows.
    local size, gap = hud.iconSize, hud.spacing
    local cols = math.max(1, hud.columns or 5)
    local row, col, widest = 0, 0, 0
    local inPoisons = false
    for _, b in ipairs(order) do
        local poison = b.entry and b.entry.isPoison or false
        if poison and not inPoisons then
            inPoisons = true
            if col > 0 then row, col = row + 1, 0 end
        end
        if col >= cols then row, col = row + 1, 0 end
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", gap + col * (size + gap), -(gap + row * (size + gap)))
        b:Show()
        col = col + 1
        widest = math.max(widest, col)
    end
    local rows = row + 1
    bar:SetScale(hud.scale)
    bar:SetSize(math.max(1, widest) * (size + gap) + gap, rows * (size + gap) + gap)
    bar:SetShown(#order > 0)
    handle:SetShown(not hud.locked)
    -- the Restock strip sits on top: above the drag strip, or above the bar when locked
    restock:ClearAllPoints()
    local below = hud.locked and bar or handle
    restock:SetPoint("BOTTOMLEFT", below, "TOPLEFT", 0, 1)
    restock:SetPoint("BOTTOMRIGHT", below, "TOPRIGHT", 0, 1)
    restock:SetShown(hud.showRestock ~= false)
    ApplyPosition()
    self:UpdateHUD()
end

-- What's short of its target (and can be got): the Restock strip's count.
function SD:RestockEntries()
    local list = {}
    for _, entry in ipairs(self:AllEntries()) do
        local usable = self:Available(entry)
            or (entry.key == "blinding" and self.db.hud.showBlinding and self:KnowsEntrySpell(entry))
        if usable and self:Shortfall(entry) > 0 then list[#list + 1] = entry end
    end
    return list
end

local function PaintRestock()
    if not (restock and restock:IsShown()) then return end
    local n = #SD:RestockEntries()
    if n > 0 then
        local r, g, b = Style.Accent()
        restock.label:SetText(("Restock (%d)"):format(n))
        restock.label:SetTextColor(r, g, b)
    else
        restock.label:SetText("All stocked")
        restock.label:SetTextColor(1, 1, 1, 0.45)
    end
end

-- The bar's buttons as laid out (for tests).
function SD:BarButtons() return order end

-- The bar's buttons in order, by name (weapon16, flash, shop, instant, ...).
function SD:BarOrder()
    local out = {}
    for i, b in ipairs(order) do
        out[i] = b.entry and b.entry.key or (b.slot and ("weapon" .. b.slot)) or (b == buttons.shop and "shop")
            or (b == buttons.picklock and "picklock") or "?"
    end
    return out
end

-- Counts, colors and timers (safe in combat).
function SD:UpdateHUD()
    if not (bar and bar:IsShown()) then return end
    PaintRestock()
    local r, g, b = Style.Accent()
    local mh, oh = self.db.mainHandPoison, self.db.offHandPoison
    for _, btn in ipairs(order) do
        if btn.entry then
            local entry = btn.entry
            local have = self:Have(entry)
            btn.icon:SetTexture(self:ItemIcon(self:EntryItem(entry)))
            btn.count:SetText(have)
            local low = self:IsLow(entry)
            SetCountColor(btn, have, low)
            btn.setBorder(low and 1 or 0, low and 0.3 or 0, low and 0.3 or 0, 1)
            if entry.isPoison then
                btn.tag:SetText((entry.key == mh and "MH" or "") .. (entry.key == oh and (entry.key == mh and "/OH" or "OH") or ""))
                btn.tag:SetTextColor(r, g, b)
            end
        elseif btn.slot then
            local st = self:WeaponStatus()[btn.slot]
            btn.icon:SetTexture(GetInventoryItemTexture("player", btn.slot) or 134400)
            btn.tag:SetTextColor(r, g, b)
            if st and st.has then
                local mins = math.ceil(st.ms / 60000)
                btn.count:SetText(mins .. "m")
                local soon = st.ms < self.db.expiringMins * 60000
                btn.count:SetTextColor(1, soon and 0.55 or 1, soon and 0.2 or 1)
                btn.icon:SetDesaturated(false)
                btn.setBorder(r, g, b, 0.9)
            else
                btn.count:SetText("none")
                btn.count:SetTextColor(1, 0.25, 0.25)
                btn.icon:SetDesaturated(true)
                btn.setBorder(1, 0.25, 0.25, 1)
            end
        elseif btn == buttons.shop then
            local n = 0
            for _ in pairs(self:ShoppingList()) do n = n + 1 end
            btn.count:SetText(n > 0 and n or "")
            btn.icon:SetDesaturated(n == 0)
            btn.setBorder(0, 0, 0, 1)
        elseif btn == buttons.picklock then
            self:UpdatePickLockButton(btn)
        end
    end
end

-------------------------------------------------------------------------------
-- Right-click menu on the bar: what it shows
-------------------------------------------------------------------------------
function SD:BarMenuItems()
    local hud = self.db.hud
    local function set(key) return function(v) hud[key] = v; SD:Changed("settings") end end
    return {
        { text = "Main and off hand poisons", get = function() return SD:ShowWeaponIcons() end, set = set("showWeapons") },
        { text = "Blinding Powder", get = function() return hud.showBlinding end, set = set("showBlinding") },
        { text = "Vendor button", get = function() return hud.showShop end, set = set("showShop") },
        { text = "Pick Lock button", get = function() return hud.showPickLock ~= false end, set = set("showPickLock") },
        { text = "Restock strip", get = function() return hud.showRestock ~= false end, set = set("showRestock") },
        { text = "Lock the bar", get = function() return hud.locked end, set = set("locked") },
    }
end

function SD:OpenBarMenu(owner)
    if InCombatLockdown() then return end
    local items = self:BarMenuItems()
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            root:CreateTitle("ShadyDealer bar")
            for _, it in ipairs(items) do
                root:CreateCheckbox(it.text, function() return it.get() end, function() it.set(not it.get()) end)
            end
            root:CreateButton("More settings...", function() SD:OpenOptions("Settings", "Tracker Bar") end)
        end)
    else
        self:OpenOptions("Settings", "Tracker Bar")
    end
end

-------------------------------------------------------------------------------
function SD:InitHUD()
    bar = CreateFrame("Frame", "ShadyDealerBar", UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    Style.Panel(bar, 0.75)

    -- Drag strip above the bar while unlocked.
    handle = CreateFrame("Frame", nil, bar)
    handle:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 1)
    handle:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 1)
    handle:SetHeight(12)
    Style.Panel(handle, 0.9)
    local label = Style.Text(handle, 8)
    label:SetPoint("CENTER")
    label:SetText("ShadyDealer")
    Style.OnAccent(function(r, g, b) label:SetTextColor(r, g, b) end)
    handle:EnableMouse(true)
    bar:EnableMouse(true)
    handle:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then SD:OpenBarMenu(handle) end end)
    bar:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then SD:OpenBarMenu(bar) end end)
    handle:SetScript("OnEnter", function(self) Style.Tooltip(self, "ShadyDealer", { "Drag to move the bar.", "Right-click: choose what the bar shows." }) end)
    handle:SetScript("OnLeave", GameTooltip_Hide)
    handle:RegisterForDrag("LeftButton")

    -- Restock strip: one click opens the step-by-step guide for everything you're short on.
    restock = CreateFrame("Button", "ShadyDealerRestock", bar)
    restock:SetHeight(13)
    Style.Panel(restock, 0.9)
    restock.label = Style.Text(restock, 9)
    restock.label:SetPoint("CENTER")
    restock:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    restock:SetScript("OnClick", function(self, button)
        if button == "RightButton" then SD:OpenBarMenu(self) return end
        -- every click works the steps out again from where you are (X or Escape closes them)
        local list = SD:RestockEntries()
        SD:OpenSteps(#list > 0 and list or SD:AllEntries(), "Restock everything")
    end)
    restock:SetScript("OnEnter", function(self)
        local lines = {}
        for _, entry in ipairs(SD:RestockEntries()) do
            lines[#lines + 1] = { SD:ItemName(SD:EntryItem(entry)), ("%d more"):format(SD:Shortfall(entry)) }
        end
        if #lines == 0 then lines[1] = "Everything is at your target." end
        lines[#lines + 1] = "Click: step-by-step guide to get it all, worked out from where you are."
        Style.Tooltip(self, "Restock", lines)
    end)
    restock:SetScript("OnLeave", GameTooltip_Hide)
    handle:SetScript("OnDragStart", function() if not InCombatLockdown() then bar:StartMoving() end end)
    handle:SetScript("OnDragStop", function() bar:StopMovingOrSizing(); SavePosition() end)

    buttons.weapon16 = WeaponButton(16)
    buttons.weapon17 = WeaponButton(17)
    buttons.shop = ShopButton()
    buttons.picklock = Decorate(self:MakePickLockButton(bar))

    -- Secure buttons are made now, never in combat.
    for _, entry in ipairs(SD.POISONS) do buttons[entry.key] = PoisonButton(entry) end
    for _, entry in ipairs(SD.SUPPLIES) do buttons[entry.key] = SupplyButton(entry) end

    self:OnChange(function(why)
        if why == "tick" or why == "bags" then
            if why == "bags" then self:LayoutHUD() else self:UpdateHUD() end
        elseif why == "position" then
            ApplyPosition()
        else
            self:LayoutHUD()
        end
    end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    ev:RegisterEvent("UNIT_INVENTORY_CHANGED")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if layoutPending then SD:LayoutHUD() end
        else
            SD:LayoutHUD()
        end
    end)

    self:LayoutHUD()
end

