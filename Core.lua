-- ShadyDealer: stock counts, shopping list, alerts, vendor auto-buy and crafting.
local ADDON, SD = ...
_G.ShadyDealer = SD

SD.version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "1.0.0"
-- A copy straight from the repository still has the packager's placeholder.
if SD.version:find("@", 1, true) then SD.version = "dev" end
SD.version = SD.version:gsub("^v", "")   -- release tags are "v1.0.0"; the window adds its own "v"

local DEFAULTS = {
    targets = {},              -- [key] = how many to keep; filled from Data.lua defaults
    warnPct = 50,              -- low: at or below this share of the target (half by default)
    alertLowStock = true,
    -- alertMissingPoison / alertExpiring: nil until you choose. Then they are on,
    -- unless EllesmereUI's buff reminders already remind you about weapon poisons.
    expiringMins = 5,
    alertSound = true,
    alertChat = true,
    autoBuy = true,
    buyReagents = true,        -- buy poison reagents as well as Flash Powder
    goldCap = 10,              -- ask before spending more than this (gold) in one visit
    ignoreLowerRanks = true,   -- only the best rank you know counts toward a poison target
    useTomTom = true,
    useShortestPath = true,
    useBank = true,            -- supplies in your bank count (the guide adds a bank step)
    takeFromBank = true,       -- take the guide's bank items out when you open the bank
    depositExtra = false,      -- put what's over your targets in the bank when you open it
    useAlts = true,            -- show what your other characters hold (Syndicator)
    preferCheaper = true,      -- buy at the Auction House when Auctionator says it's cheaper
    lockboxTrade = true,       -- the Pick Lock icon beside the trade window (Lockbox.lua)
    lockboxNote = true,        -- a line in the returned letter saying who picked it (Lockbox.lua)
    lockboxMail = true,        -- the lockbox window beside the mailbox (Lockbox.lua)
    alertDungeon = true,       -- check supplies when entering a dungeon or joining a group
    alertNewRanks = true,      -- say when your trainer has a better poison rank
    mainHandPoison = "instant",
    offHandPoison = "crippling",
    minimap = { hide = false, angle = 225 },  -- the minimap button
    steps = {                  -- the step-by-step guide window
        enabled = true,        -- open it when you click to craft and are short on reagents
        point = "CENTER", relPoint = "CENTER", x = 0, y = 120,
    },
    alertText = {              -- where the on-screen alerts show, and how big (Alerts.lua)
        point = "TOP", relPoint = "TOP", x = 0, y = -160, size = 16,
    },
    arrow = {                  -- the arrow that points to a vendor
        shown = true, scale = 1,
        point = "TOP", relPoint = "TOP", x = 0, y = -140,
    },
    hud = {
        shown = true, locked = false, scale = 1, iconSize = 30, spacing = 2,
        -- showWeapons: the main/off hand poison icons. nil until you choose: then shown,
        -- unless EllesmereUI's buff reminders already remind you about weapon poisons.
        showShop = true, showPickLock = true, showBlinding = true, showRestock = true, columns = 5,
        point = "CENTER", relPoint = "CENTER", x = 0, y = -220,
    },
}

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = DeepCopy(v) end
    return c
end

-------------------------------------------------------------------------------
-- Saved settings and profiles
--
-- ShadyDealerGlobalDB (account wide):
--   profiles[name] = every setting, and where the bar, arrow, guide and menu sit
--   chars["Name - Realm"] = the profile that character uses (none: "Default")
--   prices[itemID] = vendor prices seen, copper per item
-- ShadyDealerDB (per character): only what is true of this rogue alone, such as
-- the poison recipes it has learned and the alerts it has already been shown.
--
-- SD.db is the profile in use, SD.char this character's own table.
-------------------------------------------------------------------------------
SD.DEFAULT_PROFILE = "Default"
local SCHEMA = 7
local CHAR_KEYS = { learned = true, lastRankAlert = true, lastRestockerNote = true, profilesMoved = true, mail = true, lockboxes = true }

-- Older settings, saved by earlier versions, brought up to date.
local function Upgrade(p)
    -- Version 2: the weapon alerts were plain "on" defaults before; let them
    -- follow EllesmereUI's reminder unless they were switched off on purpose.
    if (p.schema or 1) < 2 then
        if p.alertMissingPoison == true then p.alertMissingPoison = nil end
        if p.alertExpiring == true then p.alertExpiring = nil end
        p.schema = 2
    end
    -- Version 3: the bar's main/off hand icons follow EllesmereUI's reminder too.
    if p.schema < 3 then
        if type(p.hud) == "table" and p.hud.showWeapons == true then p.hud.showWeapons = nil end
        p.schema = 3
    end
    -- Version 4: a more compact bar (30 px icons, 2 px gaps) unless the size was changed on purpose.
    if p.schema < 4 then
        local hud = p.hud
        if type(hud) == "table" then
            if hud.iconSize == 34 then hud.iconSize = nil end
            if hud.spacing == 4 then hud.spacing = nil end
        end
        p.schema = 4
    end
    -- Version 5: "low" is half the target (was a quarter) unless it was changed on purpose.
    if p.schema < 5 then
        if p.warnPct == 25 then p.warnPct = nil end
        p.schema = 5
    end
    -- Version 6: Thistle Tea is a full supply now (cooked or bought), kept at 5,
    -- unless a number was picked on purpose (it used to start at 0, counted only).
    if p.schema < 6 then
        if type(p.targets) == "table" and p.targets.thistle == 0 then p.targets.thistle = nil end
        p.schema = 6
    end
    -- Version 7: Wound and Mind-numbing Poison are kept at 10 like Crippling (they
    -- started at 0), and the bar is 5 icons across: the poisons get a row of their own.
    if p.schema < 7 then
        if type(p.targets) == "table" then
            if p.targets.wound == 0 then p.targets.wound = nil end
            if p.targets.numbing == 0 then p.targets.numbing = nil end
        end
        if type(p.hud) == "table" and p.hud.columns == 3 then p.hud.columns = nil end
        p.schema = 7
    end
end

function SD:CharKey()
    local name = UnitName and UnitName("player") or "?"
    local realm = GetRealmName and GetRealmName() or ""
    return realm ~= "" and (name .. " - " .. realm) or name
end

function SD:InitDB()
    ShadyDealerDB = ShadyDealerDB or {}
    ShadyDealerGlobalDB = ShadyDealerGlobalDB or {}
    local g, char = ShadyDealerGlobalDB, ShadyDealerDB
    g.profiles = g.profiles or {}
    g.chars = g.chars or {}
    g.prices = g.prices or {}
    local key = self:CharKey()

    -- Before profiles (1.0.x) every setting was saved per character. Move them out once:
    -- the first character to load becomes the shared "Default" profile; any other
    -- character's old settings are kept as a profile of its own name, to pick if wanted.
    if not char.profilesMoved then
        local old = {}
        for k, v in pairs(char) do
            if not CHAR_KEYS[k] then old[k] = v; char[k] = nil end
        end
        if type(old.prices) == "table" then
            for id, price in pairs(old.prices) do g.prices[id] = g.prices[id] or price end
        end
        old.prices = nil
        if next(old) then
            local name = g.profiles[self.DEFAULT_PROFILE] and key or self.DEFAULT_PROFILE
            if g.profiles[name] == nil then g.profiles[name] = old end
        end
        char.profilesMoved = true
    end
    char.learned = char.learned or {}
    char.mail = char.mail or {}       -- what waits in the mailbox (Extras.lua)

    local name = g.chars[key]
    if not (name and g.profiles[name]) then name = self.DEFAULT_PROFILE; g.chars[key] = nil end
    g.profiles[name] = g.profiles[name] or { schema = SCHEMA }
    local p = g.profiles[name]
    Upgrade(p)
    CopyDefaults(DEFAULTS, p)
    for k, entry in pairs(self.BY_KEY) do
        if p.targets[k] == nil then p.targets[k] = entry.default or 0 end
    end
    self.db, self.char, self.global, self.profileName = p, char, g, name
end

-- Everything that reads a setting or a position, after the profile changed under it.
function SD:ProfileChanged()
    self:Changed("position")
    self:Changed("settings")
    self:Changed("profile")
end

function SD:ResetSettings()
    wipe(self.db)
    self.db.schema = SCHEMA
    self:InitDB()
    self:ProfileChanged()
end

function SD:ProfileNames()
    local names = {}
    for name in pairs(self.global.profiles) do names[#names + 1] = name end
    table.sort(names, function(a, b)
        if a == self.DEFAULT_PROFILE then return true elseif b == self.DEFAULT_PROFILE then return false end
        return a:lower() < b:lower()
    end)
    return names
end

-- How many of your characters use a profile (this one included).
function SD:ProfileUsers(name)
    local n = 0
    local key = self:CharKey()
    local seen = false
    for char, used in pairs(self.global.chars) do
        if used == name then n = n + 1; if char == key then seen = true end end
    end
    if name == self.profileName and not seen then n = n + 1 end
    return n
end

-- Use a profile on this character. A name that doesn't exist yet makes a new
-- profile, starting as a copy of the one in use now (or of copyFrom).
function SD:SetProfile(name, copyFrom)
    local g = self.global
    if not g.profiles[name] then
        local src = g.profiles[copyFrom or self.profileName] or {}
        g.profiles[name] = DeepCopy(src)
    end
    g.chars[self:CharKey()] = (name ~= self.DEFAULT_PROFILE) and name or nil
    self:InitDB()
    self:ProfileChanged()
end

-- Copy every setting of another profile into the one in use.
function SD:CopyProfile(from)
    local src = self.global.profiles[from]
    if not src or from == self.profileName then return end
    wipe(self.db)
    for k, v in pairs(DeepCopy(src)) do self.db[k] = v end
    self:InitDB()
    self:ProfileChanged()
end

-- Delete a profile you aren't using. Characters that used it go back to Default.
function SD:DeleteProfile(name)
    local g = self.global
    if name == self.profileName or not g.profiles[name] then return end
    if name == self.DEFAULT_PROFILE then
        g.profiles[name] = { schema = SCHEMA }   -- Default always exists: it's reset instead
    else
        g.profiles[name] = nil
        for char, used in pairs(g.chars) do if used == name then g.chars[char] = nil end end
    end
    self:Changed("profile")
end

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

function SD:Count(itemID)
    return GetItemCount(itemID, false, false) or 0
end

function SD:ItemName(itemID)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
    return name or self.FALLBACK_NAMES[itemID] or ("item " .. itemID)
end

function SD:ItemIcon(itemID)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
    return icon or 134400 -- question mark
end

function SD:Print(msg)
    local r, g, b = 0.86, 0.65, 0.5
    if self.Style then r, g, b = self.Style.Accent() end
    print(("|cff%02x%02x%02xShadyDealer|r %s"):format(r * 255, g * 255, b * 255, msg))
end

function SD:Money(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper)
    end
    return GetMoneyString and GetMoneyString(copper) or tostring(copper)
end

-- Listeners: the tracker bar and the options pages refresh through here.
SD.listeners = {}
function SD:OnChange(fn) self.listeners[#self.listeners + 1] = fn end
function SD:Changed(why)
    for _, fn in ipairs(self.listeners) do
        local ok, err = pcall(fn, why)
        if not ok then geterrorhandler()(err) end
    end
end

-------------------------------------------------------------------------------
-- Ranks and stock
-------------------------------------------------------------------------------
local function KnowsRecipe(rank)
    return SD:KnowsRecipe(rank)
end

function SD:KnowsRecipe(rank)
    if SD.char and SD.char.learned[rank.recipe] then return true end
    if IsPlayerSpell and IsPlayerSpell(rank.recipe) then return true end
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
        local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, rank.recipe)
        if ok and info and info.learned then return true end
    end
    return false
end

-- While the Poisons window is open the game lists every recipe you know: remember
-- them, so the best rank is known even when the window is closed.
function SD:ScanRecipes()
    local TS = C_TradeSkillUI
    if not (TS and TS.GetRecipeInfo and TS.IsTradeSkillReady and TS.IsTradeSkillReady()) then return false end
    local found = false
    for _, entry in ipairs(self:AllEntries()) do
        for _, rank in ipairs(entry.ranks or {}) do
            local ok, info = pcall(TS.GetRecipeInfo, rank.recipe)
            if ok and info and info.learned and not self.char.learned[rank.recipe] then
                self.char.learned[rank.recipe] = true
                found = true
            end
        end
    end
    if found then self:Changed("recipes") end
    return found
end

-- Does the game tell us about any rogue recipe at all? If it does, trust it;
-- if not (profession data not loaded), we guess by level instead.
function SD:RecipeDataKnown()
    for _, entry in ipairs(self:AllEntries()) do
        for _, rank in ipairs(not entry.cook and entry.ranks or {}) do
            if KnowsRecipe(rank) then return true end
        end
    end
    return false
end

-- Does this character have Cooking?
function SD:HasCooking()
    for _, id in ipairs(self.COOKING_SPELLS) do
        if IsPlayerSpell and IsPlayerSpell(id) then return true end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local cooking = PROFESSIONS_COOKING or "Cooking"
        for i = 1, GetNumSkillLines() do
            if GetSkillLineInfo(i) == cooking then return true end
        end
    end
    return false
end

-- The best rank this character can make.
function SD:BestRank(entry)
    if not entry.ranks then return nil end
    -- Thistle Tea: only with Cooking and the recipe, never guessed by level
    if entry.cook then
        local rank = entry.ranks[1]
        if self:HasCooking() and KnowsRecipe(rank) then return rank, 1, true end
        return nil
    end
    for i = #entry.ranks, 1, -1 do
        if KnowsRecipe(entry.ranks[i]) then return entry.ranks[i], i, true end
    end
    if self:RecipeDataKnown() then return nil end
    local level = UnitLevel("player") or 1
    for i = #entry.ranks, 1, -1 do
        local rank = entry.ranks[i]
        if level >= rank.level and not rank.book then return rank, i, false end
    end
    return nil
end

-- The poison to put on a weapon: the highest rank in your bags, else the best you know.
function SD:ApplyItem(entry)
    if not entry.isPoison then return entry.item end
    for i = #entry.ranks, 1, -1 do
        if self:Count(entry.ranks[i].item) > 0 then return entry.ranks[i].item end
    end
    return self:EntryItem(entry)
end

-- The item this entry is counted as (the best rank for poisons).
function SD:EntryItem(entry)
    if entry.isPoison then
        local rank = self:BestRank(entry)
        return rank and rank.item or entry.ranks[1].item
    end
    return entry.item
end

function SD:Have(entry)
    if entry.isPoison then
        if self.db.ignoreLowerRanks then return self:Count(self:EntryItem(entry)) end
        local n = 0
        for _, r in ipairs(entry.ranks) do n = n + self:Count(r.item) end
        return n
    end
    return self:Count(entry.item)
end

-- 0 (not tracked) for what you no longer need: Flash Powder with Reagent Economy.
-- Your number stays saved for when the perk is reset.
function SD:Target(entry)
    if self:NotNeeded(entry) then return 0 end
    return self.db.targets[entry.key] or 0
end

function SD:NotNeeded(entry)
    return entry.perkFree == true and self:HasReagentEconomy()
end

function SD:Shortfall(entry)
    return math.max(0, self:Target(entry) - self:Have(entry))
end

function SD:IsLow(entry)
    local target = self:Target(entry)
    if target <= 0 then return false end
    return self:Have(entry) <= math.floor(target * self.db.warnPct / 100)
end

-- Can this character use the entry at all yet (level, learned)?
function SD:Available(entry)
    if entry.cook then return true end   -- cook it, or buy it at the Auction House
    if entry.isPoison or entry.kind == "craft" then return self:BestRank(entry) ~= nil end
    if entry.spells then
        for _, id in ipairs(entry.spells) do
            if IsPlayerSpell and IsPlayerSpell(id) then return true end
        end
        return false
    end
    return true
end

-- Does this character know a spell that uses the entry (Blind for Blinding Powder)?
-- Entries with no such spell count as known. If the game can't say, assume yes.
function SD:KnowsEntrySpell(entry)
    if not entry.spells then return true end
    local known = IsPlayerSpell or IsSpellKnown
    if not known then return true end
    for _, id in ipairs(entry.spells) do
        if known(id) then return true end
    end
    return false
end

function SD:AllEntries()
    local list = {}
    for _, s in ipairs(self.SUPPLIES) do list[#list + 1] = s end
    for _, p in ipairs(self.POISONS) do list[#list + 1] = p end
    return list
end

-- How many crafts make `count` items. A recipe can make several per craft
-- (Blinding Powder: 3), so this rounds up: at most makes - 1 extra (2 for Blinding Powder).
function SD:CraftsFor(rank, count)
    local makes = rank.makes or 1
    return math.ceil(math.max(0, count) / makes)
end

-- WoW Forever's Legacy perk Reagent Economy makes poisons without reagents. The game
-- answers per recipe (HasNoReagentCost), so Blinding Powder and Thistle Tea, which the
-- perk doesn't cover, still need theirs. Only a client without that call is judged by the perk.
SD.REAGENT_ECONOMY = { 1225503, 1262662 }   -- the perk, and its rogue effect

-- Known as a spell, or shown by the game making the first poison for free.
function SD:HasReagentEconomy()
    for _, id in ipairs(IsPlayerSpell and self.REAGENT_ECONOMY or {}) do
        if IsPlayerSpell(id) then return true end
    end
    return self:GameSaysFree(self.POISONS[1].ranks[1].recipe) == true
end

-- The game's own answer for a recipe: true, false, or nil when it can't say.
function SD:GameSaysFree(recipe)
    local TS = C_TradeSkillUI
    if not (TS and TS.HasNoReagentCost) then return nil end
    local ok, free = pcall(function() return TS.HasNoReagentCost(recipe) == true end)
    if ok then return free end
end

function SD:IsFree(rank)
    if not rank then return false end
    local free = self:GameSaysFree(rank.recipe)
    if free ~= nil then return free end
    return self.POISON_RECIPES[rank.recipe] == true and self:HasReagentEconomy()
end

-- The reagents one craft uses up: none when the game makes it for free.
function SD:ReagentsFor(rank)
    return self:IsFree(rank) and {} or rank.reagents
end

-- What to buy to reach every target: { [itemID] = count }.
-- Flash Powder directly; poisons and Blinding Powder as their reagents.
function SD:ShoppingList()
    local want = {}
    for _, entry in ipairs(self:AllEntries()) do
        local short = self:Available(entry) and self:Shortfall(entry) or 0
        -- finished ones waiting in your bank don't need making
        if short > 0 and entry.kind == "craft" and self.BankCount then
            short = math.max(0, short - self:BankCount(self:EntryItem(entry)) - self:MailCount(self:EntryItem(entry)))
        end
        if short > 0 then
            if entry.kind == "vendor" then
                want[entry.item] = (want[entry.item] or 0) + short
            elseif entry.kind == "craft" and self.db.buyReagents then
                local rank = self:BestRank(entry)
                if rank then
                    local crafts = self:CraftsFor(rank, short)
                    for reagent, per in pairs(self:ReagentsFor(rank)) do
                        want[reagent] = (want[reagent] or 0) + per * crafts
                    end
                end
            end
        end
    end
    local list = {}
    for itemID, n in pairs(want) do
        -- what's in your bags (reagents) and your bank counts
        local need = n - (SD.REAGENT_SET[itemID] and self:Count(itemID) or 0) - (self.BankCount and self:BankCount(itemID) or 0)
            - (self.MailCount and self:MailCount(itemID) or 0)
        if need > 0 then list[itemID] = need end
    end
    return list
end

SD.REAGENT_SET = {}
for _, id in pairs(SD.REAGENT) do SD.REAGENT_SET[id] = true end
SD.POISON_RECIPES = {}
for _, p in ipairs(SD.POISONS) do
    for _, r in ipairs(p.ranks) do SD.POISON_RECIPES[r.recipe] = true end
end

-------------------------------------------------------------------------------
-- Weapons
-------------------------------------------------------------------------------
local function IsWeapon(slot)
    local id = GetInventoryItemID("player", slot)
    if not id then return false end
    local classID = select(6, C_Item.GetItemInfoInstant(id))
    return classID == 2 -- Enum.ItemClass.Weapon
end

-- { [16] = { has, msLeft, charges }, [17] = ... } for the weapons equipped.
function SD:WeaponStatus()
    local hasMH, mhMs, mhCharges, _, hasOH, ohMs, ohCharges = GetWeaponEnchantInfo()
    local out = {}
    if IsWeapon(16) then out[16] = { has = hasMH, ms = mhMs or 0, charges = mhCharges or 0 } end
    if IsWeapon(17) then out[17] = { has = hasOH, ms = ohMs or 0, charges = ohCharges or 0 } end
    return out
end

-------------------------------------------------------------------------------
-- Alerts
-------------------------------------------------------------------------------
local warned = {}       -- [key] = true while that warning stands
local lastWeaponWarn = 0
local loading, loads = true, 0   -- true from the start of a loading screen until 3 s after it
local rechecking

-- During a loading screen the game counts everything in your bags as 0.
function SD:BagsReady() return not loading end

function SD:Alert(msg, key)
    if key and warned[key] then return end
    if key then warned[key] = true end
    self:ShowAlertText("ShadyDealer: " .. msg)
    if self.db.alertChat then self:Print(msg) end
    if self.db.alertSound and PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master") end
end

-- What's newly low is looked at again 2 s later, and only said if it's still low.
function SD:CheckStock(sure)
    if not self.db.alertLowStock or loading then return end
    local fresh, free = {}, false
    for _, entry in ipairs(self:AllEntries()) do
        local key = "low:" .. entry.key
        if self:Available(entry) and self:IsLow(entry) then
            if not warned[key] then
                if sure then warned[key] = true end
                local have, name = self:Have(entry), self:ItemName(self:EntryItem(entry))
                fresh[#fresh + 1] = ("%s %d/%d"):format(name, have, self:Target(entry))
                if entry.isPoison and self:IsFree(self:BestRank(entry)) then free = true end
            end
        else
            warned[key] = nil
        end
    end
    if #fresh > 0 and not sure then
        if rechecking then return end
        rechecking = true
        C_Timer.After(2, function() rechecking = nil; SD:CheckStock(true) end)
    elseif #fresh > 0 then
        -- free poisons (Reagent Economy) need making, not a vendor
        self:Alert("Low on " .. table.concat(fresh, ", ") .. (free and ". Your poisons are free to make: middle-click them on the bar."
            or ". Click the coin pouch on the bar for the nearest vendor."))
    end
end

-- Is EllesmereUI's AuraBuff Reminders set to remind you about weapon poisons?
function SD:EllesmereRemindsPoisons()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIAuraBuffReminders")
    local lite = EllesmereUI and EllesmereUI.Lite
    if not (loaded and lite and lite._dbRegistry) then return false end
    for _, db in pairs(lite._dbRegistry) do
        if db.svName == "EllesmereUIAuraBuffRemindersDB" or db.folder == "EllesmereUIAuraBuffReminders" then
            local p = db.profile
            local display = p and p.display
            if display and display.remindersEnabled == false then return false end
            return p and p.forever and p.forever.weaponImbue == true or false
        end
    end
    return false
end

-- A weapon alert setting as it stands: your choice, or by default on unless
-- EllesmereUI already reminds you (so you don't get the same warning twice).
function SD:WeaponAlert(key)
    local v = self.db[key]
    if v ~= nil then return v end
    return not self:EllesmereRemindsPoisons()
end

-- Show the main/off hand poison icons on the bar? Your choice, or by default
-- yes unless EllesmereUI already reminds you about weapon poisons.
function SD:ShowWeaponIcons()
    local v = self.db.hud.showWeapons
    if v ~= nil then return v end
    return not self:EllesmereRemindsPoisons()
end

function SD:CheckWeapons()
    if loading or InCombatLockdown() or UnitIsDeadOrGhost("player") then return end
    local missingOn, expiringOn = self:WeaponAlert("alertMissingPoison"), self:WeaponAlert("alertExpiring")
    if not (missingOn or expiringOn) then return end
    if (UnitLevel("player") or 1) < 20 then return end
    if GetTime() - lastWeaponWarn < 60 then return end
    local labels = { [16] = "Main hand", [17] = "Off hand" }
    for slot, st in pairs(self:WeaponStatus()) do
        local poisonKey = slot == 16 and self.db.mainHandPoison or self.db.offHandPoison
        local entry = self.BY_KEY[poisonKey]
        if entry and self:Have(entry) > 0 then
            if not st.has and missingOn then
                self:Alert(("%s has no poison. Click %s on the tracker bar."):format(labels[slot], entry.name))
                lastWeaponWarn = GetTime()
                return
            elseif st.has and expiringOn and st.ms < self.db.expiringMins * 60000 then
                self:Alert(("%s poison runs out in %d min."):format(labels[slot], math.ceil(st.ms / 60000)))
                lastWeaponWarn = GetTime()
                return
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Vendor auto-buy
-------------------------------------------------------------------------------
local MerchantItem
function SD:MerchantItem(i) return MerchantItem(i) end
MerchantItem = function(i)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then return info.price or 0, info.stackCount or 1, info.numAvailable or -1 end
    end
    local _, _, price, quantity, numAvailable = GetMerchantItemInfo(i)
    return price or 0, quantity or 1, numAvailable or -1
end

function SD:PlanPurchase()
    local list = self:ShoppingList()
    local plan, total = {}, 0
    for i = 1, GetMerchantNumItems() do
        local id = GetMerchantItemID(i)
        local need = id and list[id]
        -- Restocker tops your bags up too: buy only what it won't
        if need and self.RestockerWillBuy then need = need - self:RestockerWillBuy(id) end
        if need and need > 0 then
            -- Exact counts, even when the vendor lists it in bundles (vials come in 5s):
            -- the game sells any number and charges by the item, like Restocker buys.
            local price, batch, available = MerchantItem(i)
            batch = math.max(1, batch or 1)
            local count = need
            if available and available >= 0 then count = math.min(count, available * batch) end
            if count > 0 then
                local cost = math.ceil(price * count / batch)
                plan[#plan + 1] = { index = i, item = id, count = count, cost = cost }
                total = total + cost
            end
        end
    end
    return plan, total
end

function SD:BuyPlan(plan)
    local bought = {}
    for _, p in ipairs(plan) do
        -- at most a full stack per purchase
        local left = p.count
        local maxStack = math.max(1, GetMerchantItemMaxStack(p.index) or 20)
        while left > 0 do
            local n = math.min(left, maxStack)
            BuyMerchantItem(p.index, n)
            left = left - n
        end
        bought[#bought + 1] = ("%d %s"):format(p.count, self:ItemName(p.item))
    end
    if #bought > 0 then self:Print("Bought " .. table.concat(bought, ", ") .. ".") end
end

function SD:OnMerchantShow(force)
    if not (self.db.autoBuy or force) then return end
    local plan, total = self:PlanPurchase()
    if #plan == 0 then
        if force then self:Print("This vendor has nothing on your shopping list.") end
        return
    end
    if total > GetMoney() then
        self:Print(("Not enough money for your restock (%s)."):format(self:Money(total)))
        return
    end
    if total > self.db.goldCap * 10000 then
        local msg = ("Spend %s restocking rogue supplies here?"):format(self:Money(total))
        self.Style.Confirm("ShadyDealer", msg, "Buy", function() self:BuyPlan(plan) end)
    else
        self:BuyPlan(plan)
    end
end

-------------------------------------------------------------------------------
-- Crafting (each craft needs your click: the game does not let addons craft on their own)
-------------------------------------------------------------------------------
function SD:CanCraftCount(rank)
    if self:IsFree(rank) then return 9999 end   -- as many as you like
    local n = math.huge
    for reagent, per in pairs(rank.reagents) do
        n = math.min(n, math.floor(self:Count(reagent) / per))
    end
    return n == math.huge and 0 or n
end

-- Is the profession window that's open the one that makes `rank`? Forever's
-- C_TradeSkillUI.GetBaseProfessionInfo names the open profession and
-- GetProfessionInfoByRecipeID the recipe's; older clients name it in GetTradeSkillLine().
-- true when it can't tell (then the craft just tries).
function SD:ProfessionOpenFor(entry, rank)
    local TS = C_TradeSkillUI
    local want = entry.cook and "Cooking" or "Poisons"
    local line = entry.skillLine or self.POISONS_SKILL_LINE
    local okBase, base = false, nil
    if TS and TS.GetBaseProfessionInfo then okBase, base = pcall(TS.GetBaseProfessionInfo) end
    if okBase and type(base) == "table" and (base.professionID or base.professionName) then
        -- what the recipe belongs to, from the game; else the names and IDs ShadyDealer knows
        local ids, names = { [line] = true }, { [want] = true }
        if TS.GetProfessionInfoByRecipeID and rank then
            local ok, info = pcall(TS.GetProfessionInfoByRecipeID, rank.recipe)
            if ok and type(info) == "table" then
                for _, k in ipairs({ "professionID", "parentProfessionID" }) do if info[k] then ids[info[k]] = true end end
                for _, k in ipairs({ "professionName", "parentProfessionName" }) do if info[k] then names[info[k]] = true end end
            end
        end
        return (base.professionID and ids[base.professionID]) or (base.professionName and names[base.professionName]) or false
    end
    if GetTradeSkillLine then
        local name = GetTradeSkillLine()
        if type(name) == "string" and name ~= "" and name ~= "UNKNOWN" then
            local other = entry.cook and (PROFESSIONS_COOKING or "Cooking") or "Poisons"
            return name == want or name == other
        end
    end
    return true
end

-- Poisons that cost nothing (Reagent Economy): the game makes one per key press or
-- click, whatever number it's asked for, and refuses a craft with no press behind it.
-- So one click starts a run, and until it's done the mouse wheel and Space each craft
-- the next one. The keys go back to normal when the run ends, for whatever reason.
local RUN_KEYS = { "MOUSEWHEELUP", "MOUSEWHEELDOWN", "SPACE" }
local RUN_IDLE = 20        -- seconds without a craft before the keys are given back
local run                  -- { entry, rank, left, total, tried, active, casting }
local runner

function SD:CraftRun() return run end

function SD:StopRun(quiet)
    if not run then return end
    local r = run
    run = nil
    ClearOverrideBindings(runner)
    runner:Hide()
    if not quiet then
        self:Print(r.left <= 0 and ("Made %d %s."):format(r.total, self:ItemName(r.rank.item))
            or ("Stopped making %s: %d of %d made."):format(self:ItemName(r.rank.item), r.total - r.left, r.total))
    end
    self:Changed("run")
end

-- Craft the next one. Only from a press: a click, the wheel or Space.
function SD:CraftNext()
    if not run then return end
    local now = GetTime()
    if run.casting and now - run.active < 10 then return end   -- one at a time
    if run.tried and now - run.tried < 0.25 then return end    -- a press and its release count once
    local TS = C_TradeSkillUI
    if TS.IsTradeSkillReady and not TS.IsTradeSkillReady() then return end   -- the window is still loading
    if not self:ProfessionOpenFor(run.entry, run.rank) then return end
    run.tried = now
    pcall(TS.CraftRecipe, run.rank.recipe, 1)
end

local function BuildRunner()
    runner = CreateFrame("Button", "ShadyDealerCraftNext", UIParent)
    runner:SetSize(1, 1)
    runner:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    runner:RegisterForClicks("AnyDown", "AnyUp")
    runner:SetScript("OnClick", function() SD:CraftNext() end)
    runner:SetScript("OnUpdate", function()
        if run and GetTime() - run.active > RUN_IDLE then SD:StopRun() end
    end)
    runner:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if not run then return end
        if event == "PLAYER_REGEN_DISABLED" or event == "TRADE_SKILL_CLOSE" then SD:StopRun() return end
        if unit ~= "player" then return end
        if event == "UNIT_SPELLCAST_START" then
            run.casting, run.active = true, GetTime()
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            run.casting = false
            local ok, ours = pcall(function() return spellID == run.rank.recipe end)
            if ok and not ours then return end   -- something else you cast
            run.active, run.tried = GetTime(), nil
            run.left = run.left - 1
            if run.left <= 0 then SD:StopRun() else SD:Changed("run") end
        else
            run.casting = false
        end
    end)
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "TRADE_SKILL_CLOSE", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED",
        "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
        runner:RegisterEvent(e)
    end
    runner:Hide()
end

-- A click on a free poison: start a run, or (while it's running) the next craft from the
-- bar, stop from the guide's button.
function SD:CraftFree(entry, rank, count, fromSteps)
    if run and run.entry == entry then
        if fromSteps then self:StopRun() else self:CraftNext() end
        return
    end
    self:StopRun()
    local TS = C_TradeSkillUI
    local name = self:ItemName(rank.item)
    if not (TS and TS.CraftRecipe) then
        self:Print(("Open your Poisons profession and make %d %s."):format(count, name))
        return
    end
    if InCombatLockdown() then self:Print("You can't make poisons in combat.") return end
    if (TS.IsTradeSkillReady and not TS.IsTradeSkillReady()) or not self:ProfessionOpenFor(entry, rank) then
        if not (TS.OpenTradeSkill and pcall(TS.OpenTradeSkill, self.POISONS_SKILL_LINE)) then
            self:Print("Open Poisons from your spellbook, then click again to make " .. name .. ".")
            return
        end
    end
    if not runner then BuildRunner() end
    run = { entry = entry, rank = rank, left = count, total = count, active = GetTime(), casting = false }
    if count > 1 then
        for _, key in ipairs(RUN_KEYS) do SetOverrideBindingClick(runner, true, key, "ShadyDealerCraftNext") end
        self:Print(("Making %d %s. Keep rolling the mouse wheel or tapping Space: the game wants one press per poison. Moving cancels a craft.")
            :format(count, name))
    end
    runner:Show()
    self:CraftNext()
    self:Changed("run")
end

-- fromSteps: clicked in the step-by-step guide (don't open the guide again).
function SD:Craft(entry, fromSteps)
    self:ScanRecipes()
    local rank = self:BestRank(entry) -- always the highest rank you know
    -- crafts to reach the target (whole crafts: never more than makes - 1 extra)
    local want = rank and math.max(1, self:CraftsFor(rank, self:Shortfall(entry))) or 1
    -- Short on reagents (or the recipe): the step-by-step guide shows what to do.
    if not fromSteps and self.db.steps.enabled and self.OpenSteps
       and (not rank or self:CanCraftCount(rank) < want) and self:Shortfall(entry) > 0 then
        self:OpenSteps({ entry })
        return
    end
    local prof = entry.cook and "Cooking" or "Poisons"
    if not rank then
        if entry.cook then
            self:Print(("You need Cooking and the %s recipe to make it. Buy it at the Auction House instead."):format(self:ItemName(entry.item)))
        else
            self:Print("You can't make " .. (entry.name or self:ItemName(entry.item)) .. " yet.")
        end
        return
    end
    if self:IsFree(rank) then self:CraftFree(entry, rank, want, fromSteps) return end
    local can = self:CanCraftCount(rank)
    local name = self:ItemName(rank.item)
    if can == 0 then
        local vendorSells = true
        for reagent in pairs(rank.reagents) do
            if not (self.ITEM_VENDORS and self.ITEM_VENDORS[reagent]) then vendorSells = false end
        end
        if vendorSells then
            self:Print(("No reagents for %s. Find a vendor with /shady vendor."):format(name))
        else
            self:Print(("No reagents for %s. Open the Auction House and click it on the bar to shop for them."):format(name))
        end
        return
    end
    local n = math.min(want, can)          -- crafts
    local items = n * (rank.makes or 1)    -- what they make
    local what = items .. " " .. name .. ((rank.makes or 1) > 1 and (" (%d crafts)"):format(n) or "")
    local TS = C_TradeSkillUI
    if not (TS and TS.CraftRecipe) then
        self:Print("Open your " .. prof .. " profession and make " .. what .. ".")
        return
    end
    local ready = TS.IsTradeSkillReady and TS.IsTradeSkillReady()
    -- the right window: Poisons for poisons, Cooking for Thistle Tea
    if ready and not self:ProfessionOpenFor(entry, rank) then ready = false end
    if not ready then
        local opened = TS.OpenTradeSkill and pcall(TS.OpenTradeSkill, entry.skillLine or self.POISONS_SKILL_LINE)
        if opened then
            self:Print("Opened " .. prof .. ". Click Craft again to make " .. what .. ".")
        else
            self:Print("Open " .. prof .. " from your spellbook, then click Craft again to make " .. what .. ".")
        end
        return
    end
    local ok = pcall(TS.CraftRecipe, rank.recipe, n)
    if ok then
        self:Print(("Making %s. Moving cancels it."):format(what))
    else
        self:Print("The game would not start that craft. Open " .. prof .. " and make " .. name .. " there.")
    end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local pending

local function Refresh()
    pending = nil
    SD:Changed("bags")
    SD:CheckStock()
end

local function Queue()
    if pending then return end
    pending = true
    C_Timer.After(0.5, Refresh)
end

ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        SD:InitDB()
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        SD.isRogue = class == "ROGUE"
        SD.Style.Init()
        if SD.InitHUD then SD:InitHUD() end
        if SD.InitMinimapButton then SD:InitMinimapButton() end
        if SD.RegisterOptions then SD:RegisterOptions() end
        if not SD.isRogue then return end
        ev:RegisterEvent("BAG_UPDATE_DELAYED")
        ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        ev:RegisterEvent("PLAYER_LEAVING_WORLD")
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
        ev:RegisterEvent("UNIT_INVENTORY_CHANGED")
        ev:RegisterEvent("MERCHANT_SHOW")
        ev:RegisterEvent("LEARNED_SPELL_IN_SKILL_LINE")
        ev:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
        ev:RegisterEvent("TRADE_SKILL_SHOW")
        ev:RegisterEvent("PLAYER_LEVEL_UP")
        pcall(ev.RegisterEvent, ev, "TRAIT_CONFIG_UPDATED")   -- a Legacy perk taken or reset
        C_Timer.NewTicker(10, function() SD:CheckWeapons(); SD:Changed("tick") end)
        -- Ask the game for item names and icons now so the panel shows them.
        for _, entry in ipairs(SD:AllEntries()) do
            SD:ItemName(entry.item or entry.ranks[1].item)
            if entry.ranks then for _, r in ipairs(entry.ranks) do SD:ItemName(r.item) end end
        end
        for _, id in pairs(SD.REAGENT) do SD:ItemName(id) end
    elseif event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_SHOW" then
        SD:ScanRecipes()
        Queue()
    elseif event == "MERCHANT_SHOW" then
        C_Timer.After(0.2, function()
            if SD.LearnPrices then SD:LearnPrices() end
            SD:OnMerchantShow()
        end)
    elseif event == "TRAIT_CONFIG_UPDATED" then
        C_Timer.After(0.5, function() SD:Changed("recipes"); SD:CheckStock() end)   -- lays the bar out again
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if arg1 == "player" then Queue() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        loads = loads + 1
        local this = loads
        C_Timer.After(3, function()
            if this ~= loads then return end   -- another loading screen started
            loading = false
            Refresh(); SD:CheckWeapons()
        end)
    elseif event == "PLAYER_LEAVING_WORLD" then
        loading, loads = true, loads + 1
    elseif SD.isRogue then
        Queue()
    end
end)

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------
SLASH_SHADYDEALER1 = "/shady"
SLASH_SHADYDEALER2 = "/sd"
SLASH_SHADYDEALER3 = "/shadydealer"
SlashCmdList.SHADYDEALER = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "vendor" or cmd == "v" then
        SD:GoToBestVendor()
    elseif cmd == "list" then
        local any
        for itemID, n in pairs(SD:ShoppingList()) do
            any = true
            SD:Print(("Need %d %s"):format(n, SD:ItemName(itemID)))
        end
        if not any then SD:Print("Your supplies are stocked.") end
    elseif cmd == "buy" then
        if MerchantFrame and MerchantFrame:IsShown() then SD:OnMerchantShow(true) else SD:Print("Talk to a vendor first.") end
    elseif cmd == "steps" then
        SD:OpenSteps(SD:AllEntries(), "Restock everything")   -- worked out again from where you are
    elseif cmd == "status" then
        SD:PrintStatus()
    elseif cmd == "profile" or cmd == "profiles" then
        SD:OpenOptions("Profiles")
    elseif cmd == "alerts" or cmd == "alert" then
        SD:MoveAlertText()
    elseif cmd == "arrow" then
        if SD:ArrowTarget() then SD:HideArrow() else SD:GoToBestVendor() end
    elseif cmd == "bar" then
        SD.db.hud.shown = not SD.db.hud.shown
        SD:Changed("settings")
    elseif cmd == "help" then
        SD:Print("/shady or /sd opens the menu. Add vendor (point the arrow at the nearest vendor for what you need), arrow (hide or show the arrow), list (what you need), steps (step-by-step guide to restock everything), buy (restock at an open vendor), status (what ShadyDealer sees: recipes, other addons, flight points) bar (show or hide the tracker bar), alerts (move the alert text) or profile (the Profiles page: share settings between characters).")
    else
        SD:OpenOptions()
    end
end
