"""Syntax-check and smoke-test ShadyDealer under Lua 5.1 with a mocked WoW API.

Usage: venv/python smoke.py <addon folder>
"""
import os, sys
from lupa import lua51

folder = sys.argv[1]
FILES = ["Data.lua", "VendorData.lua", "TaxiData.lua", "Style.lua", "Core.lua", "Vendors.lua", "Arrow.lua", "Alerts.lua", "Route.lua", "Options.lua", "HUD.lua", "Auction.lua", "Extras.lua", "Lockbox.lua", "Steps.lua", "Minimap.lua"]

lua = lua51.LuaRuntime(unpack_returned_tuples=True)

# 1. syntax
bad = False
for f in FILES:
    src = open(os.path.join(folder, f), encoding="utf-8").read()
    ok, err = lua.eval("function(s, n) local f, e = loadstring(s, n) return f ~= nil, e or '' end")(src, "@" + f)
    if not ok:
        print("SYNTAX", err); bad = True
if bad:
    sys.exit(1)
print("syntax ok:", len(FILES), "files")

MOCK = r'''
local unpack = unpack
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
geterrorhandler = function() return function(e) error(e, 0) end end
math.huge = math.huge
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
CANCEL = "Cancel"
SOUNDKIT = { RAID_WARNING = 8959 }
UISpecialFrames = {}
PRINTS = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring(select(i, ...)) end PRINTS[#PRINTS+1] = table.concat(t, " ") end
PlaySound = function() end

-- frames
local Frame = {}
Frame.__index = function(self, k)
    local v = rawget(Frame, k)
    if v then return v end
    if type(k) == "string" and k:match("^%u") then return function() return nil end end
    return nil
end
local nextName = 0
local function NewFrame(kind, name, parent)
    local f = setmetatable({ _kind = kind, _scripts = {}, _attr = {}, _shown = true, _w = 800, _h = 20, _parent = parent }, Frame)
    if name then _G[name] = f end
    return f
end
function Frame:CreateTexture() return NewFrame("Texture") end
function Frame:CreateFontString() return NewFrame("FontString") end
function Frame:SetScript(k, fn) self._scripts[k] = fn end
function Frame:GetScript(k) return self._scripts[k] end
function Frame:HookScript(k, fn) self._scripts[k] = fn end
function Frame:SetAttribute(k, v) self._attr[k] = v end
function Frame:RegisterForClicks(...) self._clicks = { ... } end
function Frame:SetFont(path, size, flags) self._font = { path, size, flags } end
function Frame:GetFont() if self._font then return unpack(self._font) end end
function Frame:SetFrameStrata(s) self._strata = s end
function Frame:EnableMouse(v) self._mouse = v end
function Frame:GetAttribute(k) return self._attr[k] end
function Frame:Show() self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
function Frame:Hide() self._shown = false end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:IsShown() return self._shown end
function Frame:SetSize(w, h) self._w, self._h = w, h end
function Frame:SetWidth(w) self._w = w end
function Frame:SetHeight(h) self._h = h end
function Frame:GetWidth() return self._w end
function Frame:GetHeight() return self._h end
function Frame:GetSize() return self._w, self._h end
function Frame:GetStringWidth() return 60 end
function Frame:GetPoint() return "CENTER", nil, "CENTER", 10, 20 end
function Frame:GetName() return "ShadyDealerOptions" end
function Frame:GetThumbTexture() return NewFrame("Texture") end
function Frame:GetValue() return self._v or 0 end
function Frame:SetValue(v) self._v = v; if self._scripts.OnValueChanged then self._scripts.OnValueChanged(self, v) end end
function Frame:SetText(t) self._text = t end
function Frame:SetRotation(r) self._rot = r end
function Frame:SetPoint(...) self._pt = { ... } end
function Frame:GetLeft() return 100 end
function Frame:GetTop() return 500 end
function Frame:GetText() return self._text end
function Frame:RegisterEvent(e) self._events = self._events or {}; self._events[e] = true end
EVENT_FRAMES = {}
CreateFrame = function(kind, name, parent, template)
    local f = NewFrame(kind, name, parent)
    f._template = template
    if template == "ScrollFrameTemplate" then rawset(f, "ScrollBar", NewFrame("Slider")) end
    EVENT_FRAMES[#EVENT_FRAMES+1] = f
    return f
end
UIParent = NewFrame("Frame")
Minimap = NewFrame("Frame", "Minimap")
function Frame:GetParent() return self._parent end
function Frame:GetCenter() return self._cx or 100, self._cy or 100 end
GetCursorPosition = function() return 200, 100 end
function Frame:GetEffectiveScale() return 1 end
UIErrorsFrame = NewFrame("Frame")
GameTooltip = NewFrame("GameTooltip")
GameTooltip_Hide = function() end
MerchantFrame = NewFrame("Frame")
StaticPopupDialogs = {}
StaticPopup_Show = function() end

function FireEvent(event, ...)
    for _, f in ipairs(EVENT_FRAMES) do
        if f._events and f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
    end
end

-- timers run at once
C_Timer = { After = function(_, fn) fn() end, NewTicker = function(_, fn) TICK = fn return {} end }

-- game state
BAGS = { [5140] = 3, [2928] = 2, [3371] = 1, [6947] = 4, [6949] = 0 }
LEVEL = 30
UnitName = function() return "Mainrogue" end
BANK = {}
C_Item = {
    GetItemCount = function(id, bank) return (BAGS[id] or 0) + (bank and BANK[id] or 0) end,
    GetItemNameByID = function(id) return nil end,
    GetItemIconByID = function(id) return 1000 + id end,
    RequestLoadItemDataByID = function() end,
    GetItemInfoInstant = function(id) return id, "", "", "", 0, 2 end,
}
C_AddOns = { GetAddOnMetadata = function() return "1.0.0" end }
C_CurrencyInfo = { GetCoinTextureString = function(c) return c .. "c" end }
UnitClass = function() return "Rogue", "ROGUE" end
UnitLevel = function() return LEVEL end
UnitFactionGroup = function() return "Horde" end
UnitIsDeadOrGhost = function() return false end
IsPlayerSpell = function(id) return id == 1856 or id == 2094 or id == 8681 or id == 8687 end
InCombatLockdown = function() return false end
IsLoggedIn = function() return true end
IsShiftKeyDown = function() return false end
GetTime = function() return 1000 end
GetMoney = function() return 500000 end
FACING = 0
GetPlayerFacing = function() return FACING end
GetInventoryItemID = function(_, slot) return 1234 end
GetInventoryItemTexture = function() return 555 end
GetWeaponEnchantInfo = function() return true, 120000, 40, 1, false, 0, 0, 0 end

-- map: Orgrimmar 1454, Durotar 1411 on continent 1
C_Map = {
    GetBestMapForUnit = function() return 1454 end,
    GetPlayerMapPosition = function() return { x = 0.5, y = 0.5 } end,
    GetWorldPosFromMapPos = function(map, pos)
        local cont = (map == 1454 or map == 1411 or map == 1413) and 1 or 0
        return cont, { x = map * 10 + pos.x * 1000, y = pos.y * 1000 }
    end,
    GetMapInfo = function(map) return { name = "Map" .. map } end,
    CanSetUserWaypointOnMap = function() return true end,
    SetUserWaypoint = function(p) WAYPOINT = p end,
    GetUserWaypointHyperlink = function() return "|Hworldmap|h[pin]|h" end,
}
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
CreateVector2D = function(x, y) return { x = x, y = y } end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
C_TradeSkillUI = {
    IsTradeSkillReady = function() return true end,
    CraftRecipe = function(id, n) CRAFTED = { id, n } end,
    GetRecipeInfo = function() return nil end,
}

-- merchant sells Flash Powder and Dust of Decay
MERCHANT = { 5140, 2928, 3371, 9999 }
GetMerchantNumItems = function() return #MERCHANT end
GetMerchantItemID = function(i) return MERCHANT[i] end
GetMerchantItemInfo = function(i) return "x", 1, 25, 1, -1 end
GetMerchantItemMaxStack = function() return 20 end
BOUGHT = {}
BuyMerchantItem = function(i, n) BOUGHT[#BOUGHT+1] = { MERCHANT[i], n or 1 } end
SlashCmdList = {}
'''

lua.execute(MOCK)
# run each file as WoW does: (addonName, addonTable) varargs
ns = lua.table()
for f in FILES:
    src = open(os.path.join(folder, f), encoding="utf-8").read()
    chunk = lua.eval("function(s, n) return assert(loadstring(s, n)) end")(src, "@" + f)
    chunk("ShadyDealer", ns)

TEST = r'''
local SD = ShadyDealer
FireEvent("ADDON_LOADED", "ShadyDealer")
IsInInstance = IsInInstance or function() return false, "none" end
FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD")
assert(SD.isRogue, "rogue")
assert(ShadyDealerBar, "bar made")
-- minimap button: a named button on the Minimap, as EllesmereUI's collector needs
local mb = ShadyDealerMinimapButton
assert(mb and mb._kind == "Button" and mb:GetParent() == Minimap, "minimap button on Minimap")
assert(mb._w >= 20, "wide enough for EllesmereUI to collect")
assert(mb:IsShown(), "shown")
mb._scripts.OnDragStart(mb); mb._scripts.OnUpdate(); mb._scripts.OnDragStop(mb)
assert(SD.db.minimap.angle == 0, "drag sets angle " .. tostring(SD.db.minimap.angle))
mb._scripts.OnClick(mb, "LeftButton")
assert(ShadyDealerOptions and ShadyDealerOptions:IsShown(), "left-click opens window")
ShadyDealerOptions:Hide()
SD.db.minimap.hide = true; SD:Changed("settings")
assert(not mb:IsShown(), "hidden by setting")
SD.db.minimap.hide = false; SD:Changed("settings")
assert(mb:IsShown(), "shown again")
ShadyDealer_OnAddonCompartmentClick(nil, "LeftButton")
ShadyDealerOptions:Hide()

-- stock
local inst = SD.BY_KEY.instant
local rank = SD:BestRank(inst)
assert(rank.item == 6949, "best instant rank learned: " .. tostring(rank.item))
assert(SD:Have(inst) == 0, "ignore lower ranks")
SD.db.ignoreLowerRanks = false
assert(SD:Have(inst) == 4, "count all ranks")
SD.db.ignoreLowerRanks = true

local list = SD:ShoppingList()
assert(list[5140] == 17, "flash powder need " .. tostring(list[5140]))
-- instant II: 20 short * 3 dust = 60 - 2 in bags = 58; leaded vials 20
assert(list[2928] == 58, "dust " .. tostring(list[2928]))
assert(list[3372] == 20, "leaded vials " .. tostring(list[3372]))
assert(list[3818] == nil, "blinding powder recipe not learned " .. tostring(list[3818]))
assert(SD:BestRank(SD.BY_KEY.deadly) == nil, "deadly not learned")
-- with no recipe data at all, guess by level
local saved = IsPlayerSpell
IsPlayerSpell = function(id) return id == 1856 or id == 2094 end
LEVEL = 40
assert(SD:BestRank(SD.BY_KEY.blinding).item == 5530, "level guess blinding")
assert(SD:BestRank(SD.BY_KEY.deadly).item == 2893, "level guess deadly II")
IsPlayerSpell, LEVEL = saved, 30

-- vendors
local v = SD:FindVendors({ 5140 })
assert(#v > 0, "found vendors")
for _, e in ipairs(v) do assert(SD.VENDORS[e.npc][3] ~= "A", "no alliance vendors for horde") end
SD:GoToBestVendor()
assert(WAYPOINT, "waypoint set")
-- the arrow pops up and points at the vendor
assert(ShadyDealerArrow and ShadyDealerArrow:IsShown(), "arrow shown")
local t = SD:ArrowTarget()
assert(t and t.name, "arrow has a target")
SD:UpdateArrow()
local rot = ShadyDealerArrow.arrow._rot
assert(type(rot) == "number", "arrow rotated")
-- turning the player turns the arrow the other way
FACING = 1
SD:UpdateArrow()
assert(math.abs((rot - 1) - ShadyDealerArrow.arrow._rot) < 1e-9, "arrow follows facing")
FACING = 0
assert(ShadyDealerArrow.distance._text:match("yd"), "distance shown: " .. tostring(ShadyDealerArrow.distance._text))
-- standing on the vendor: arrived, then the window closes itself
local savedPos = SD.PlayerWorldPos
SD.PlayerWorldPos = function() return t.cont, t.wx + 2, t.wy end
SD:UpdateArrow()
assert(ShadyDealerArrow.distance._text == "You're here", "arrived")
assert(not ShadyDealerArrow:IsShown(), "closed after arriving")
SD.PlayerWorldPos = savedPos
-- other continent
SD:WaypointForItem(5140)
SD.PlayerWorldPos = function() return 99, 0, 0 end
SD:UpdateArrow()
assert(ShadyDealerArrow.distance._text == "Other continent", "other continent")
SD.PlayerWorldPos = savedPos
SlashCmdList.SHADYDEALER("arrow")
assert(not ShadyDealerArrow:IsShown(), "/sd arrow hides it")
SD.db.arrow.shown = false
SD:GoToBestVendor()
assert(not ShadyDealerArrow:IsShown(), "setting off: no arrow")
SD.db.arrow.shown = true

-- merchant: total cost under 10g cap buys at once
SD:OnMerchantShow()
assert(#BOUGHT >= 2, "bought " .. #BOUGHT)
-- vials listed in bundles of 5 (25 copper the bundle): buy exactly what's needed, priced per vial
do
    local savedInfo, savedList, savedRS = GetMerchantItemInfo, SD.ShoppingList, SD.RestockerWillBuy
    GetMerchantItemInfo = function(i)
        if MERCHANT[i] == 3371 then return "Empty Vial", 1, 25, 5, -1 end
        return "x", 1, 25, 1, -1
    end
    SD.RestockerWillBuy = nil
    SD.ShoppingList = function() return { [3371] = 3, [5140] = 45 } end
    local plan, total = SD:PlanPurchase()
    local vial, flash
    for _, p in ipairs(plan) do if p.item == 3371 then vial = p elseif p.item == 5140 then flash = p end end
    assert(vial and vial.count == 3 and vial.cost == 15, "3 vials, not a bundle of 5, at 5c each")
    assert(flash and flash.count == 45 and flash.cost == 45 * 25 and total == 15 + 45 * 25, "single items as before")
    for k in pairs(BOUGHT) do BOUGHT[k] = nil end
    SD:BuyPlan(plan)
    local got = {}
    for _, b in ipairs(BOUGHT) do got[b[1]] = (got[b[1]] or "") .. b[2] .. "," end
    assert(got[3371] == "3,", "asked the vendor for 3 vials: " .. tostring(got[3371]))
    assert(got[5140] == "20,20,5,", "a stack at a time: " .. tostring(got[5140]))
    GetMerchantItemInfo, SD.ShoppingList, SD.RestockerWillBuy = savedInfo, savedList, savedRS
end

-- crafting
SD:Craft(inst)
assert(CRAFTED == nil, "no reagents -> no craft")
assert(SD:StepsOpen(), "no reagents -> the step-by-step guide opens")
SD:CloseSteps()
BAGS[2928], BAGS[3372] = 9, 2
SD:Craft(inst)
assert(CRAFTED == nil and SD:StepsOpen(), "some reagents: guide, not a craft")
SD:CloseSteps()
SD:Craft(inst, true)
assert(CRAFTED and CRAFTED[1] == 8687 and CRAFTED[2] == 2, "crafted 2 instant II (from the guide)")

-- alerts and weapons
SD:CheckStock()
SD:CheckWeapons()
TICK()

-- options in stand-alone mode (no EllesmereUI)
SlashCmdList.SHADYDEALER("")
assert(ShadyDealerOptions and ShadyDealerOptions:IsShown(), "window shown")
for _, mod in ipairs({ {"Supplies", "Stock"}, {"Supplies", "Poisons"}, {"Vendors", "Nearest Vendor"},
                       {"Vendors", "Auto Buy"}, {"Settings", "Alerts"}, {"Settings", "Tracker Bar"} }) do
    SD:OpenOptions(mod[1], mod[2])
end
-- the window is ShadyDealer's own; /shady again closes it
assert(EllesmereUI == nil)
SlashCmdList.SHADYDEALER("")
assert(not ShadyDealerOptions:IsShown(), "second /shady closes")
SlashCmdList.SHADYDEALER("")
assert(ShadyDealerOptions:IsShown(), "third /shady opens")
-- with EllesmereUI present, still our window, with its accent color
EllesmereUI = { GetAccentColor = function() return 0.1, 0.8, 0.6 end }
ShadyDealerOptions:Hide()
SD:OpenOptions("Supplies", "Poisons")
assert(ShadyDealerOptions:IsShown(), "own window with EUI loaded")
local r = SD.Style.Accent()
assert(r == 0.1, "uses EUI accent")
EllesmereUI = nil
SlashCmdList.SHADYDEALER("list")
SlashCmdList.SHADYDEALER("vendor")
SlashCmdList.SHADYDEALER("bar")
SlashCmdList.SHADYDEALER("bar")
SD:ResetSettings()
-- open items (Dec 12): bar grid, highest rank, EllesmereUI poison reminder
SD:LayoutHUD()
local hud = SD.db.hud
-- Dec 19: 5 across; everything else on top, the poisons on a row of their own below
assert(hud.columns == 5, "5 icons per row by default")
assert((ShadyDealerBar._h - hud.spacing) % (hud.iconSize + hud.spacing) == 0, "whole rows")
assert(ShadyDealerBar._w <= 5 * (hud.iconSize + hud.spacing) + hud.spacing, "at most 5 icons wide: " .. ShadyDealerBar._w)
assert(hud.point == "TOPLEFT" and hud.x == 100 and hud.y == 500, "saved by its top-left corner")
local function Rows()
    local top, low, firstPoisonX = -math.huge, math.huge, nil
    local poisons, others = 0, 0
    for _, b in ipairs(SD:BarButtons()) do
        local y = b._pt[5]
        if b.entry and b.entry.isPoison then
            poisons = poisons + 1
            low = math.min(low, -y); firstPoisonX = firstPoisonX or b._pt[4]
            top = top
        else
            others = others + 1
            top = math.max(top, -y)
        end
    end
    return top, low, firstPoisonX, poisons, others
end
local top, low, px, np, no = Rows()
assert(np > 0 and no > 0, "both kinds on the bar")
assert(low > top and px == hud.spacing, "poisons start their own row, below the rest")
hud.columns = 12; SD:LayoutHUD()
top, low, px = Rows()
assert(low > top and px == hud.spacing and ShadyDealerBar._h == 2 * (hud.iconSize + hud.spacing) + hud.spacing,
    "even with room for all: supplies on top, poisons below")
hud.columns = 5; SD:LayoutHUD()
-- all five poisons fill the bottom row
do
    local savedT = {}
    local savedL = {}
    for _, p in ipairs(SD.POISONS) do
        savedT[p.key] = SD.db.targets[p.key]; SD.db.targets[p.key] = 10
        savedL[p.key] = SD.char.learned[p.ranks[1].recipe]; SD.char.learned[p.ranks[1].recipe] = true
    end
    local savedLvl = LEVEL; LEVEL = 60
    SD:LayoutHUD()
    local _, _, _, n = Rows()
    local ok = true
    local y
    for _, b in ipairs(SD:BarButtons()) do
        if b.entry and b.entry.isPoison then y = y or b._pt[5]; ok = ok and b._pt[5] == y end
    end
    assert(n == 5 and ok, "five poisons in one row: " .. n)
    LEVEL = savedLvl
    for k, v in pairs(savedT) do SD.db.targets[k] = v end
    for _, p in ipairs(SD.POISONS) do SD.char.learned[p.ranks[1].recipe] = savedL[p.key] end
    SD:LayoutHUD()
end
-- poison buttons apply the highest rank you carry
local savedBags = {}
for k, v in pairs(BAGS) do savedBags[k] = v end
for _, r in ipairs(SD.BY_KEY.instant.ranks) do BAGS[r.item] = nil end
BAGS[SD.BY_KEY.instant.ranks[1].item] = 3
SD:LayoutHUD()
assert(SD:ApplyItem(SD.BY_KEY.instant) == SD.BY_KEY.instant.ranks[1].item, "apply the rank you carry")
assert(ShadyDealerPoison_instant:GetAttribute("macrotext1"):find("item:" .. SD.BY_KEY.instant.ranks[1].item), "macro uses it")
-- the game runs secure buttons on the press when ActionButtonUseKeyDown is on (the default): listen for both
do
    local pb, seen = ShadyDealerPoison_instant, {}
    for _, c in ipairs(pb._clicks or {}) do seen[c] = true end
    assert(seen.AnyUp and seen.AnyDown, "poison buttons fire on press and on release")
    local crafted, savedCraftFn = 0, SD.Craft
    SD.Craft = function() crafted = crafted + 1 end
    pb._scripts.PostClick(pb, "MiddleButton", true)
    pb._scripts.PostClick(pb, "MiddleButton", false)
    SD.Craft = savedCraftFn
    assert(crafted == 1, "middle-click makes more once, not on both press and release")
end
for k in pairs(BAGS) do BAGS[k] = nil end
for k, v in pairs(savedBags) do BAGS[k] = v end
-- recipes seen in the Poisons window are remembered, and crafting uses the highest
local deadly = SD.BY_KEY.deadly
assert(SD:BestRank(deadly) == nil, "deadly unknown before the scan")
local savedInfo = C_TradeSkillUI.GetRecipeInfo
C_TradeSkillUI.GetRecipeInfo = function(id)
    if id == deadly.ranks[1].recipe or id == deadly.ranks[2].recipe then return { learned = true } end
    return nil
end
SD:ScanRecipes()
C_TradeSkillUI.GetRecipeInfo = savedInfo
assert(SD:BestRank(deadly) == deadly.ranks[2], "highest learned rank remembered after the window closes")
local crafted
local savedCraft = C_TradeSkillUI.CraftRecipe
C_TradeSkillUI.CraftRecipe = function(recipe, n) crafted = recipe end
for reagent, per in pairs(deadly.ranks[2].reagents) do BAGS[reagent] = per * 5 end
SD:Craft(deadly, true)
assert(crafted == deadly.ranks[2].recipe, "crafts the highest rank: " .. tostring(crafted))
-- Dec 19: Cooking open: a poison switches the window to Poisons instead of crafting there
do
    local open, opened = { professionID = 185, professionName = "Cooking" }, nil
    local savedBase, savedByRecipe, savedOpen = C_TradeSkillUI.GetBaseProfessionInfo,
        C_TradeSkillUI.GetProfessionInfoByRecipeID, C_TradeSkillUI.OpenTradeSkill
    C_TradeSkillUI.GetBaseProfessionInfo = function() return open end
    C_TradeSkillUI.GetProfessionInfoByRecipeID = function(id)
        if id == 9513 then return { professionID = 185, professionName = "Cooking" } end
        return { professionID = 40, professionName = "Poisons" }
    end
    C_TradeSkillUI.OpenTradeSkill = function(line) opened = line end
    crafted = nil
    SD:Craft(deadly, true)
    assert(not crafted and opened == 40, "Cooking open: opens Poisons, no craft: " .. tostring(opened))
    assert(PRINTS[#PRINTS]:find("Opened Poisons"), "says so: " .. tostring(PRINTS[#PRINTS]))
    -- Poisons now open: it crafts
    open = { professionID = 40, professionName = "Poisons" }
    SD:Craft(deadly, true)
    assert(crafted == deadly.ranks[2].recipe, "Poisons open: crafts")
    -- Thistle Tea with Poisons open: switches to Cooking
    local tea = SD.BY_KEY.thistle
    local savedSpell = IsPlayerSpell
    IsPlayerSpell = function(id) return id == 2550 or savedSpell(id) end
    SD.char.learned[9513] = true
    SD.db.targets.thistle = 5
    BAGS[2452], BAGS[159] = 5, 5
    crafted, opened = nil, nil
    SD:Craft(tea, true)
    assert(not crafted and opened == 185, "Poisons open: tea opens Cooking: " .. tostring(opened))
    open = { professionID = 185, professionName = "Cooking" }
    SD:Craft(tea, true)
    assert(crafted == 9513, "Cooking open: cooks the tea")
    IsPlayerSpell = savedSpell
    SD.char.learned[9513] = nil
    SD.db.targets.thistle = 0
    C_TradeSkillUI.GetBaseProfessionInfo, C_TradeSkillUI.GetProfessionInfoByRecipeID, C_TradeSkillUI.OpenTradeSkill =
        savedBase, savedByRecipe, savedOpen
end
C_TradeSkillUI.CraftRecipe = savedCraft
for k in pairs(BAGS) do BAGS[k] = nil end
for k, v in pairs(savedBags) do BAGS[k] = v end
wipe(SD.char.learned)
-- weapon alerts start off when EllesmereUI's buff reminders cover poisons
assert(SD:WeaponAlert("alertMissingPoison") == true, "on without EllesmereUI reminders")
local savedEUI = EllesmereUI
EllesmereUI = EllesmereUI or {}
local abr = { svName = "EllesmereUIAuraBuffRemindersDB", profile = { forever = { weaponImbue = true }, display = {} } }
EllesmereUI.Lite = { _dbRegistry = { abr } }
C_AddOns.IsAddOnLoaded = function(name) return name == "EllesmereUIAuraBuffReminders" end
assert(SD:WeaponAlert("alertMissingPoison") == false and SD:WeaponAlert("alertExpiring") == false, "off when EllesmereUI reminds")
SD.db.alertExpiring = true
assert(SD:WeaponAlert("alertExpiring") == true, "your own choice wins")
SD.db.alertExpiring = nil
abr.profile.display.remindersEnabled = false
assert(SD:WeaponAlert("alertMissingPoison") == true, "on when EllesmereUI reminders are off")
abr.profile.display.remindersEnabled = nil; abr.profile.forever.weaponImbue = false
assert(SD:WeaponAlert("alertMissingPoison") == true, "on when EllesmereUI's poison reminder is off")
EllesmereUI = savedEUI
C_AddOns.IsAddOnLoaded = nil
-- old saved settings: the plain "on" weapon alerts become automatic
SD.db.schema = nil; SD.db.alertMissingPoison = true; SD.db.alertExpiring = false
SD:InitDB()
assert(SD.db.alertMissingPoison == nil and SD.db.alertExpiring == false and SD.db.schema == 7, "settings upgrade")
-- version 5: "low" moves from a quarter to half the target, unless it was changed on purpose
SD.db.schema = 4; SD.db.warnPct = 25
SD:InitDB()
assert(SD.db.warnPct == 50 and SD.db.schema == 7, "low becomes half the target")
SD.db.schema = 4; SD.db.warnPct = 40
SD:InitDB()
assert(SD.db.warnPct == 40, "a chosen percentage is kept")
SD.db.warnPct = 50

-- Dec 12 round 2: bar menu with the MH/OH switch, Blinding Powder at the Auction House
local blind = SD.BY_KEY.blinding
local hud = SD.db.hud
assert(hud.showWeapons == nil and SD:ShowWeaponIcons() == true, "MH/OH icons shown without EllesmereUI reminders")
local savedEUI2 = EllesmereUI
EllesmereUI = EllesmereUI or {}
EllesmereUI.Lite = { _dbRegistry = { { svName = "EllesmereUIAuraBuffRemindersDB", profile = { forever = { weaponImbue = true }, display = {} } } } }
C_AddOns.IsAddOnLoaded = function(name) return name == "EllesmereUIAuraBuffReminders" end
assert(SD:ShowWeaponIcons() == false, "MH/OH icons off by default when EllesmereUI reminds")
-- the bar's right-click menu
local menuItems = {}
MenuUtil = { CreateContextMenu = function(owner, gen)
    local root = {
        CreateTitle = function() end,
        CreateCheckbox = function(_, text, isSel, setSel) menuItems[text] = { isSel = isSel, set = setSel } end,
        CreateButton = function() end,
    }
    gen(owner, root)
end }
SD:OpenBarMenu(ShadyDealerBar)
local mh = menuItems["Main and off hand poisons"]
assert(mh and mh.isSel() == false, "menu shows MH/OH off")
mh.set()
assert(hud.showWeapons == true and SD:ShowWeaponIcons() == true, "menu switches MH/OH on and it sticks")
mh.set()
assert(SD:ShowWeaponIcons() == false, "and off again")
assert(menuItems["Blinding Powder"] and menuItems["Blinding Powder"].isSel() == true, "Blinding Powder in the menu, on")
EllesmereUI = savedEUI2
C_AddOns.IsAddOnLoaded = nil
MenuUtil = nil
hud.showWeapons = nil
-- Blinding Powder shows on the bar even before it's learned
assert(SD:Available(blind) == false, "blinding recipe not learned here")
SD:LayoutHUD()
assert(SD:Target(blind) == 10, "blinding target")
local function blindOnBar()
    for _, b in ipairs(SD:BarButtons()) do if b.entry == blind then return true end end
    return false
end
assert(blindOnBar(), "Blinding Powder on the bar when Blind is known")
-- without Blind, no Blinding Powder icon and it isn't counted for Restock
do
    local savedSpell = IsPlayerSpell
    IsPlayerSpell = function(id) return id ~= 2094 and savedSpell(id) end
    SD:LayoutHUD()
    assert(not blindOnBar(), "no Blinding Powder icon without Blind")
    for _, e in ipairs(SD:RestockEntries()) do assert(e ~= blind, "no Blinding Powder restock without Blind") end
    IsPlayerSpell = savedSpell
    SD:LayoutHUD()
end
-- at the Auction House: open the Fadeleaf buy page with the amount filled in
local selected, qtySet
local buyFrame = CreateFrame("Frame")
buyFrame:Hide()
buyFrame.BuyDisplay = { SetQuantitySelected = function(_, n) qtySet = n end, GetQuantitySelected = function() return qtySet end }
AuctionHouseFrame = CreateFrame("Frame")
AuctionHouseFrame.CommoditiesBuyFrame = buyFrame
function AuctionHouseFrame:SelectBrowseResult(r) selected = r.itemKey.itemID; buyFrame:Show() end
C_AuctionHouse = { MakeItemKey = function(id) return { itemID = id } end, GetNumCommoditySearchResults = function() return 3 end }
assert(SD:IsAuctionHouseOpen(), "auction house open")
local savedBags2 = {}
for k, v in pairs(BAGS) do savedBags2[k] = v end
BAGS[5530], BAGS[3818] = 2, 1
-- want 10, have 2: 8 more = 3 crafts (makes 9, 1 extra), 1 Fadeleaf in bags -> buy 2
assert(SD:ReagentsToBuy(blind)[3818] == 2, "fadeleaf to buy: " .. tostring(SD:ReagentsToBuy(blind)[3818]))
SD:ShopForEntry(blind)
assert(selected == 3818, "opened Fadeleaf: " .. tostring(selected))
assert(qtySet == 2, "amount filled in: " .. tostring(qtySet))
-- enough already: nothing opened
selected, qtySet = nil, nil
BAGS[5530] = 10
SD:ShopForEntry(blind)
assert(selected == nil, "nothing to buy when stocked")
-- old window without the modern buy page: search by name instead
BAGS[5530] = 0
local searched
AuctionHouseFrame.CommoditiesBuyFrame = false
AuctionHouseFrame.SearchBar = { SetSearchText = function(_, t) searched = t end, StartSearch = function() end }
SD:ShopForEntry(blind)
assert(searched == SD:ItemName(3818), "searched by name: " .. tostring(searched))
AuctionHouseFrame:Hide()
assert(not SD:IsAuctionHouseOpen(), "closed")
AuctionHouseFrame, C_AuctionHouse = nil, nil
for k in pairs(BAGS) do BAGS[k] = nil end
for k, v in pairs(savedBags2) do BAGS[k] = v end
-- settings upgrade to version 3
SD.db.schema = 2; SD.db.hud.showWeapons = true
SD:InitDB()
assert(SD.db.hud.showWeapons == nil and SD.db.schema == 7, "MH/OH setting upgrade")
-- Dec 12 round 3: type a number into a slider's box
do
    local W = SD.Style.Widgets
    local val = 10
    local cfg = { type = "slider", text = "Test", min = 0, max = 100, step = 1, typeMax = 1000,
        getValue = function() return val end, setValue = function(v) val = v end }
    W:DualRow(CreateFrame("Frame"), 0, cfg, {})
    local box = cfg._box
    assert(box and box:GetText() == "10", "box shows the value")
    box:SetText("42"); box._scripts.OnEditFocusLost(box)
    assert(val == 42 and cfg._slider:GetValue() == 42, "typed 42 sets it and moves the slider")
    box:SetText("500"); box._scripts.OnEditFocusLost(box)
    assert(val == 500 and box:GetText() == "500", "typed past the slider's end (up to typeMax)")
    assert(cfg._slider:GetValue() == 100, "slider sits at its end")
    box:SetText("99999"); box._scripts.OnEditFocusLost(box)
    assert(val == 1000, "clamped to typeMax: " .. val)
    box:SetText(""); box._scripts.OnEditFocusLost(box)
    assert(val == 1000 and box:GetText() == "1000", "empty box puts the value back")
    box:SetText("7"); box._scripts.OnEscapePressed(box)
    assert(val == 1000, "Escape cancels")
    cfg._slider:SetValue(30)
    assert(val == 30 and box:GetText() == "30", "slider still works")
    local v2 = 50
    local cfg2 = { type = "slider", text = "Scale", min = 50, max = 200, step = 5,
        getValue = function() return v2 end, setValue = function(v) v2 = v end }
    W:DualRow(CreateFrame("Frame"), 0, cfg2, {})
    cfg2._box:SetText("333"); cfg2._box._scripts.OnEditFocusLost(cfg2._box)
    assert(v2 == 200, "no typeMax: clamped to the slider's end")
    cfg2._box:SetText("12"); cfg2._box._scripts.OnEditFocusLost(cfg2._box)
    assert(v2 == 50, "clamped to the minimum")
    cfg2._box:SetText("103"); cfg2._box._scripts.OnEditFocusLost(cfg2._box)
    assert(v2 == 105, "rounded to the step: " .. v2)
    cfg2._box._scripts.OnEditFocusGained(cfg2._box)
    assert(SD.Style.typing == true, "typing flag while focused")
    cfg2._box._scripts.OnEditFocusLost(cfg2._box)
    assert(SD.Style.typing == false, "cleared after")
end
-- Dec 12 round 4: the step-by-step guide
do
    local inst = SD.BY_KEY.instant
    local savedBags3 = {}
    for k, v in pairs(BAGS) do savedBags3[k] = v end
    for k in pairs(BAGS) do BAGS[k] = nil end
    SD.db.targets.instant = 20
    -- no instant poison, no reagents: buy at a vendor, then make 20
    local steps = SD:PlanSteps({ inst })
    assert(steps[1].kind == "vendor" and steps[1].place and steps[1].place.name, "step 1: a vendor")
    local rank = SD:BestRank(inst)
    for reagent, per in pairs(rank.reagents) do
        local got = 0
        for _, st in ipairs(steps) do if st.items and st.items[reagent] then got = got + st.items[reagent] end end
        assert(got == per * 20, "buys all the reagents: " .. reagent .. " " .. got)
    end
    assert(steps[#steps].kind == "craft" and steps[#steps].count == 20, "last step: make 20")
    -- open it from a craft click
    SD:Craft(inst)
    assert(SD:StepsOpen() and ShadyDealerSteps:IsShown(), "guide window open")
    assert(ShadyDealerSteps.title:GetText():find("Restock"), "titled")
    assert(ShadyDealerSteps.arrow:IsShown(), "arrow for a vendor step")
    SD:UpdateStepArrow()
    assert(ShadyDealerSteps.distance:GetText():find("yd"), "distance shown: " .. tostring(ShadyDealerSteps.distance:GetText()))
    assert(WAYPOINT, "vendor marked on the map")
    -- buying the reagents ticks the vendor step off and leaves the craft step
    for reagent, per in pairs(rank.reagents) do BAGS[reagent] = per * 20 end
    SD:Changed("bags")
    local now, done = SD:CurrentSteps()
    assert(#done >= 1 and now[1].kind == "craft", "vendor step done, now craft")
    assert(not ShadyDealerSteps.arrow:IsShown() and ShadyDealerSteps.icon:IsShown(), "item icon on the craft step")
    CRAFTED = nil
    SD:DoStep(now[1])
    assert(CRAFTED and CRAFTED[2] == 20, "craft step makes 20")
    -- made them: done
    BAGS[rank.item] = 20
    SD:Changed("bags")
    now = SD:CurrentSteps()
    assert(now[1].kind == "done", "all set")
    SD:DoStep(now[1])
    assert(not SD:StepsOpen(), "close")
    -- Blinding Powder not learned, no Fadeleaf: Auction House step to the nearest auctioneer, then learn
    local blind = SD.BY_KEY.blinding
    steps = SD:PlanSteps({ blind })
    -- not learned: the trainer first, then the Auction House, then making it
    assert(steps[1].kind == "learn" and steps[1].place and SD.VENDORS[steps[1].place.npc][2] == "Rogue Trainer", "learn at the nearest rogue trainer")
    table.remove(steps, 1)
    assert(steps[1].kind == "auction" and steps[1].items[3818] == 4, "auction step: 4 Fadeleaf for 10 powder (12 made)")
    assert(steps[1].place and steps[1].place.name:find("Auctioneer"), "nearest auctioneer: " .. tostring(steps[1].place and steps[1].place.name))
    assert(SD.VENDORS[steps[1].place.npc][3] ~= "A", "a Horde or neutral auctioneer")
    assert(steps[2].kind == "craft", "then make it")
    -- at the Auction House the step's button fills in the amount
    local sel, q
    local bf = CreateFrame("Frame"); bf:Hide()
    bf.BuyDisplay = { SetQuantitySelected = function(_, n) q = n end, GetQuantitySelected = function() return q end }
    AuctionHouseFrame = CreateFrame("Frame"); AuctionHouseFrame.CommoditiesBuyFrame = bf
    function AuctionHouseFrame:SelectBrowseResult(r) sel = r.itemKey.itemID; bf:Show() end
    C_AuctionHouse = { MakeItemKey = function(id) return { itemID = id } end, GetNumCommoditySearchResults = function() return 1 end }
    SD:DoStep(steps[1])
    assert(sel == 3818 and q == 4, "auction step fills in 4 Fadeleaf")
    AuctionHouseFrame, C_AuctionHouse = nil, nil
    -- everything at once
    SlashCmdList.SHADYDEALER("steps")
    assert(SD:StepsOpen() and ShadyDealerSteps.title:GetText() == "Restock everything", "/sd steps")
    SlashCmdList.SHADYDEALER("steps")
    assert(SD:StepsOpen(), "/sd steps again works it out again (X or Escape closes it)")
    SD:CloseSteps()
    -- switched off: a craft click just reports, no guide
    SD.db.steps.enabled = false
    SD:Craft(inst)
    assert(not SD:StepsOpen(), "guide off")
    SD.db.steps.enabled = true
    for k in pairs(BAGS) do BAGS[k] = nil end
    for k, v in pairs(savedBags3) do BAGS[k] = v end
end
-- Dec 13: the Restock strip on top of the bar
do
    local savedBags4 = {}
    for k, v in pairs(BAGS) do savedBags4[k] = v end
    for k in pairs(BAGS) do BAGS[k] = nil end
    SD.db.hud.locked = false
    SD:LayoutHUD()
    assert(ShadyDealerRestock:IsShown(), "restock strip shown")
    local n = #SD:RestockEntries()
    assert(n > 0 and ShadyDealerRestock.label:GetText() == ("Restock (%d)"):format(n), "counts what's short: " .. tostring(ShadyDealerRestock.label:GetText()))
    ShadyDealerRestock._scripts.OnClick(ShadyDealerRestock, "LeftButton")
    assert(SD:StepsOpen() and ShadyDealerSteps.title:GetText() == "Restock everything", "click opens the guide for everything")
    -- Dec 17: the guide picks its stops from where you are, every click and every new zone
    local vi, first
    for i, st in ipairs(SD:CurrentSteps()) do if st.kind == "vendor" then vi, first = i, st; break end end
    assert(first and first.place, "a vendor step")
    local wanted = 0
    for _ in pairs(first.items) do wanted = wanted + 1 end
    local ids = {}
    for id in pairs(first.items) do ids[#ids + 1] = id end
    local other
    for _, v in ipairs(SD:FindVendors(ids)) do
        if v.npc ~= first.place.npc and v.count == wanted then other = v; break end
    end
    assert(other, "another vendor sells the same")
    local cont, wp = C_Map.GetWorldPosFromMapPos(other.map, CreateVector2D(other.x / 100, other.y / 100))
    local savedPos2 = SD.PlayerWorldPos
    SD.PlayerWorldPos = function() return cont, wp.x + 1, wp.y end
    local wp0 = WAYPOINT
    FireEvent("ZONE_CHANGED_NEW_AREA")
    local now, done = SD:CurrentSteps()
    assert(now[vi].place.npc == other.npc, "new zone: nearest vendor picked again")
    assert(#done == 0, "a stop swapped for a nearer one isn't ticked off")
    if vi == 1 then assert(WAYPOINT ~= wp0, "the map waypoint moves to it") end
    SD.PlayerWorldPos = savedPos2
    ShadyDealerRestock._scripts.OnClick(ShadyDealerRestock, "LeftButton")
    assert(SD:StepsOpen() and SD:CurrentSteps()[vi].place.npc == first.place.npc, "click again: worked out again from where you are")
    SD:CloseSteps()
    assert(not SD:StepsOpen(), "X closes it")
    SD.db.hud.locked = true; SD:LayoutHUD()
    assert(ShadyDealerRestock:IsShown() and ShadyDealerRestock._pt[2] == ShadyDealerBar, "locked: sits right on the bar")
    SD.db.hud.locked = false
    SD.db.hud.showRestock = false; SD:LayoutHUD()
    assert(not ShadyDealerRestock:IsShown(), "switched off")
    SD.db.hud.showRestock = true; SD:LayoutHUD()
    for k in pairs(BAGS) do BAGS[k] = nil end
    for k, v in pairs(savedBags4) do BAGS[k] = v end
end
-- Dec 13: the vendor button sits between the supplies and the poisons
do
    SD.db.hud.showShop = true
    SD:LayoutHUD()
    local o = SD:BarOrder()
    local shopAt, firstPoison, lastSupply
    for i, k in ipairs(o) do
        if k == "shop" then shopAt = i
        elseif SD.BY_KEY[k] and SD.BY_KEY[k].isPoison then firstPoison = firstPoison or i
        elseif SD.BY_KEY[k] then lastSupply = i end
    end
    assert(shopAt and firstPoison and shopAt == firstPoison - 1, "shop right before the poisons: " .. table.concat(o, ","))
    assert(not lastSupply or lastSupply < shopAt, "after the supplies")
    for i = firstPoison, #o do assert(SD.BY_KEY[o[i]].isPoison, "poisons together at the end: " .. table.concat(o, ",")) end
    SD.db.hud.showShop = false; SD:LayoutHUD()
    for _, k in ipairs(SD:BarOrder()) do assert(k ~= "shop", "vendor button off") end
    SD.db.hud.showShop = true; SD:LayoutHUD()
end
-- Dec 13: Blinding Powder makes 3 per Fadeleaf; never more than 2 extra
do
    local blind = SD.BY_KEY.blinding
    local rank = blind.ranks[1]
    assert(rank.makes == 3, "recipe makes 3")
    for short = 1, 30 do
        local crafts = SD:CraftsFor(rank, short)
        local extra = crafts * 3 - short
        assert(extra >= 0 and extra <= 2, "at most 2 extra for " .. short .. ": " .. extra)
    end
    assert(SD:CraftsFor(rank, 6) == 2 and SD:CraftsFor(rank, 7) == 3 and SD:CraftsFor(rank, 0) == 0, "whole crafts")
    -- crafting asks the game for crafts, not powders
    local savedBags5 = {}
    for k, v in pairs(BAGS) do savedBags5[k] = v end
    local savedLearned = SD.char.learned[rank.recipe]
    SD.char.learned[rank.recipe] = true
    SD.db.targets.blinding = 10
    BAGS[5530], BAGS[3818] = 4, 10            -- 6 short -> 2 crafts, 6 made, 0 extra
    CRAFTED = nil
    SD:Craft(blind)
    assert(CRAFTED and CRAFTED[1] == 6510 and CRAFTED[2] == 2, "2 crafts for 6 powder: " .. tostring(CRAFTED and CRAFTED[2]))
    BAGS[5530] = 3                            -- 7 short -> 3 crafts, 9 made, 2 extra
    CRAFTED = nil
    SD:Craft(blind)
    assert(CRAFTED and CRAFTED[2] == 3, "3 crafts for 7 powder")
    -- shopping list and guide count Fadeleaf by crafts
    BAGS[3818] = nil
    assert(SD:ShoppingList()[3818] == 3, "shopping list: 3 Fadeleaf for 7 powder: " .. tostring(SD:ShoppingList()[3818]))
    local steps = SD:PlanSteps({ blind })
    assert(steps[1].kind == "auction" and steps[1].items[3818] == 3, "guide buys 3 Fadeleaf for 7 powder")
    local l1 = SD:DescribeStep(steps[2])
    assert(l1 == "Make 9 Blinding Powder (3 crafts)", "craft step says what it makes: " .. tostring(l1))
    SD.char.learned[rank.recipe] = savedLearned
    for k in pairs(BAGS) do BAGS[k] = nil end
    for k, v in pairs(savedBags5) do BAGS[k] = v end
end
-- Dec 13: compact bar; old default sizes move to the new defaults, custom ones stay
do
    SD.db.schema = 3; SD.db.hud.iconSize = 34; SD.db.hud.spacing = 4
    SD:InitDB()
    assert(SD.db.hud.iconSize == 30 and SD.db.hud.spacing == 2 and SD.db.schema == 7, "old default size -> compact")
    SD.db.schema = 3; SD.db.hud.iconSize = 40
    SD:InitDB()
    assert(SD.db.hud.iconSize == 40, "a size you picked stays")
    SD.db.hud.iconSize = 30
    SD:OpenSteps(SD:AllEntries(), "Restock everything")
    assert(ShadyDealerSteps:GetWidth() == 340, "compact steps window")
    SD:CloseSteps()
end
-- Dec 13: Shortest Path Forever routes the arrow when it's installed
do
    local calls, cur, shownArg = {}, nil, nil
    local v = SD:FindVendors({ 5140 })[1]
    assert(v, "a vendor")
    ShortestPathForever = { API = {
        Navigate = function(owner, map, x, y, title) calls[#calls + 1] = { owner, map, x, y, title }; cur = 1; return true end,
        SetArrowShown = function(owner, shown) shownArg = shown; return true end,
        CurrentStop = function(owner) return owner == "ShadyDealer" and cur or nil end,
        Cancel = function(owner) cur = nil; calls.cancelled = true; return true end,
        Journey = function() return { owner = "ShadyDealer", secondsLeft = 125, legs = { { text = "Fly to Crossroads" } } } end,
        Guidance = function() return { owner = "ShadyDealer", point = { map = v.map, x = 0.10, y = 0.10 }, index = 1, leg = 1 } end,
    } }
    C_AddOns.IsAddOnLoaded = function(name) return name == "ShortestPathForever" end
    SD:SetWaypoint(v)
    assert(#calls == 1 and calls[1][1] == "ShadyDealer" and calls[1][2] == v.map and math.abs(calls[1][3] - v.x / 100) < 1e-9, "vendor handed to Shortest Path")
    assert(shownArg == false, "its own arrow hidden while ours is up")
    assert(ShadyDealerArrow:IsShown(), "our arrow shown")
    SD:UpdateArrow()
    assert(ShadyDealerArrow.where:GetText() == "Fly to Crossroads", "shows the route's step: " .. tostring(ShadyDealerArrow.where:GetText()))
    assert(ShadyDealerArrow.distance:GetText() == "~2 min", "time left: " .. tostring(ShadyDealerArrow.distance:GetText()))
    local bend = SD:RouteGuide()
    assert(bend and math.abs(bend.x - 10) < 1e-9, "arrow aims at the next bend")
    SD:HideArrow()
    assert(calls.cancelled and shownArg == true and not SD:Routing(), "closing the arrow ends the route and gives its arrow back")
    -- the step-by-step guide follows it too
    local savedBags6 = {}
    for k, x in pairs(BAGS) do savedBags6[k] = x end
    for k in pairs(BAGS) do BAGS[k] = nil end
    calls = {}
    SD:OpenSteps({ SD.BY_KEY.instant })
    assert(#calls >= 1 and SD:Routing(), "guide's vendor step routed")
    SD:UpdateStepArrow()
    assert(ShadyDealerSteps.line2:GetText() == "Next: Fly to Crossroads", "guide shows the step: " .. tostring(ShadyDealerSteps.line2:GetText()))
    SD:CloseSteps()
    assert(not SD:Routing(), "closing the guide ends the route")
    -- Shortest Path ends or replaces the route: fall back to the straight arrow
    SD:SetWaypoint(v); cur = nil
    SD:UpdateArrow()
    assert(not SD:Routing() and ShadyDealerArrow.where:GetText() ~= "Fly to Crossroads", "route gone: straight arrow")
    SD:HideArrow()
    -- setting off: no hand-off
    SD.db.useShortestPath = false; calls = {}
    SD:SetWaypoint(v)
    assert(#calls == 0, "setting off")
    SD.db.useShortestPath = true
    SD:HideArrow()
    ShortestPathForever = nil
    C_AddOns.IsAddOnLoaded = nil
    for k in pairs(BAGS) do BAGS[k] = nil end
    for k, x in pairs(savedBags6) do BAGS[k] = x end
end
-- Dec 13: flight-sync warning and the route's legs in the guide
do
    local cur
    local v = SD:FindVendors({ 5140 })[1]
    ShortestPathForever = { API = {
        Navigate = function() cur = 1; return true end,
        SetArrowShown = function() return true end,
        CurrentStop = function(owner) return owner == "ShadyDealer" and cur or nil end,
        Cancel = function() cur = nil; return true end,
        Journey = function() return { owner = "ShadyDealer", secondsLeft = 300, legs = {
            { mode = "walk", text = "Walk to Orgrimmar flight master", seconds = 40 },
            { mode = "flight", text = "Fly to Crossroads", seconds = 200 },
            { mode = "walk", text = "Walk to " .. v.name, seconds = 60 } } } end,
        Guidance = function() return { owner = "ShadyDealer", point = { map = v.map, x = 0.10, y = 0.10 } } end,
    } }
    C_AddOns.IsAddOnLoaded = function(name) return name == "ShortestPathForever" end
    assert(SD.TAXI_CONTINENT and next(SD.TAXI_CONTINENT), "flight point table loaded")
    -- no flight points known: warned once
    ShortestPathForeverCharDB = { taxi = {} }
    SD:SetWaypoint(v, true)
    -- (the earlier Shortest Path test already started a route with nothing synced)
    local function Said()
        local c = 0
        for i = 1, #PRINTS do if PRINTS[i]:find("No flight points synced in Map1414", 1, true) then c = c + 1 end end
        return c
    end
    assert(Said() == 1, "warned about unsynced flight points (Kalimdor)")
    SD:StopRoute(); SD:SetWaypoint(v, true)
    assert(Said() == 1, "only once per session")
    SD:StopRoute()
    -- a known flight point on each continent: no warning
    local known = {}
    for id, c in pairs(SD.TAXI_CONTINENT) do if not known[c] then known[c] = id end end
    ShortestPathForeverCharDB = { taxi = { [known[0]] = true, [known[1]] = true } }
    assert(SD:FlightSyncWarning(v) == nil, "synced: no warning")
    ShortestPathForeverCharDB = { taxi = {} }
    -- the guide lists the legs under the step under way
    local savedBags7 = {}
    for k, x in pairs(BAGS) do savedBags7[k] = x end
    for k in pairs(BAGS) do BAGS[k] = nil end
    SD:OpenSteps({ SD.BY_KEY.instant })
    SD:UpdateStepArrow()
    local texts = {}
    for _, row in ipairs(ShadyDealerSteps.rows) do if row:IsShown() then texts[#texts + 1] = row.text:GetText() end end
    local all = table.concat(texts, "|")
    assert(all:find("Fly to Crossroads", 1, true), "flight leg listed: " .. all)
    assert(all:find("Walk to Orgrimmar flight master", 1, true), "walk to the flight master listed")
    assert(all:find("Sync flights", 1, true), "sync warning listed")
    SD:CloseSteps()
    ShortestPathForever, ShortestPathForeverCharDB, C_AddOns.IsAddOnLoaded = nil, nil, nil
    for k in pairs(BAGS) do BAGS[k] = nil end
    for k, x in pairs(savedBags7) do BAGS[k] = x end
end
-- Dec 13: bank, alts, Restocker, prices, dungeon check, new ranks, /sd status
do
    local savedBags8 = {}
    for k, x in pairs(BAGS) do savedBags8[k] = x end
    for k in pairs(BAGS) do BAGS[k] = nil end
    local inst, blind = SD.BY_KEY.instant, SD.BY_KEY.blinding
    local rank = SD:BestRank(inst)
    SD.db.targets.instant = 20
    -- bank: reagents in the bank make a bank step and come off the shopping list
    local reagent = next(rank.reagents)
    BANK[reagent] = 5
    assert(SD:BankCount(reagent) == 5, "bank count")
    local list = SD:ShoppingList()
    assert(list[reagent] == rank.reagents[reagent] * 20 - 5, "bank counts toward the shopping list")
    local steps = SD:PlanSteps({ inst })
    local bankStep
    for _, st in ipairs(steps) do if st.kind == "bank" then bankStep = st end end
    assert(bankStep and bankStep.items[reagent] == 5 and bankStep.place, "bank step at the nearest banker")
    assert(SD.VENDORS[bankStep.place.npc][2] == "Banker", "a banker")
    SD.db.useBank = false
    assert(SD:BankCount(reagent) == 0, "bank switch off")
    SD.db.useBank = true
    BANK[reagent] = nil
    -- alts from Syndicator
    Syndicator = { API = { GetInventoryInfoByItemID = function(id) return { characters = {
        { character = "Bankalt", bags = 30, bank = 10, mail = 0 }, { character = UnitName("player"), bags = 3 } } } end } }
    C_AddOns.IsAddOnLoaded = function(n) return n == "Syndicator" end
    assert(SD:AltText(reagent) == "Bankalt 40", "alts: " .. tostring(SD:AltText(reagent)))
    local _, _, l3 = SD:DescribeStep({ kind = "vendor", place = SD:FindVendors({ reagent })[1], items = { [reagent] = 4 } })
    assert(l3:find("Bankalt 40"), "guide mentions the alt: " .. l3)
    Syndicator = nil
    -- Restocker: buy only what it won't
    RestockerSettings = { currentProfile = "default", profiles = { default = { { itemID = 5140, amount = 12, itemName = "Flash Powder" } } } }
    C_AddOns.IsAddOnLoaded = function(n) return n == "Restocker" end
    assert(SD:RestockerWillBuy(5140) == 12, "Restocker tops up to 12")
    assert(#SD:RestockerOverlap() >= 1, "overlap found")
    RestockerSettings = nil
    -- prices: learned vendor price, Auctionator's Auction House price, cheaper source
    SD.global.prices[reagent] = 100
    Auctionator = { API = { v1 = {
        GetAuctionPriceByItemID = function(_, id) return id == reagent and 60 or nil end,
        GetVendorPriceByItemID = function() return nil end } } }
    C_AddOns.IsAddOnLoaded = function(n) return n == "Auctionator" end
    assert(SD:CheaperAtAuction(reagent), "cheaper at the Auction House")
    -- Dec 17: a vendor you visit anyway sells it: no Auction House trip just for that
    steps = SD:PlanSteps({ inst })
    local ah, atVendor
    for _, st in ipairs(steps) do
        if st.kind == "auction" then ah = st end
        if st.kind == "vendor" and st.items[reagent] then atVendor = true end
    end
    assert(not ah and atVendor, "cheaper but no Auction House trip otherwise: bought at the vendor")
    -- going to the Auction House anyway (Fadeleaf): the cheaper reagent comes from there too
    local savedFade = BAGS[3818]
    BAGS[3818] = nil
    steps = SD:PlanSteps({ inst, SD.BY_KEY.blinding })
    ah = nil
    for _, st in ipairs(steps) do
        if st.kind == "auction" then ah = st end
        assert(not (st.kind == "vendor" and st.items[reagent]), "not bought twice")
    end
    BAGS[3818] = savedFade
    assert(ah and ah.items[reagent] and ah.items[3818], "cheaper reagent moved to the Auction House step")
    local cost = SD:CostOf(ah.items, true)
    assert(cost == 60 * ah.items[reagent], "Auction House cost")
    SD.db.preferCheaper = false
    assert(not SD:CheaperAtAuction(reagent), "switch off")
    SD.db.preferCheaper = true
    -- the guide shows the total and warns when the gold isn't there
    local savedMoney = GetMoney
    GetMoney = function() return 5 end
    SD:OpenSteps({ inst })
    assert(ShadyDealerSteps.hint:GetText():find("Not enough gold"), "not enough gold: " .. ShadyDealerSteps.hint:GetText())
    GetMoney = function() return 10000000 end
    SD:RenderSteps()
    assert(ShadyDealerSteps.hint:GetText():find("in all"), "total shown: " .. ShadyDealerSteps.hint:GetText())
    SD:CloseSteps()
    GetMoney = savedMoney
    Auctionator = nil
    SD.global.prices[reagent] = nil
    C_AddOns.IsAddOnLoaded = nil
    -- dungeon check
    local before = #PRINTS
    SD.db.alertChat = true
    -- only what's at or below half the target counts as low: 19 of 20 isn't, 10 of 20 is
    local flash = SD.BY_KEY.flash
    local savedTarget, savedHave = SD.db.targets.flash, SD.Have
    SD.db.targets.flash = 20
    SD.Have = function(self, e) if e == flash then return self._flashHave end return 20 end
    SD._flashHave = 19
    assert(not SD:IsLow(flash) and #SD:LowForDungeon() == 0, "one short isn't low")
    SD._flashHave = 10
    assert(SD:IsLow(flash), "half the target is low")
    SD:CheckBeforeDungeon("Entering a dungeon")
    local said = false
    for i = before + 1, #PRINTS do if PRINTS[i]:find("Entering a dungeon: low on .*10/20") then said = true end end
    assert(said, "dungeon check")
    SD.Have, SD.db.targets.flash, SD._flashHave = savedHave, savedTarget, nil
    -- new ranks: learned rank 1 only, level 60: the best trainable rank is offered and learned first
    local savedLearned = {}
    for k, x in pairs(SD.char.learned) do savedLearned[k] = x end
    for k in pairs(SD.char.learned) do SD.char.learned[k] = nil end
    SD.char.learned[inst.ranks[1].recipe] = true
    local savedLevel = UnitLevel
    UnitLevel = function() return 60 end
    local up = SD:TrainableRanks()
    local found
    for _, t in ipairs(up) do if t.entry == inst then found = t end end
    assert(found and found.rank == inst.ranks[#inst.ranks], "best trainable rank")
    steps = SD:PlanSteps({ inst })
    assert(steps[1].kind == "learn" and steps[1].rank == found.rank and steps[1].place, "learn the new rank first, at a trainer")
    SD.char.lastRankAlert = nil
    before = #PRINTS
    SD:CheckNewRanks()
    said = false
    for i = before + 1, #PRINTS do if PRINTS[i]:find("trainer can teach you") then said = true end end
    assert(said, "new rank alert")
    -- Deadly Poison V comes from a book: never offered at a trainer or guessed by level, used once known
    do
        local deadly = SD.BY_KEY.deadly
        local savedDeadly, savedSpell = SD.db.targets.deadly, IsPlayerSpell
        SD.db.targets.deadly = 20
        IsPlayerSpell = function() return false end
        local function Offered()
            for _, t in ipairs(SD:TrainableRanks()) do if t.entry == deadly then return t.index end end
        end
        for k in pairs(SD.char.learned) do SD.char.learned[k] = nil end
        local _, i, sure = SD:BestRank(deadly)
        assert(i == 4 and sure == false, "level guess stops at Deadly Poison IV")
        SD.char.learned[deadly.ranks[3].recipe] = true
        assert(Offered() == 4, "Deadly Poison IV is offered, not V")
        SD.char.learned[deadly.ranks[4].recipe] = true
        assert(Offered() == nil, "Deadly Poison V is not at the trainer")
        for _, st in ipairs(SD:PlanSteps({ deadly })) do assert(st.kind ~= "learn", "no trainer step for Deadly Poison V") end
        SD.char.learned[deadly.ranks[5].recipe] = true
        assert(SD:BestRank(deadly) == deadly.ranks[5], "Deadly Poison V counts once known")
        SD.db.targets.deadly, IsPlayerSpell = savedDeadly, savedSpell
    end
    UnitLevel = savedLevel
    for k in pairs(SD.char.learned) do SD.char.learned[k] = nil end
    for k, x in pairs(savedLearned) do SD.char.learned[k] = x end
    -- /sd status
    before = #PRINTS
    SlashCmdList.SHADYDEALER("status")
    assert(#PRINTS - before >= 8, "status lines")
    for k in pairs(BAGS) do BAGS[k] = nil end
    for k, x in pairs(savedBags8) do BAGS[k] = x end
end
-- Dec 13: the guide's bottom line fits inside the window, even on two lines
do
    SD:OpenSteps(SD:AllEntries(), "Restock everything")
    local f = ShadyDealerSteps
    local hint = f.hint
    local savedH = hint.GetStringHeight
    hint.GetStringHeight = function() return 26 end
    SD:RenderSteps()
    local hy = hint._pt[3]   -- SetPoint("TOPLEFT", 10, y - 4)
    assert(f._h >= -hy + 26, "two-line hint inside the window: " .. tostring(f._h) .. " vs " .. tostring(-hy + 26))
    hint.GetStringHeight = savedH
    SD:CloseSteps()
end
-- Dec 13: profiles. Settings and positions are account wide; recipes stay per character.
do
    local savedChar, savedGlobal, savedName = ShadyDealerDB, ShadyDealerGlobalDB, UnitName
    -- a character from 1.0.x: everything was saved per character
    ShadyDealerGlobalDB = nil
    ShadyDealerDB = { schema = 3, warnPct = 40, hud = { iconSize = 34, x = 11 }, learned = { [999] = true }, prices = { [5140] = 12 } }
    SD:InitDB()
    assert(SD.profileName == "Default", "first character fills Default")
    assert(SD.db.warnPct == 40 and SD.db.hud.x == 11, "old settings moved into the profile")
    assert(SD.db.hud.iconSize == 30 and SD.db.schema == 7, "old profile upgraded")
    assert(SD.char.learned[999] and ShadyDealerDB.warnPct == nil, "recipes stay per character, settings leave")
    assert(SD.global.prices[5140] == 12 and SD.db.prices == nil, "prices are account wide")
    -- a second old character: it joins Default, its own settings kept as a profile
    local main = ShadyDealerDB
    UnitName = function() return "Altrogue" end
    ShadyDealerDB = { schema = 4, warnPct = 10, learned = {} }
    SD:InitDB()
    assert(SD.profileName == "Default" and SD.db.warnPct == 40, "second character shares Default")
    assert(SD.global.profiles.Altrogue.warnPct == 10, "its old settings kept as a profile")
    assert(not SD.char.learned[999], "recipes are not shared")
    -- the same place on screen on every character
    SD.db.hud.point, SD.db.hud.x, SD.db.hud.y = "TOPLEFT", 321, 654
    local alt = ShadyDealerDB
    UnitName = function() return "Mainrogue" end
    ShadyDealerDB = main
    SD:InitDB()
    assert(SD.db.hud.x == 321 and SD.db.hud.y == 654, "bar position shared")
    -- a brand new character starts on Default
    UnitName = function() return "Newrogue" end
    ShadyDealerDB = nil
    SD:InitDB()
    assert(SD.profileName == "Default" and SD.db.warnPct == 40 and next(SD.char.learned) == nil, "new character on Default")
    UnitName = function() return "Mainrogue" end
    ShadyDealerDB = main
    SD:InitDB()
    -- a new profile starts as a copy; Default keeps its own values
    SD:SetProfile("Raid")
    assert(SD.profileName == "Raid" and SD.global.chars.Mainrogue == "Raid" and SD.db.warnPct == 40, "new profile copies the current one")
    SD.db.warnPct = 5
    assert(SD.global.profiles.Default.warnPct == 40, "Default unchanged")
    SD.db.hud.x = 50
    SD:Changed("position")
    assert(ShadyDealerBar, "bar still there after switching")
    SD:SetProfile("Default")
    assert(SD.db.hud.x == 321 and SD.global.chars.Mainrogue == nil, "back on Default, its position")
    SD:SetProfile("Raid")
    assert(SD.db.warnPct == 5, "Raid remembered")
    -- copy another profile in
    SD:CopyProfile("Altrogue")
    assert(SD.db.warnPct == 10 and SD.profileName == "Raid", "copied Altrogue into Raid")
    -- the menu page
    SD:OpenOptions("Profiles")
    assert(ShadyDealerOptions:IsShown(), "Profiles page opens")
    local pr = SD.Style.Prompt("New profile", "Name it", "Create", function(name) SD:SetProfile(name) end)
    pr.box:SetText("  Pvp  ")
    pr.accept()
    assert(SD.profileName == "Pvp", "prompt makes a profile, trimmed")
    -- delete: not the one in use; characters on it go back to Default
    SD:DeleteProfile("Pvp")
    assert(SD.global.profiles.Pvp, "can't delete the profile in use")
    SD:SetProfile("Default")
    SD.global.chars.Altrogue = "Raid"
    SD:DeleteProfile("Raid")
    assert(SD.global.profiles.Raid == nil and SD.global.chars.Altrogue == nil, "deleted, its characters back on Default")
    local before = #PRINTS
    SlashCmdList.SHADYDEALER("status")
    local found = false
    for i = before + 1, #PRINTS do if PRINTS[i]:find("Profile: Default") then found = true end end
    assert(found, "status shows the profile")
    SlashCmdList.SHADYDEALER("profile")
    assert(ShadyDealerOptions:IsShown(), "/sd profile opens the page")
    ShadyDealerDB, ShadyDealerGlobalDB, UnitName = savedChar, savedGlobal, savedName
    SD:InitDB()
    local _ = alt
end
-- alert text: our own lines in the menu's font, movable, sized, a few at most
do
    EllesmereUI = EllesmereUI or {}
    local savedPath = EllesmereUI.GetFontPath
    EllesmereUI.GetFontPath = function() return "Fonts\\EUIMenu.ttf" end
    SD:Alert("first one")
    local f = ShadyDealerAlerts
    assert(f and f._pt[1] == "TOP" and f._pt[5] == -160, "alerts at the default place")
    SD:Alert("second"); SD:Alert("third"); SD:Alert("fourth")
    local shown, font = SD:AlertTextLines()
    assert(#shown == 3 and shown[1] == "ShadyDealer: fourth" and shown[3] == "ShadyDealer: second", "newest on top, 3 lines at most")
    assert(font[1] == "Fonts\\EUIMenu.ttf" and font[2] == 16 and font[3] == "OUTLINE", "the menu's font")
    SD:SetAlertTextSize(22)
    SD:Alert("sized")
    shown, font = SD:AlertTextLines()
    assert(SD.db.alertText.size == 22 and font[2] == 22, "size saved and used")
    assert(not f._mouse, "clicks go through the alerts")
    SD:MoveAlertText(true)
    assert(SD:AlertMoverShown() and f._mouse and f._strata == "FULLSCREEN_DIALOG", "mover shown, draggable, on top")
    assert(ShadyDealerAlertMover.sample._font[1] == "Fonts\\EUIMenu.ttf" and ShadyDealerAlertMover.sample._font[2] == 22, "sample in the menu font")
    -- dragged so its middle is 40 right and 160 up from the middle of a 1920x1080 screen
    UIParent._cx, UIParent._cy = 960, 540
    f._cx, f._cy = 1000.4, 699.6
    f._scripts.OnDragStart(f); f._scripts.OnDragStop(f)
    local a = SD.db.alertText
    assert(a.point == "CENTER" and a.relPoint == "CENTER" and a.x == 40 and a.y == 160, "dragging saves the middle, from the screen's middle")
    assert(ShadyDealerAlertMover.coords:GetText() == "X 40   Y 160", "coordinates shown: " .. tostring(ShadyDealerAlertMover.coords:GetText()))
    -- up/down beside the right edge, left/right under the bottom right corner
    assert(ShadyDealerAlertNudge_up._pt[1] == "BOTTOM" and ShadyDealerAlertNudge_up._pt[2] == ShadyDealerAlertNudge_down, "up: right on top of down")
    assert(ShadyDealerAlertNudge_down._pt[1] == "BOTTOMLEFT" and ShadyDealerAlertNudge_down._pt[3] == "BOTTOMRIGHT", "down: right side, bottom")
    assert(ShadyDealerAlertNudge_right._pt[1] == "TOPRIGHT" and ShadyDealerAlertNudge_right._pt[3] == "BOTTOMRIGHT", "right: under the corner")
    assert(ShadyDealerAlertNudge_left._pt[2] == ShadyDealerAlertNudge_right, "left: next to right")
    -- nudge arrows: 1 pixel, Shift 10 (the mock doesn't move the frame, so feed its middle back)
    local function follow() f._cx, f._cy = 960 + a.x, 540 + a.y end
    ShadyDealerAlertNudge_right._scripts.OnClick(ShadyDealerAlertNudge_right, "LeftButton"); follow()
    assert(a.x == 41 and a.y == 160, "right 1")
    ShadyDealerAlertNudge_up._scripts.OnClick(ShadyDealerAlertNudge_up, "LeftButton"); follow()
    assert(a.x == 41 and a.y == 161, "up 1")
    local savedShift = IsShiftKeyDown
    IsShiftKeyDown = function() return true end
    ShadyDealerAlertNudge_left._scripts.OnClick(ShadyDealerAlertNudge_left, "LeftButton"); follow()
    ShadyDealerAlertNudge_down._scripts.OnClick(ShadyDealerAlertNudge_down, "LeftButton"); follow()
    IsShiftKeyDown = savedShift
    assert(a.x == 31 and a.y == 151 and f._pt[1] == "CENTER" and f._pt[4] == 31, "shift: 10 at a time")
    ShadyDealerAlertMover._scripts.OnUpdate(ShadyDealerAlertMover)
    assert(ShadyDealerAlertMover.coords:GetText() == "X 31   Y 151", "coordinates follow")
    assert(select(1, SD:AlertTextCoords()) == 31, "coords function")
    SD:MoveAlertText(false)
    assert(not SD:AlertMoverShown() and not f._mouse and f._strata == "HIGH", "done: back to click-through")
    SlashCmdList.SHADYDEALER("alerts")
    assert(SD:AlertMoverShown(), "/sd alerts opens the mover")
    SlashCmdList.SHADYDEALER("alerts")
    assert(not SD:AlertMoverShown(), "and closes it")
    SD:ResetAlertText()
    assert(SD.db.alertText.point == "TOP" and SD.db.alertText.y == -160 and f._pt[5] == -160, "put it back")
    SD:SetAlertTextSize(16)
    UIParent._cx, UIParent._cy, f._cx, f._cy = nil, nil, nil, nil
    EllesmereUI.GetFontPath = savedPath
end
-- Dec 19: Thistle Tea: cooked with Cooking and the recipe, otherwise bought at the Auction House
do
    local tea = SD.BY_KEY.thistle
    SD.db.targets.thistle = 5
    BAGS[7676], BAGS[2452], BAGS[159] = 1, nil, nil
    local savedSpell, savedInfo = IsPlayerSpell, C_TradeSkillUI.GetRecipeInfo
    local savedLearned = SD.char.learned[9513]
    SD.char.learned[9513] = nil
    -- no Cooking, no recipe: buy 4 Thistle Tea at the Auction House, no cooking step
    IsPlayerSpell = function(id) return savedSpell(id) end
    assert(SD:Available(tea) and not SD:BestRank(tea), "tracked, but can't cook")
    local steps = SD:PlanSteps({ tea })
    local ah, cook, learn
    for _, st in ipairs(steps) do
        if st.kind == "auction" then ah = st end
        if st.kind == "craft" then cook = st end
        if st.kind == "learn" then learn = st end
    end
    assert(ah and ah.items[7676] == 4 and not ah.items[2452], "buy the tea itself at the Auction House")
    assert(not cook and not learn, "no cooking or trainer step without Cooking")
    assert(next(SD:ReagentsToBuy(tea)) == 7676, "Auction House click buys the tea")
    -- the recipe alone isn't enough: Cooking too
    SD.char.learned[9513] = true
    assert(not SD:BestRank(tea), "recipe but no Cooking: still buy it")
    -- Cooking and the recipe: Swiftthistle at the Auction House, water from a vendor, then cook 4
    IsPlayerSpell = function(id) return id == 2550 or savedSpell(id) end
    assert(SD:BestRank(tea), "Cooking and the recipe: can cook")
    steps = SD:PlanSteps({ tea })
    ah, cook = nil, nil
    local water
    for _, st in ipairs(steps) do
        if st.kind == "auction" then ah = st end
        if st.kind == "craft" then cook = st end
        if st.kind == "vendor" and st.items[159] then water = st end
    end
    assert(ah and ah.items[2452] == 4 and not ah.items[7676], "Swiftthistle at the Auction House")
    assert(water and water.items[159] == 4, "Refreshing Spring Water from a vendor")
    assert(cook and cook.count == 4, "then cook 4")
    local _, where = SD:DescribeStep(cook)
    assert(where:find("Cooking"), "cooked in Cooking: " .. tostring(where))
    -- not counted as a poison trainer rank, and doesn't hide the poison guess
    for _, t in ipairs(SD:TrainableRanks()) do assert(t.entry ~= tea, "no trainer step for tea") end
    -- schema 6: the old 0 (counted only) becomes 5; a number picked on purpose stays
    SD.db.schema = 5; SD.db.targets.thistle = 0
    SD:InitDB()
    assert(SD.db.targets.thistle == 5 and SD.db.schema == 7, "tea target 0 -> 5")
    SD.db.schema = 5; SD.db.targets.thistle = 12
    SD:InitDB()
    assert(SD.db.targets.thistle == 12, "a picked target stays")
    -- schema 7: Wound and Mind-numbing start at 10 (were 0), the bar goes 3 -> 5 across
    SD.db.schema = 6; SD.db.targets.wound = 0; SD.db.targets.numbing = 4; SD.db.hud.columns = 3
    SD:InitDB()
    assert(SD.db.targets.wound == 10 and SD.db.targets.numbing == 4 and SD.db.hud.columns == 5 and SD.db.schema == 7,
        "wound 0 -> 10, a picked number stays, 5 across")
    SD.db.schema = 6; SD.db.hud.columns = 7
    SD:InitDB()
    assert(SD.db.hud.columns == 7, "a picked width stays")
    SD.db.hud.columns = 5
    IsPlayerSpell, C_TradeSkillUI.GetRecipeInfo = savedSpell, savedInfo
    SD.char.learned[9513] = savedLearned
    SD.db.targets.thistle = 0
    BAGS[7676] = nil
end
-- Dec 19: Auction House buys wait in the mailbox: the guide says take them out, then moves on
do
    local tea = SD.BY_KEY.thistle
    local savedSpell = IsPlayerSpell
    IsPlayerSpell = function(id) return id == 2550 or savedSpell(id) end
    local savedLearned = SD.char.learned[9513]
    SD.char.learned[9513] = true
    SD.db.targets.thistle = 5
    BAGS[7676], BAGS[2452], BAGS[159] = 1, nil, 4
    SD.char.mail = {}
    -- the Buy Now goes through: 4 Swiftthistle on the way by mail
    local savedHook, savedAH = hooksecurefunc, C_AuctionHouse
    hooksecurefunc = function(t, k, f)
        local o = t[k]
        t[k] = function(...) local r = o(...); f(...); return r end
    end
    C_AuctionHouse = { ConfirmCommoditiesPurchase = function() return true end, PlaceBid = function() end,
        GetAuctionInfoByID = function(id) return { itemKey = { itemID = 159 }, buyoutAmount = 50, quantity = 2 } end }
    SD:HookAuctionPurchases()
    -- a confirmed Buy Now that the game turns down isn't counted
    C_AuctionHouse.ConfirmCommoditiesPurchase(2452, 4)
    FireEvent("COMMODITY_PURCHASE_FAILED")
    FireEvent("COMMODITY_PURCHASE_SUCCEEDED")
    assert(SD:MailCount(2452) == 0, "failed buy: nothing in the mail")
    -- clients send one of two events when it goes through; counted once either way
    C_AuctionHouse.ConfirmCommoditiesPurchase(2452, 4)
    FireEvent("COMMODITY_PURCHASED", 2452, 4)
    assert(SD:MailCount(2452) == 4, "COMMODITY_PURCHASED counts it: " .. SD:MailCount(2452))
    FireEvent("COMMODITY_PURCHASE_SUCCEEDED")
    assert(SD:MailCount(2452) == 4, "bought: in the mail, counted once: " .. SD:MailCount(2452))
    assert(PRINTS[#PRINTS]:find("waiting in your mailbox"), "says it's in the mail: " .. tostring(PRINTS[#PRINTS]))
    -- a single auction bought outright counts when the purchase completes; a lower bid doesn't
    C_AuctionHouse.PlaceBid(77, 10)
    FireEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 77)
    assert(SD:MailCount(159) == 0, "a bid isn't a buy")
    C_AuctionHouse.PlaceBid(78, 50)
    FireEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 78)
    assert(SD:MailCount(159) == 2, "buyout counted")
    SD.char.mail[159] = nil
    -- the inbox updating while no mailbox is open doesn't wipe it
    local savedNum0, savedItem0 = GetInboxNumItems, GetInboxItem
    GetInboxNumItems, GetInboxItem = function() return 0 end, function() end
    FireEvent("MAIL_INBOX_UPDATE")
    assert(SD:MailCount(2452) == 4, "closed mailbox: kept")
    GetInboxNumItems, GetInboxItem = savedNum0, savedItem0
    local steps = SD:PlanSteps({ tea })
    local mailStep
    for _, st in ipairs(steps) do
        if st.kind == "mail" then mailStep = st end
        assert(not (st.kind == "auction" and st.items[2452]), "not bought again")
    end
    assert(mailStep and mailStep.items[2452] == 4, "a mailbox step")
    local title = SD:DescribeStep(mailStep)
    assert(title == "Go to a mailbox", "mailbox step title: " .. tostring(title))
    -- opening the mailbox reads what's really there
    local inbox = { { 2452, 6 }, { 2452, 9, cod = 500 } }
    local savedNum, savedItem, savedHead = GetInboxNumItems, GetInboxItem, GetInboxHeaderInfo
    GetInboxNumItems = function() return #inbox end
    GetInboxItem = function(i, a) local m = inbox[i]; if m and a == 1 then return "x", m[1], nil, m[2] end end
    GetInboxHeaderInfo = function(i) local m = inbox[i]; return nil, nil, nil, nil, nil, m and m.cod or 0 end
    FireEvent("MAIL_SHOW")
    assert(SD:MailCount(2452) == 6, "mailbox read when opened (cash on delivery left out): " .. SD:MailCount(2452))
    -- take it out: the guide ticks the mailbox step off and moves on
    SD:OpenSteps({ tea }, "Restock Thistle Tea")
    assert(SD:CurrentSteps()[1].kind == "mail", "first: the mailbox")
    inbox = {}
    BAGS[2452] = 6
    FireEvent("MAIL_INBOX_UPDATE")
    FireEvent("MAIL_CLOSED")
    SD:RefreshSteps()
    local now, done = SD:CurrentSteps()
    assert(SD:MailCount(2452) == 0 and now[1].kind == "craft", "taken out: on to cooking, got " .. now[1].kind)
    local ticked = false
    for _, d in ipairs(done) do if d.title:find("mailbox") then ticked = true end end
    assert(ticked, "mailbox step ticked off")
    SD:CloseSteps()
    GetInboxNumItems, GetInboxItem, GetInboxHeaderInfo = savedNum, savedItem, savedHead
    hooksecurefunc, C_AuctionHouse = savedHook, savedAH
    IsPlayerSpell = savedSpell
    SD.char.learned[9513] = savedLearned
    SD.char.mail = {}
    SD.db.targets.thistle = 0
    BAGS[7676], BAGS[2452], BAGS[159] = nil, nil, nil
end
-- the guide's bank step: exact amounts come out when the bank opens
do
    local savedBags, savedBank = BAGS, BANK
    local savedCI, savedEnum = C_Container, Enum
    local blind, id = SD.BY_KEY.blinding, 5530
    local savedTarget = SD.db.targets.blinding
    local slots, sizes, cursor
    Enum = { BagIndex = { Keyring = -1, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7 } }
    C_Item.GetItemMaxStackSizeByID = function() return 20 end
    local function Sum(lo, hi, want)
        local n = 0
        for bag = lo, hi do for _, s in pairs(slots[bag] or {}) do if s.itemID == want then n = n + s.stackCount end end end
        return n
    end
    BAGS = setmetatable({}, { __index = function(_, want) return Sum(0, 4, want) end })
    BANK = setmetatable({}, { __index = function(_, want) return Sum(6, 14, want) end })
    GetCursorInfo = function() if cursor then return "item", cursor.itemID end end
    ClearCursor = function() cursor = nil end
    local stuck = false
    C_Container = {
        GetContainerNumSlots = function(bag) return sizes[bag] or 0 end,
        GetContainerNumFreeSlots = function() return 1, 0 end,
        GetContainerItemInfo = function(bag, slot) return slots[bag] and slots[bag][slot] end,
        SplitContainerItem = function(bag, slot, n)
            assert(n < slots[bag][slot].stackCount, "split less than the stack")
            cursor = { itemID = slots[bag][slot].itemID, n = n, bag = bag, slot = slot }
        end,
        PickupContainerItem = function(bag, slot)
            if not cursor then
                local s = slots[bag][slot]
                cursor = { itemID = s.itemID, n = s.stackCount, bag = bag, slot = slot }
                return
            end
            local c = cursor
            cursor = nil
            if stuck then return end
            local src = slots[c.bag][c.slot]
            src.stackCount = src.stackCount - c.n
            if src.stackCount == 0 then slots[c.bag][c.slot] = nil end
            slots[bag] = slots[bag] or {}
            local d = slots[bag][slot]
            if d then d.stackCount = d.stackCount + c.n; assert(d.stackCount <= 20, "stack overflow")
            else slots[bag][slot] = { itemID = c.itemID, stackCount = c.n } end
        end,
    }
    local function Run(target, bags, bank, size)
        slots, sizes, cursor = { [0] = bags, [6] = bank[1], [7] = bank[2] }, { [0] = size or 4, [6] = 4, [7] = 4 }, nil
        SD.db.targets.blinding = target
        SD:OpenSteps({ blind }, "Restock")
        FireEvent("BANKFRAME_OPENED")
        local got = Sum(0, 4, id)
        FireEvent("BANKFRAME_CLOSED")
        SD:CloseSteps()
        return got
    end
    local function P(n) return { itemID = id, stackCount = n } end
    assert(Run(3, {}, { { P(20) } }) == 3, "3 out of a stack of 20")
    assert(Sum(6, 14, id) == 17, "17 stay in the bank")
    assert(PRINTS[#PRINTS]:find("Took 3 "), "says what it took: " .. PRINTS[#PRINTS])
    assert(Run(10, { P(7) }, { { P(20) } }) == 10, "tops up a stack in your bags")
    assert(Run(10, {}, { { P(4) }, { P(4), P(9) } }) == 10, "from several stacks and tabs")
    assert(Run(30, { P(18) }, { { P(20) } }) == 30, "over a full stack")
    assert(Run(3, {}, { { P(3) } }) == 3, "a whole stack")
    -- no room: nothing moves, and it says so
    assert(Run(3, { { itemID = 1, stackCount = 1 } }, { { P(20) } }, 1) == 0, "bags full")
    assert(PRINTS[#PRINTS]:find("bags are full"), PRINTS[#PRINTS])
    -- the game never confirms a move: give up, never ask twice
    stuck = true
    assert(Run(3, {}, { { P(20) } }) == 0 and PRINTS[#PRINTS]:find("didn't hand over"), "gives up: " .. PRINTS[#PRINTS])
    stuck = false
    -- switched off: only the button takes it out
    SD.db.takeFromBank = false
    assert(Run(3, {}, { { P(20) } }) == 0, "switched off")
    slots = { [0] = {}, [6] = { P(20) } }
    SD:OpenSteps({ blind }, "Restock")
    FireEvent("BANKFRAME_OPENED")
    local step = SD:CurrentSteps()[1]
    assert(step.kind == "bank" and ShadyDealerSteps.action.sdLabel:GetText() == "Take it out", "button")
    SD:DoStep(step)
    assert(Sum(0, 4, id) == 3, "button takes exactly 3")
    FireEvent("BANKFRAME_CLOSED")
    SD:CloseSteps()
    SD.db.takeFromBank = true
    -- guide closed: opening the bank moves nothing
    slots = { [0] = {}, [6] = { P(20) } }
    FireEvent("BANKFRAME_OPENED"); FireEvent("BANKFRAME_CLOSED")
    assert(Sum(0, 4, id) == 0, "guide closed: nothing moves")
    -- extras go in: exactly your number stays, with the guide closed or open
    local function Put(target, bags, bank, tabs)
        slots, sizes, cursor = { [0] = bags, [6] = bank[1], [7] = bank[2] }, { [0] = 6, [6] = tabs or 4, [7] = tabs or 4 }, nil
        SD.db.targets.blinding = target
        FireEvent("BANKFRAME_OPENED"); FireEvent("BANKFRAME_CLOSED")
        return Sum(0, 4, id), Sum(6, 14, id)
    end
    local function Is(a, b, wantA, wantB, what) assert(a == wantA and b == wantB, what .. ": " .. a .. " / " .. b) end
    assert(SD.db.depositExtra == false, "off until you turn it on")
    local a, b = Put(10, { P(15) }, { {} })
    Is(a, b, 15, 0, "off: nothing goes in")
    SD.db.depositExtra = true
    a, b = Put(10, { P(15) }, { {} }); Is(a, b, 10, 5, "splits a stack")
    assert(PRINTS[#PRINTS]:find("Put 5 .* in your bank"), PRINTS[#PRINTS])
    a, b = Put(20, { P(20), P(7) }, { { P(18) } }); Is(a, b, 20, 25, "a whole small stack")
    a, b = Put(10, { P(20), P(20), P(5) }, { { P(18) } }); Is(a, b, 10, 53, "several stacks")
    local said = #PRINTS
    a, b = Put(10, { P(10) }, { {} }); Is(a, b, 10, 0, "exactly your number")
    a, b = Put(10, { P(4) }, { { P(9) } }); Is(a, b, 4, 9, "short: nothing goes in")
    a, b = Put(0, { P(15) }, { {} }); Is(a, b, 15, 0, "0 = not tracked, left alone")
    assert(#PRINTS == said, "nothing to say when nothing moves")
    a, b = Put(10, { P(20) }, { { P(17) } }, 1); Is(a, b, 10, 27, "fills a stack, then a slot in the next tab")
    a, b = Put(10, { P(20) }, { { P(17) }, { P(20) } }, 1); Is(a, b, 17, 40, "bank full: what fits goes in")
    assert(PRINTS[#PRINTS]:find("bank is full"), PRINTS[#PRINTS])
    stuck = true
    a, b = Put(10, { P(20) }, { {} }); Is(a, b, 20, 0, "refused")
    assert(PRINTS[#PRINTS]:find("open the bank again"), PRINTS[#PRINTS])
    stuck = false
    -- reopening the bank, or having the guide open, never undoes it
    SD:OpenSteps({ blind }, "Restock")
    a, b = Put(10, { P(15) }, { { P(3) } }); Is(a, b, 10, 8, "guide open: in, and not out again")
    FireEvent("BANKFRAME_OPENED"); FireEvent("BANKFRAME_CLOSED")
    Is(Sum(0, 4, id), Sum(6, 14, id), 10, 8, "opened again")
    SD:CloseSteps()
    -- one supply goes in and the guide's comes out, on the same visit with full bags
    local savedFlash = SD.db.targets.flash
    SD.db.targets.flash = 5
    slots = { [0] = { { itemID = 5140, stackCount = 8 }, { itemID = 5140, stackCount = 5 } }, [6] = { P(9) } }
    sizes = { [0] = 2, [6] = 4 }
    SD.db.targets.blinding = 4
    SD:OpenSteps({ blind }, "Restock")
    FireEvent("BANKFRAME_OPENED"); FireEvent("BANKFRAME_CLOSED")
    SD:CloseSteps()
    assert(Sum(0, 4, 5140) == 5 and Sum(0, 4, id) == 4, "deposit makes room for the withdrawal")
    -- Reagent Economy: Flash Powder isn't tracked, but what's beyond your number still goes in
    local savedEconomy = SD.HasReagentEconomy
    SD.HasReagentEconomy = function() return true end
    slots = { [0] = { { itemID = 5140, stackCount = 8 } }, [6] = {} }
    assert(SD:ExtraSupplies()[5140] == 3, "Flash Powder with the perk")
    SD.HasReagentEconomy = savedEconomy
    -- Restocker keeps more: its number wins
    local savedAmount = SD.RestockerAmount
    SD.RestockerAmount = function(_, item) return item == 5140 and 7 or nil end
    assert(SD:ExtraSupplies()[5140] == 1, "Restocker's larger number")
    SD.RestockerAmount = savedAmount
    -- poisons: only your best rank, unless lower ranks count; then those go first
    local instant = SD.BY_KEY.instant
    local best, savedInstant, savedIgnore = SD:EntryItem(instant), SD.db.targets.instant, SD.db.ignoreLowerRanks
    local low = instant.ranks[1].item
    assert(low ~= best, "a lower rank to test with")
    SD.db.targets.instant = 10
    slots = { [0] = { { itemID = best, stackCount = 12 }, { itemID = low, stackCount = 5 } }, [6] = {} }
    SD.db.ignoreLowerRanks = true
    local extra = SD:ExtraSupplies()
    assert(extra[best] == 2 and not extra[low], "best rank only")
    SD.db.ignoreLowerRanks = false
    extra = SD:ExtraSupplies()
    assert(extra[low] == 5 and extra[best] == 2, "lower ranks first")
    SD.db.targets.instant, SD.db.ignoreLowerRanks, SD.db.targets.flash = savedInstant, savedIgnore, savedFlash
    SD.db.depositExtra = false
    SD.db.targets.blinding = savedTarget
    C_Container, Enum, BAGS, BANK = savedCI, savedEnum, savedBags, savedBank
    GetCursorInfo, ClearCursor, C_Item.GetItemMaxStackSizeByID = nil, nil, nil
end
do -- Reagent Economy: poisons without reagents
    local savedTS, savedBags, savedSpell = C_TradeSkillUI, BAGS, IsPlayerSpell
    local instant, blind
    for _, e in ipairs(SD:AllEntries()) do
        if e.key == "instant" then instant = e elseif e.key == "blinding" then blind = e end
    end
    BAGS = {}
    local crafted
    local function Kinds()
        local t = {}
        for _, s in ipairs(SD:PlanSteps({ instant })) do t[#t + 1] = s.kind end
        return table.concat(t, ",")
    end
    local function Client(free)
        C_TradeSkillUI = setmetatable({
            HasNoReagentCost = free, CraftRecipe = function(id, n) crafted = { id, n } end,
            IsTradeSkillReady = function() return true end,
            GetBaseProfessionInfo = function() return { professionName = "Poisons" } end,
        }, { __index = savedTS })
    end
    local rank = SD:BestRank(instant)
    Client(function() return false end)
    assert(not SD:IsFree(rank) and next(SD:ReagentsToBuy(instant)), "without the perk: reagents")
    assert(Kinds():find("vendor"), "without the perk: a vendor stop, " .. Kinds())
    Client(function(id) return SD.POISON_RECIPES[id] == true end)
    assert(SD:IsFree(rank) and not SD:IsFree(blind.ranks[1]), "poisons only")
    assert(not next(SD:ReagentsToBuy(instant)) and next(SD:ReagentsToBuy(blind)), "Fadeleaf is still bought")
    assert(Kinds() == "craft", "straight to making it: " .. Kinds())
    for id in pairs(SD:ShoppingList()) do
        assert(id == 5140 or id == 3818 or id == 2452 or id == 159 or id == 7676, "no poison reagents, got " .. id)
    end
    -- a run: one click, then one craft per press of the wheel or Space
    local savedTime, now, bound = GetTime, 1000, {}
    GetTime = function() return now end
    SetOverrideBindingClick = function(_, _, key, button) bound[key] = button end
    ClearOverrideBindings = function() bound = {} end
    local made = 0
    local function Press() local before = crafted; crafted = nil; ShadyDealerCraftNext:GetScript("OnClick")(ShadyDealerCraftNext); local did = crafted ~= nil; crafted = crafted or before; return did end
    local function Cast()
        FireEvent("UNIT_SPELLCAST_START", "player", "x", rank.recipe)
        assert(not Press(), "nothing while casting")
        now = now + 3
        FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", rank.recipe)
        FireEvent("UNIT_SPELLCAST_STOP", "player", "x", rank.recipe)
        made = made + 1
    end
    local total = SD:Shortfall(instant)
    SD:OpenSteps({ instant })
    SD:DoStep(SD:CurrentSteps()[1])
    assert(crafted and crafted[1] == rank.recipe and crafted[2] == 1, "the click makes the first, with empty bags")
    assert(bound.MOUSEWHEELUP and bound.MOUSEWHEELDOWN and bound.SPACE == "ShadyDealerCraftNext", "keys bound")
    assert(not Press(), "press and release count once")
    Cast()
    assert(ShadyDealerSteps.action.sdLabel:GetText() == (total - 1) .. " to go (click to stop)", ShadyDealerSteps.action.sdLabel:GetText())
    FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 12345)
    assert(SD:CraftRun().left == total - 1, "another spell doesn't count")
    while SD:CraftRun() do assert(Press(), "next"); Cast(); assert(made <= total, "never too many") end
    assert(made == total and not next(bound), "exactly the target, keys given back")
    -- a finished step keeps the amount it started with
    BAGS = {}; SD:OpenSteps({ instant })
    BAGS = { [rank.item] = total - 1 }; SD:RefreshSteps()
    BAGS = { [rank.item] = total }; SD:RefreshSteps()
    local _, done = SD:CurrentSteps()
    assert(#done == 1 and done[1].title:find("Make " .. total), "done: " .. tostring(done[1] and done[1].title))
    BAGS = {}; SD:OpenSteps({ instant })
    -- every way out gives the keys back
    local function Start() now = now + 5; SD:DoStep(SD:CurrentSteps()[1]); assert(SD:CraftRun() and next(bound), "started") end
    Start(); SD:DoStep(SD:CurrentSteps()[1]); assert(not SD:CraftRun() and not next(bound), "click again stops")
    Start(); FireEvent("PLAYER_REGEN_DISABLED"); assert(not SD:CraftRun() and not next(bound), "combat stops")
    Start(); FireEvent("TRADE_SKILL_CLOSE"); assert(not next(bound), "closing Poisons stops")
    Start(); now = now + 21; ShadyDealerCraftNext:GetScript("OnUpdate")(); assert(not next(bound), "idle stops")
    Start(); FireEvent("UNIT_SPELLCAST_START", "player", "x", rank.recipe); FireEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "x", rank.recipe)
    now = now + 1; assert(Press(), "after a cancelled craft the next press tries again")
    SD:CloseSteps(); assert(not next(bound), "closing the guide stops")
    -- the window not open yet: the click opens it, the next press crafts
    local ready, opened = false, nil
    C_TradeSkillUI.IsTradeSkillReady = function() return ready end
    C_TradeSkillUI.OpenTradeSkill = function(id) opened = id return true end
    crafted = nil; now = now + 5
    SD:Craft(instant)
    assert(opened == SD.POISONS_SKILL_LINE and not crafted and SD:CraftRun(), "opens Poisons, run waits")
    ready = true
    assert(Press(), "first press once it's open")
    SD:StopRun(true)
    GetTime = savedTime
    -- Vanish is free too: Flash Powder isn't tracked, but your number is kept
    local flash = SD.SUPPLIES[1]
    assert(flash.key == "flash" and SD.db.targets.flash > 0, "flash has a saved target")
    assert(SD:Target(flash) == 0 and not SD:IsLow(flash) and not SD:ShoppingList()[5140], "no Flash Powder with the perk")
    for _, e in ipairs(SD:RestockEntries()) do assert(e ~= flash, "not in Restock") end
    FireEvent("TRAIT_CONFIG_UPDATED")
    local savedAlert, said = SD.Alert, nil
    SD.Alert = function(_, msg) said = msg end
    BAGS = { [rank.item] = 1000 }; SD:CheckStock(); BAGS = {}; SD:CheckStock()
    assert(said and said:find("free to make") and not said:find("Flash Powder") and not said:find("vendor"), "alert: " .. tostring(said))
    SD.Alert = savedAlert
    for _, k in ipairs(SD:BarOrder()) do assert(k ~= "flash", "not on the bar") end
    Client(function() return false end)
    FireEvent("TRAIT_CONFIG_UPDATED")
    assert(SD:Target(flash) == SD.db.targets.flash and SD:ShoppingList()[5140], "back when the perk is reset")
    -- the call fails or is missing: judged by the perk, poisons only
    IsPlayerSpell = function(id) return id == 1225503 or savedSpell(id) end
    Client(function() error("no") end)
    assert(SD:IsFree(rank) and not SD:IsFree(blind.ranks[1]), "falls back to the perk")
    Client(nil)
    assert(SD:IsFree(rank), "no such call: the perk")
    IsPlayerSpell = savedSpell
    assert(not SD:IsFree(rank), "no perk, no call: reagents")
    assert(table.concat(SD:StatusLines(), " "):find("Reagent Economy perk"), "in the status")
    C_TradeSkillUI, BAGS = savedTS, savedBags
    FireEvent("TRAIT_CONFIG_UPDATED")
end
-- Lockboxes: the bar's Pick Lock button, and mail in -> pick -> mail back
do
    local G = _G
    local names = { "C_Container", "C_TooltipInfo", "ItemLocation", "C_SkillInfo", "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxItem",
        "TakeInboxItem", "hooksecurefunc", "IsPlayerSpell", "GetCursorInfo", "ClearCursor", "HasSendMailItem", "GetSendMailItem",
        "ClickSendMailItemButton", "SendMail", "ClearSendMail", "GetTime", "time", "InCombatLockdown" }
    local saved, savedGuid = {}, C_Item.GetItemGUID
    for _, n in ipairs(names) do saved[n] = G[n] end
    local now, skill, inbox, bag, letter, cursor, mailed, mailable = 5000, 100, {}, {}, nil, nil, {}, true
    GetTime = function() return now end
    time = function() return now end
    IsPlayerSpell = function(id) return id == 1804 or saved.IsPlayerSpell(id) end
    C_SkillInfo = { GetNumSkillLines = function() return 1 end,
        GetSkillLineInfo = function() return { skillID = 633, rank = skill, modifier = 0, tempPoints = 0 } end }
    local function Tip(b) return b and { lines = { { leftText = "Box" }, { leftText = b.locked and "Locked" or "Right Click to Open" } } } end
    C_TooltipInfo = { GetBagItem = function(_, s) return Tip(bag[s]) end, GetInboxItem = function(i) return Tip(inbox[i]) end }
    ItemLocation = { CreateFromBagAndSlot = function(_, _, s) return s end }
    C_Item.GetItemGUID = function(s) return bag[s] and bag[s].guid end
    C_Container = {
        GetContainerNumSlots = function(b) return b == 0 and 8 or 0 end,
        GetContainerNumFreeSlots = function() return 4, 0 end,
        GetContainerItemInfo = function(b, s) local x = b == 0 and bag[s]; return x and { itemID = x.id, stackCount = 1 } or nil end,
        PickupContainerItem = function(_, s) cursor = s end,
    }
    GetCursorInfo = function() if cursor then return "item" end end
    ClearCursor = function() cursor = nil end
    ClickSendMailItemButton = function() if mailable then letter, cursor = cursor, nil end end
    HasSendMailItem = function(i) return i == 1 and letter ~= nil end
    GetSendMailItem = function() if letter then return "Box", bag[letter].id end end
    ClearSendMail = function() letter = nil end
    SendMail = function(to, _, body) mailed[#mailed + 1] = { to = to, guid = bag[letter].guid, body = body } end
    GetInboxNumItems = function() return #inbox end
    GetInboxHeaderInfo = function(i) local m = inbox[i]
        return nil, nil, m.from, "hi", 0, m.cod or 0, 30, 1, true, m.returned, false, m.from ~= "Auction House", false end
    GetInboxItem = function(i, a) local m = inbox[i]; if m and a == 1 then return "Box", m.id, nil, 1 end end
    local hold = false
    local function Deliver(m) for s = 1, 8 do if not bag[s] then bag[s] = m; break end end; FireEvent("BAG_UPDATE_DELAYED") end
    TakeInboxItem = function(i) local m = table.remove(inbox, i); if not hold then TAKEN = m end end
    hooksecurefunc = function(name, fn)
        if name ~= "TakeInboxItem" then return end
        local f = TakeInboxItem
        -- the hook sees the letter as it still is: the game hands the item over later
        TakeInboxItem = function(i, a) fn(i, a); f(i, a) end
    end
    local function Frame_() return ShadyDealerLockboxGo end
    local function Click()
        local b = Frame_()
        assert(b._scripts.OnClick == nil, "the game's secure click is never replaced")
        local aimed = b:GetAttribute("type1") == "spell" and b:GetAttribute("target-slot")
        b._scripts.PostClick(b, "LeftButton", true)
        b._scripts.PostClick(b, "LeftButton", false)
        if TAKEN then local m = TAKEN; TAKEN = nil; Deliver(m) end
        if aimed then
            assert(bag[aimed].locked, "only ever aims at a locked box")
            bag[aimed].locked = false
            FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 1804)
        end
        now = now + 1
    end
    local function Sent() bag[letter] = nil; letter = nil; FireEvent("MAIL_SEND_SUCCESS") end

    -- two identical boxes from two friends, one too hard, and mail that isn't a friend's locked box
    inbox = { { from = "Bob", id = 4634, guid = "g1", locked = true }, { from = "Al", id = 4634, guid = "g2", locked = true },
        { from = "Cy", id = 5758, guid = "g3", locked = true }, { from = "Auction House", id = 4634, guid = "g4", locked = true },
        { from = "Di", id = 4634, guid = "g5", locked = true, cod = 5 }, { from = "Ed", id = 4634, guid = "g6", locked = true, returned = true },
        { from = "Flo", id = 4634, guid = "g7" }, { from = "Gus", id = 999, guid = "g8" } }
    -- one of your own, the same kind: picked by the bar, never mailed
    bag[1] = { id = 4634, guid = "mine", locked = true }
    FireEvent("MAIL_SHOW")
    assert(ShadyDealerLockboxes and ShadyDealerLockboxes:IsShown(), "window opens")
    assert(SD:LockboxStep().kind == "take" and SD:LockboxStep().left == 2, "two to do: " .. SD:LockboxStep().left)
    assert(SD:LockboxStep().tooHard.id == 5758, "Cy's box needs more skill")
    for _, who in ipairs({ { "Bob", "g1" }, { "Al", "g2" } }) do
        assert(Frame_():GetAttribute("type1") == nil, "nothing to cast yet")
        Click()
        local st = SD:LockboxStep()
        assert(st.kind == "pick" and st.box.guid == who[2] and st.box.from == who[1], "pick next: " .. st.kind)
        assert(Frame_():GetAttribute("target-slot") == st.box.slot, "aimed at it")
        Click()
        assert(SD:LockboxStep().kind == "send" and Frame_():GetAttribute("type1") == nil, "send next, spell off")
        -- a letter of your own is left alone
        SendMailNameEditBox = { GetText = function() return "Zed" end }
        Click(); assert(#mailed == 0 or mailed[#mailed].guid ~= who[2], "your own letter first")
        SendMailNameEditBox = nil
        -- refused by the game: nothing sent, nothing left on the cursor
        mailable = false; Click(); mailable = true
        assert(not cursor and not letter and (#mailed == 0 or mailed[#mailed].guid ~= who[2]), "refused cleanly")
        Click()
        local last = mailed[#mailed]
        assert(last and last.to == who[1] and last.guid == who[2], "back to the one who sent it")
        assert(last.body == "Lockpicking brought to you by The ShadyDealer", "signed")
        Click(); assert(mailed[#mailed] == last, "not sent twice while waiting")
        -- MAIL_FAILED: emptying the letter makes the game say MAIL_SEND_SUCCESS (Forever, Dec 25), which isn't a send
        for _, first in ipairs({ true, false }) do
            local clear, printed = ClearSendMail, #PRINTS
            ClearSendMail = function() letter = nil; FireEvent("MAIL_SEND_SUCCESS") end
            if first then FireEvent("UI_ERROR_MESSAGE", 1, "Some reason") end
            FireEvent("MAIL_FAILED")
            if not first then FireEvent("UI_ERROR_MESSAGE", 1, "Some reason") end
            ClearSendMail = clear
            local said = table.concat(PRINTS, " ", printed + 1)
            assert(said:find("refused") and not said:find("Sent "), "says it wasn't sent: " .. said)
            assert(not first or said:find("Some reason"), "with the game's reason")
            assert(ShadyDealerLockboxes.note._text == nil or ShadyDealerLockboxes.note._text:find("Some reason"), "in the window too")
            assert(SD.char.lockboxes[who[2]] and SD:LockboxStep().kind == "send", "still knows who it's from, can try again")
            SD.db.lockboxNote = first
            Click(); assert(#mailed > 0 and mailed[#mailed] ~= last and mailed[#mailed].to == who[1], "sent again")
            assert((mailed[#mailed].body ~= "") == first, "the line has a switch")
            last = mailed[#mailed]
        end
        SD.db.lockboxNote = true
        Sent()
        assert(not SD.char.lockboxes[who[2]], "forgotten once sent")
    end
    -- names as Forever may give them, a box taken out of the letter meanwhile, and the mailbox closing
    do
        local after, later, n = C_Timer.After, {}, #mailed
        local slot = 8
        local function Case(from, to)
            bag[slot] = { id = 4634, guid = "n" }
            SD.char.lockboxes.n = { from = from, id = 4634, at = now, locked = true }
            FireEvent("BAG_UPDATE_DELAYED")
            Click()
            assert(#mailed == n + 1 and mailed[#mailed].to == to, from .. " -> " .. tostring(mailed[#mailed].to))
            n = #mailed
            Sent()
        end
        Case("Ann Smith", "Ann Smith"); Case("Ann Smith-camwowus1realm2x", "Ann Smith"); Case("Ann-Smith", "Ann Smith"); Case("Ann", "Ann")
        for _, how in ipairs({ "out", "closed" }) do
            bag[slot] = { id = 4634, guid = "n" }
            SD.char.lockboxes.n = { from = "Ann Smith", id = 4634, at = now, locked = true }
            FireEvent("BAG_UPDATE_DELAYED")
            C_Timer.After = function(t, fn) if t == 0.5 then later[#later + 1] = fn else fn() end end
            Click()
            C_Timer.After = after
            assert(#mailed == n and #later == 1 and SD:LockboxStep().kind == "wait", "waits before sending")
            if how == "out" then letter = nil else SD:LockboxMailClosed(); letter = nil end
            later[1](); later = {}
            assert(#mailed == n, how .. ": nothing sent")
        end
        -- "Internal Bag Error": it was only just picked. It goes again by itself, and other boxes don't wait for it
        local tick
        for _, f in ipairs(EVENT_FRAMES) do if f._events and f._events.UI_ERROR_MESSAGE and f._events.MAIL_SEND_SUCCESS then tick = f._scripts.OnUpdate end end
        local function Fail(first)
            if first then FireEvent("UI_ERROR_MESSAGE", 1, "Internal Bag Error") end
            FireEvent("MAIL_FAILED")
            if not first then FireEvent("UI_ERROR_MESSAGE", 1, "Internal Bag Error") end
        end
        SD.char.lockboxes.n.from, SD.char.lockboxes.n.locked = "Ann Smith", true
        bag[slot] = { id = 4634, guid = "n" }
        FireEvent("MAIL_SHOW"); FireEvent("BAG_UPDATE_DELAYED")
        Click(); assert(#mailed == n + 1)
        local printed = #PRINTS
        Fail(true)
        assert(#PRINTS == printed and SD:LockboxStep().later, "quietly waits")
        SD:LockboxMailClosed(); FireEvent("MAIL_SHOW"); FireEvent("BAG_UPDATE_DELAYED"); Click(); Fail(true); table.remove(mailed)
        assert(SD:LockboxStep().later == 4, "counts down: " .. tostring(SD:LockboxStep().later))
        tick(nil, 1); assert(#mailed == n + 1, "not before its time")
        now = now + 5; tick(nil, 1); assert(#mailed == n + 2, "goes again without a click")
        tick(nil, 1); assert(#mailed == n + 2, "once")
        Fail(true)
        bag[7] = { id = 4634, guid = "n2", locked = true }
        SD.char.lockboxes.n2 = { from = "Bea Jones", id = 4634, at = now, locked = true }
        assert(SD:LockboxStep().kind == "pick" and SD:LockboxStep().box.guid == "n2", "the next box meanwhile")
        bag[7] = nil; SD.char.lockboxes.n2 = nil
        for i = 3, 6 do now = now + 30; tick(nil, 1); assert(#mailed == n + i, "try " .. i); Fail(true) end
        now = now + 60; tick(nil, 1); assert(#mailed == n + 6, "then it stops")
        assert(table.concat(PRINTS, " ", printed + 1):find("Internal Bag Error") and SD:LockboxStep().kind == "send", "and says why")
        Click(); Fail(false); assert(SD:LockboxStep().later, "a click starts over; reason after the failure works too")
        SD:LockboxMailClosed(); now = now + 60; tick(nil, 1); assert(#mailed == n + 7, "never by itself after the mailbox closed")
        Click(); Sent(); assert(not SD.char.lockboxes.n, "sent in the end")
        for _ = 1, 8 do table.remove(mailed) end
        bag[slot] = nil; SD.char.lockboxes.n = nil
        for _ = 1, 4 do table.remove(mailed) end
    end
    assert(#mailed == 6 and SD:LockboxStep().kind == "none" and #inbox == 6, "done; the rest stays in the mail")
    assert(bag[1].locked, "your own box wasn't touched")
    -- the bar: your own box, one click each
    SD:LayoutHUD()
    local order = table.concat(SD:BarOrder(), ",")
    assert(order:find("shop,picklock"), "next to the vendor button: " .. order)
    local pb = ShadyDealerPickLock
    assert(pb:GetAttribute("type1") == "spell" and pb:GetAttribute("target-slot") == 1, "aimed at your box")
    bag[1].locked = false; SD:LayoutHUD()
    assert(pb:GetAttribute("type1") == nil and pb:GetAttribute("target-slot") == nil, "a picked box is never aimed at")
    bag[1] = { id = 5758, guid = "hard", locked = true }; SD:LayoutHUD()
    assert(pb:GetAttribute("type1") == nil, "too hard: not aimed at")
    skill = 300; SD:LayoutHUD(); assert(pb:GetAttribute("type1") == "spell", "enough skill now")
    -- just picked but still reading Locked: not picked again
    pb._scripts.PostClick(pb, "LeftButton", false)
    FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 1804)
    assert(pb:GetAttribute("type1") == nil, "settling")
    now = now + 5; SD:LayoutHUD(); assert(pb:GetAttribute("type1") == "spell", "still locked: offered again")
    -- combat: the buttons are left as they are
    InCombatLockdown = function() return true end
    bag[1] = nil; SD:UpdateHUD(); assert(pb:GetAttribute("type1") == "spell", "untouched in combat")
    InCombatLockdown = saved.InCombatLockdown
    -- by hand, two identical boxes from two people at once: not guessed
    SD.db.lockboxMail = true
    inbox = { { from = "Bob", id = 4634, guid = "h1", locked = true }, { from = "Al", id = 4634, guid = "h2", locked = true } }
    bag = {}
    hold = true
    TakeInboxItem(1, 1); TakeInboxItem(1, 1)
    hold = false
    bag[1] = { id = 4634, guid = "h1", locked = true }; bag[2] = { id = 4634, guid = "h2", locked = true }
    FireEvent("BAG_UPDATE_DELAYED")
    assert(not SD.char.lockboxes.h1 and not SD.char.lockboxes.h2, "unsure: left alone")
    bag = {}
    -- the mailbox's own button: there with no lockboxes at all, opens and closes the window
    inbox = {}
    MailFrame = CreateFrame("Frame"); rawset(MailFrame, "CloseButton", CreateFrame("Button", nil, MailFrame))
    FireEvent("MAIL_CLOSED"); MailFrame:Hide(); ShadyDealerLockboxes:Hide(); MailFrame:Show()
    FireEvent("MAIL_SHOW")
    local mbtn = ShadyDealerMailButton
    assert(mbtn and mbtn:IsShown() and mbtn:GetParent() == MailFrame, "button on the mailbox")
    assert(not ShadyDealerLockboxes:IsShown(), "no boxes: the window waits for a click")
    mbtn._scripts.OnClick(mbtn, "LeftButton")
    assert(ShadyDealerLockboxes:IsShown(), "opens when empty")
    FireEvent("MAIL_INBOX_UPDATE"); assert(ShadyDealerLockboxes:IsShown(), "and stays")
    mbtn._scripts.OnClick(mbtn, "LeftButton")
    assert(not ShadyDealerLockboxes:IsShown(), "click again closes")
    mbtn._scripts.OnClick(mbtn, "LeftButton")
    FireEvent("MAIL_CLOSED"); MailFrame:Hide(); FireEvent("BAG_UPDATE_DELAYED")
    assert(not ShadyDealerLockboxes:IsShown(), "closes with the mailbox")
    -- WoW Forever: no MAIL_CLOSED, only the mail window hiding, or the interaction ending
    for _, how in ipairs({ "hide", "interaction" }) do
        MailFrame:Show(); FireEvent("MAIL_SHOW")
        mbtn._scripts.OnClick(mbtn, "LeftButton")
        assert(ShadyDealerLockboxes:IsShown() and SD:MailboxOpen(), "open")
        MailFrame:Hide()
        if how == "hide" then MailFrame._scripts.OnHide(MailFrame) else FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17) end
        assert(not SD:MailboxOpen() and not ShadyDealerLockboxes:IsShown(), "window closes with the mailbox: " .. how)
    end
    MailFrame:Show(); FireEvent("MAIL_SHOW")
    -- switched off, or not a lockpicker
    SD.db.lockboxMail = false; SD:Changed("settings"); FireEvent("BAG_UPDATE_DELAYED")
    assert(not ShadyDealerLockboxes:IsShown() and not mbtn:IsShown(), "switched off")
    SD.db.lockboxMail = true
    SD.db.hud.showPickLock = false; SD:LayoutHUD()
    assert(not table.concat(SD:BarOrder(), ","):find("picklock"), "hidden by the switch")
    SD.db.hud.showPickLock = true
    -- in a trade: only for a locked box in the "Will not be traded" slot
    do
        local link, tip
        TradeFrame = CreateFrame("Frame"); TradeFrame:Hide()
        local waiting
        GetTradeTargetItemInfo = function(i) if i == 7 and link then return "Box", 1, 1, 1, true, waiting, 1 end end
        GetTradeTargetItemLink = function(i) return i == 7 and link or nil end
        C_TooltipInfo.GetTradeTargetItem = function(i) return i == 7 and tip or nil end
        local function Put(id, locked) link = id and ("item:" .. id); tip = id and Tip({ locked = locked }); FireEvent("TRADE_TARGET_ITEM_CHANGED") end
        skill = 100
        FireEvent("TRADE_SHOW")
        Put(4634, true); assert(not ShadyDealerTradePick, "no trade window: nothing")
        TradeFrame:Show()
        Put(nil); assert(not ShadyDealerTradePick, "empty slot: nothing")
        Put(4634, false); assert(not ShadyDealerTradePick, "not locked: nothing")
        Put(4634, true)
        local tb = ShadyDealerTradePick
        assert(tb and tb:IsShown() and tb.glow:IsShown(), "glows when you can pick it")
        assert(tb:GetAttribute("type1") == "macro" and tb:GetAttribute("macrotext1") == "/cast Pick Lock\n/click TradeRecipientItem7ItemButton", "picks that slot")
        -- too hard: still there, no glow, no spell, and the reason on hover
        Put(5758, true)
        assert(tb:IsShown() and not tb.glow:IsShown() and tb:GetAttribute("type1") == nil, "too hard: no glow, no cast")
        local savedTip, told = SD.Style.Tooltip, nil
        SD.Style.Tooltip = function(_, _, lines) told = lines end
        tb._scripts.OnEnter(tb)
        SD.Style.Tooltip = savedTip
        assert(told[1]:find("isn't high enough") and told[2][2] == 225 and told[3][2] == 100, "says why")
        -- a rogue too low to know Pick Lock: the same grey icon, with its own reason
        do
            local knows = IsPlayerSpell
            IsPlayerSpell = function(id) return id ~= 1804 and knows(id) end
            Put(4634, true)
            assert(tb:IsShown() and not tb.glow:IsShown() and tb:GetAttribute("type1") == nil and tb:GetAttribute("macrotext1") == nil, "doesn't know it: grey")
            local tipWas = SD.Style.Tooltip
            SD.Style.Tooltip = function(_, _, lines) told = lines end
            tb._scripts.OnEnter(tb)
            SD.Style.Tooltip = tipWas
            assert(told[1]:find("don't know Pick Lock") and told[2][2] == 70, "says why")
            IsPlayerSpell = knows
            Put(4634, true); assert(tb.glow:IsShown(), "learned: glows")
        end
        -- the spell waits on the box until both accept: the icon goes, and says so once
        Put(4634, true)
        tb._scripts.PostClick(tb, "LeftButton", false)
        waiting = "Pick Lock"; FireEvent("TRADE_TARGET_ITEM_CHANGED")
        assert(not tb:IsShown() and PRINTS[#PRINTS]:find("both accept"), "spell waiting: gone")
        local said = #PRINTS
        FireEvent("TRADE_UPDATE"); assert(#PRINTS == said, "said once")
        waiting = nil; FireEvent("TRADE_TARGET_ITEM_CHANGED"); assert(tb:IsShown(), "spell taken off again: back")
        -- picked: gone, even while the box still reads Locked; a new box brings it back
        Put(4634, true)
        tb._scripts.PostClick(tb, "LeftButton", false)
        FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 1804)
        FireEvent("TRADE_UPDATE"); assert(not tb:IsShown(), "picked: gone")
        Put(nil); Put(4634, true); assert(tb:IsShown(), "another box: back")
        -- left alone in combat; gone with the trade, and with the switch
        InCombatLockdown = function() return true end
        Put(nil); assert(tb:IsShown(), "not touched in combat")
        InCombatLockdown = saved.InCombatLockdown
        Put(4634, true); TradeFrame:Hide(); FireEvent("TRADE_CLOSED"); assert(not tb:IsShown(), "trade over")
        TradeFrame:Show(); FireEvent("TRADE_SHOW"); assert(tb:IsShown(), "shown again")
        SD.db.lockboxTrade = false; FireEvent("TRADE_UPDATE"); assert(not tb:IsShown(), "switched off")
        SD.db.lockboxTrade = true
        TradeFrame, GetTradeTargetItemLink, GetTradeTargetItemInfo = nil, nil, nil
    end
    FireEvent("MAIL_CLOSED")
    MailFrame = nil
    for _, n in ipairs(names) do G[n] = saved[n] end
    C_Item.GetItemGUID = savedGuid
    TAKEN = nil
    SD:LayoutHUD()
end
-- Dec 26: what your bags can make comes before any trip
do
    local inst, blind = SD.BY_KEY.instant, SD.BY_KEY.blinding
    local savedBags, savedBank, t = BAGS, BANK, SD.db.targets
    local ti, tb = t.instant, t.blinding
    local oldTrain = SD.TrainableRanks
    SD.TrainableRanks = function() return {} end
    SD:CloseSteps()
    t.instant, t.blinding = 20, 10
    local rank = SD:BestRank(inst)
    local powder = SD:EntryItem(blind)
    local function Plan()
        local out = {}
        for _, s in ipairs(SD:PlanSteps({ blind, inst })) do
            out[#out + 1] = s.kind .. (s.kind == "craft" and (":" .. s.entry.key .. ":" .. s.count) or "")
        end
        return table.concat(out, " ")
    end
    local function Carry(crafts)
        BAGS = {}
        for id, per in pairs(rank.reagents) do BAGS[id] = per * crafts end
    end
    -- Kevin's case: powder in the bank, poison reagents in the bags
    BANK = { [powder] = 10 }
    Carry(20)
    assert(Plan() == "craft:instant:20 bank", "make first, bank last: " .. Plan())
    -- reagents in the bank: that trip still comes before the poison
    BAGS, BANK = {}, {}
    for id, per in pairs(rank.reagents) do BANK[id] = per * 20 end
    BANK[powder] = 10
    assert(Plan() == "bank craft:instant:20", "fetch, then make: " .. Plan())
    -- enough for 8 of 20: those now, the rest after the trip
    Carry(8); BANK = { [powder] = 10 }
    local p = Plan()
    assert(p:find("^craft:instant:8 bank ") and p:find("vendor") and p:find("craft:instant:12$"), "split: " .. p)
    SD:OpenSteps({ blind, inst }, "x")
    local steps, done = SD:CurrentSteps()
    assert(steps[1].part and steps[1].key ~= steps[#steps].key, "two steps, two keys")
    -- fetching the rest first: one whole batch, and nothing ticked as made
    Carry(20); SD:Changed("bags")
    steps, done = SD:CurrentSteps()
    assert(steps[1].count == 20 and not steps[1].part, "whole batch now")
    for _, d in ipairs(done) do assert(not d.title:find("^Make"), "not made: " .. d.title) end
    -- making the part ticks it off
    Carry(8); SD:OpenSteps({ blind, inst }, "x")
    BAGS = { [rank.item] = 8 }; SD:Changed("bags")
    steps, done = SD:CurrentSteps()
    assert(#done == 1 and done[1].title:find("^Make 8 "), "part made: " .. tostring(done[1] and done[1].title))
    assert(steps[1].kind == "bank" and steps[#steps].count == 12, "then the trip and the other 12")
    SD:CloseSteps()
    SD.TrainableRanks = oldTrain
    t.instant, t.blinding = ti, tb
    BAGS, BANK = savedBags, savedBank
end
-- loading screens: bags read as empty, so nothing is said until they're back
do
    local savedBags, savedAlert, after, savedCount = BAGS, SD.Alert, C_Timer.After, SD.db.alertLowStock
    local said, queue, now = {}, {}, 0
    SD.db.alertLowStock = true
    SD.Alert = function(_, msg) said[#said + 1] = msg end
    C_Timer.After = function(t, fn) queue[#queue + 1] = { now + t, fn } end
    local function Pass(secs)
        local stop = now + secs
        while true do
            local best
            for i, q in ipairs(queue) do if q[1] <= stop and (not best or q[1] < queue[best][1]) then best = i end end
            if not best then break end
            local q = table.remove(queue, best); now = q[1]; q[2]()
        end
        now = stop
    end
    local full = {}
    for _, e in ipairs(SD:AllEntries()) do
        if e.item then full[e.item] = 1000 end
        for _, r in ipairs(e.ranks or {}) do if r.item then full[r.item] = 1000 end end
    end
    local function Low() local n = 0; for _, m in ipairs(said) do if m:find("Low on", 1, true) or m:find("low on", 1, true) then n = n + 1 end end return n end
    BAGS = full; FireEvent("BAG_UPDATE_DELAYED"); Pass(10); said = {}
    -- a long loading screen with bag events in it
    FireEvent("BAG_UPDATE_DELAYED"); FireEvent("PLAYER_LEAVING_WORLD"); BAGS = {}
    Pass(5); FireEvent("UNIT_INVENTORY_CHANGED", "player"); FireEvent("GROUP_JOINED"); Pass(20)
    FireEvent("PLAYER_ENTERING_WORLD"); FireEvent("BAG_UPDATE_DELAYED"); Pass(1)
    BAGS = full; Pass(20)
    assert(Low() == 0, "false warning: " .. table.concat(said, " | "))
    -- bags still empty when the wait ends, back a second later
    FireEvent("PLAYER_LEAVING_WORLD"); BAGS = {}; Pass(5); FireEvent("PLAYER_ENTERING_WORLD"); Pass(4)
    BAGS = full; Pass(20)
    assert(Low() == 0, "slow bags: " .. table.concat(said, " | "))
    -- two loading screens in a row: the first one's timer doesn't end the second's wait
    FireEvent("PLAYER_ENTERING_WORLD"); Pass(1); FireEvent("PLAYER_LEAVING_WORLD"); BAGS = {}
    Pass(3); assert(not SD:BagsReady(), "still loading"); Pass(10)
    FireEvent("PLAYER_ENTERING_WORLD"); BAGS = full; Pass(20)
    assert(Low() == 0 and SD:BagsReady(), "second loading screen")
    -- really running out still warns, once, also across a loading screen
    BAGS = {}; FireEvent("BAG_UPDATE_DELAYED"); Pass(10)
    assert(Low() == 1, "a real warning: " .. Low())
    FireEvent("PLAYER_LEAVING_WORLD"); Pass(5); FireEvent("PLAYER_ENTERING_WORLD"); Pass(20)
    assert(Low() == 1, "said once")
    -- ran out just before the loading screen: said after it
    BAGS = full; FireEvent("BAG_UPDATE_DELAYED"); Pass(10); said = {}
    BAGS = {}; FireEvent("PLAYER_LEAVING_WORLD"); Pass(5); FireEvent("PLAYER_ENTERING_WORLD"); Pass(20)
    assert(Low() == 1, "real warning after loading: " .. Low())
    C_Timer.After, SD.Alert, BAGS, SD.db.alertLowStock = after, savedAlert, savedBags, savedCount
end
return table.concat(PRINTS, "\n")
'''
out = lua.execute(TEST)
print(out)
print("SMOKE OK")
