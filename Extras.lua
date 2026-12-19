-- ShadyDealer: working with the rest of your setup.
--   Bank and alts   your own bank counts toward targets (the guide adds a bank step);
--                   Syndicator, when installed, tells what your other characters hold.
--   Restocker       when it restocks the same items, ShadyDealer buys only the rest.
--   Prices          what a vendor charges (learned at vendors, or from Auctionator's
--                   cache) and Auction House prices from Auctionator: the guide shows
--                   costs, checks your gold, and buys at whichever is cheaper.
--   Dungeons        a check of your supplies when you enter a dungeon or join a group.
--   New ranks       a note when your trainer has a better poison rank for you.
--   /sd status      what ShadyDealer sees of all of this.
local _, SD = ...
local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

-------------------------------------------------------------------------------
-- Bank and alts
-------------------------------------------------------------------------------
-- In your bank (the game remembers it after you've opened the bank once).
function SD:BankCount(itemID)
    if self.db.useBank == false then return 0 end
    local all = GetItemCount(itemID, true, false) or 0
    return math.max(0, all - self:Count(itemID))
end

local function Loaded(name)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) or false
end

-- Your other characters (same faction and realm) holding itemID, from Syndicator:
-- { { name = "Bankalt", count = 40 }, ... }, most first.
function SD:AltCounts(itemID)
    local out = {}
    if self.db.useAlts == false or not Loaded("Syndicator") then return out end
    local api = type(Syndicator) == "table" and Syndicator.API
    if not (api and api.GetInventoryInfoByItemID) then return out end
    local ok, info = pcall(api.GetInventoryInfoByItemID, itemID, true, true)
    if not (ok and type(info) == "table" and type(info.characters) == "table") then return out end
    local me = UnitName("player")
    for _, c in ipairs(info.characters) do
        local n = (c.bags or 0) + (c.bank or 0) + (c.mail or 0)
        if c.character ~= me and n > 0 then out[#out + 1] = { name = c.character, count = n } end
    end
    table.sort(out, function(a, b) return a.count > b.count end)
    return out
end

-- "Bankalt 40, Altchar 12" for an item, or nil.
function SD:AltText(itemID)
    local parts = {}
    for i, a in ipairs(self:AltCounts(itemID)) do
        if i > 3 then break end
        parts[#parts + 1] = ("%s %d"):format(a.name, a.count)
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

-------------------------------------------------------------------------------
-- Restocker
-------------------------------------------------------------------------------
-- Restocker's own amount for itemID in its current profile, or nil.
function SD:RestockerAmount(itemID)
    if not Loaded("Restocker") or type(RestockerSettings) ~= "table" then return nil end
    local profiles = RestockerSettings.profiles
    local list = type(profiles) == "table" and profiles[RestockerSettings.currentProfile or "default"]
    if type(list) ~= "table" then return nil end
    for _, rec in pairs(list) do
        if type(rec) == "table" and rec.itemID == itemID and (rec.amount or 0) > 0 then return rec.amount end
    end
    return nil
end

-- How many Restocker will buy at a vendor (it tops your bags up to its own amount).
function SD:RestockerWillBuy(itemID)
    local amount = self:RestockerAmount(itemID)
    if not amount then return 0 end
    return math.max(0, amount - self:Count(itemID))
end

-- Items both addons restock: { "Flash Powder (Restocker keeps 20)", ... }
function SD:RestockerOverlap()
    local out = {}
    local seen = {}
    local function Check(id)
        if seen[id] then return end
        seen[id] = true
        local a = self:RestockerAmount(id)
        if a then out[#out + 1] = ("%s (Restocker keeps %d)"):format(self:ItemName(id), a) end
    end
    for _, entry in ipairs(self:AllEntries()) do
        if self:Target(entry) > 0 and entry.kind == "vendor" then Check(entry.item) end
    end
    for _, id in pairs(self.REAGENT) do Check(id) end
    table.sort(out)
    return out
end

-------------------------------------------------------------------------------
-- Prices
-------------------------------------------------------------------------------
local AUCTIONATOR_ID = "ShadyDealer"

-- Copper for one item at a vendor: learned at vendors, else Auctionator's vendor cache.
function SD:VendorPrice(itemID)
    local learned = self.global.prices[itemID]
    if learned then return learned end
    if Loaded("Auctionator") and Auctionator and Auctionator.API and Auctionator.API.v1 then
        local ok, p = pcall(Auctionator.API.v1.GetVendorPriceByItemID, AUCTIONATOR_ID, itemID)
        if ok and type(p) == "number" and p > 0 then return p end
    end
    return nil
end

-- Copper for one at the Auction House, from Auctionator's last scan.
function SD:AuctionPrice(itemID)
    if not (Loaded("Auctionator") and Auctionator and Auctionator.API and Auctionator.API.v1) then return nil end
    local ok, p = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, AUCTIONATOR_ID, itemID)
    if ok and type(p) == "number" and p > 0 then return p end
    return nil
end

-- Remember what this vendor charges for everything ShadyDealer buys.
function SD:LearnPrices()
    if not (GetMerchantNumItems and GetMerchantItemID) then return end
    for i = 1, GetMerchantNumItems() do
        local id = GetMerchantItemID(i)
        if id and (self.REAGENT_SET[id] or self.ITEM_VENDORS[id]) then
            local price, batch = self:MerchantItem(i)
            if price and price > 0 then self.global.prices[id] = math.floor(price / math.max(1, batch or 1) + 0.5) end
        end
    end
end

-- Copper for buying `items` ({ [id] = n }) at a vendor or the Auction House; the
-- second value is true when some price is unknown.
function SD:CostOf(items, atAuction)
    local total, unknown = 0, false
    for id, n in pairs(items) do
        local p = atAuction and self:AuctionPrice(id) or (not atAuction and self:VendorPrice(id))
        if p then total = total + p * n else unknown = true end
    end
    return total, unknown
end

-- Should itemID come from the Auction House instead of a vendor? Only when both
-- prices are known and the Auction House is cheaper.
function SD:CheaperAtAuction(itemID)
    if self.db.preferCheaper == false then return false end
    local ah, vendor = self:AuctionPrice(itemID), self:VendorPrice(itemID)
    return ah ~= nil and vendor ~= nil and ah < vendor
end

-------------------------------------------------------------------------------
-- New poison ranks at the trainer
-------------------------------------------------------------------------------
-- Ranks your level allows that you haven't learned, best per poison, for poisons
-- you track: { { entry = ..., rank = ..., index = i }, ... }
function SD:TrainableRanks()
    local out = {}
    if not self:RecipeDataKnown() then return out end -- can't tell what you know yet
    local level = UnitLevel("player") or 1
    for _, entry in ipairs(self:AllEntries()) do
        if entry.ranks and not entry.cook and self:Target(entry) > 0 then
            local _, knownIndex = self:BestRank(entry)
            knownIndex = knownIndex or 0
            for i = #entry.ranks, knownIndex + 1, -1 do
                local rank = entry.ranks[i]
                if level >= rank.level and not self:KnowsRecipe(rank) then
                    out[#out + 1] = { entry = entry, rank = rank, index = i }
                    break
                end
            end
        end
    end
    return out
end

local function RankName(t)
    local name = SD:ItemName(t.rank.item)
    return name
end

function SD:CheckNewRanks()
    if self.db.alertNewRanks == false then return end
    local list = self:TrainableRanks()
    if #list == 0 then return end
    local names = {}
    for i, t in ipairs(list) do names[i] = RankName(t) end
    local text = table.concat(names, ", ")
    if self.char.lastRankAlert == text then return end   -- said this already
    self.char.lastRankAlert = text
    self:Alert(("Your rogue trainer can teach you %s. /sd steps shows the way."):format(text))
end

-------------------------------------------------------------------------------
-- Before a dungeon
-------------------------------------------------------------------------------
function SD:LowForDungeon()
    local out = {}
    for _, entry in ipairs(self:AllEntries()) do
        -- Only what's actually low (the "Low at % of target" setting), not one or two short.
        if self:Available(entry) and self:IsLow(entry) then
            out[#out + 1] = ("%s %d/%d"):format(self:ItemName(self:EntryItem(entry)), self:Have(entry), self:Target(entry))
        end
    end
    return out
end

local lastDungeonCheck = 0
function SD:CheckBeforeDungeon(why)
    if self.db.alertDungeon == false then return end
    if GetTime() - lastDungeonCheck < 60 then return end   -- one check per trip
    local low = self:LowForDungeon()
    if #low == 0 then return end
    lastDungeonCheck = GetTime()
    self:Alert(("%s: low on %s."):format(why, table.concat(low, ", ")))
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("GROUP_JOINED")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if not SD.isRogue then return end
    if event == "PLAYER_ENTERING_WORLD" then
        local inside, kind = IsInInstance()
        if inside and (kind == "party" or kind == "raid") then
            C_Timer.After(4, function() SD:CheckBeforeDungeon("Entering a dungeon") end)
        end
    elseif event == "GROUP_JOINED" then
        C_Timer.After(2, function() SD:CheckBeforeDungeon("Joined a group") end)
    elseif event == "PLAYER_LEVEL_UP" then
        C_Timer.After(2, function() SD:CheckNewRanks() end)
    elseif event == "PLAYER_LOGIN" then
        C_Timer.After(8, function()
            SD:CheckNewRanks()
            local overlap = SD:RestockerOverlap()
            if #overlap > 0 and SD.char.lastRestockerNote ~= table.concat(overlap, ",") then
                SD.char.lastRestockerNote = table.concat(overlap, ",")
                SD:Print("Restocker also restocks " .. table.concat(overlap, ", ")
                    .. ". ShadyDealer buys only what Restocker won't.")
            end
        end)
    end
end)

-------------------------------------------------------------------------------
-- /sd status
-------------------------------------------------------------------------------
local function YesNo(b) return b and "|cff33ff33yes|r" or "|cffff5555no|r" end

function SD:StatusLines()
    local L = {}
    L[#L + 1] = ("ShadyDealer v%s on a %s, level %d."):format(self.version, self.isRogue and "rogue" or "non-rogue",
        UnitLevel("player") or 0)
    L[#L + 1] = ("Profile: %s (%d of your characters use it)."):format(self.profileName, self:ProfileUsers(self.profileName))
    -- recipes
    local known = {}
    for _, entry in ipairs(self:AllEntries()) do
        local rank, index, sure = self:BestRank(entry)
        if entry.ranks and rank then
            known[#known + 1] = ("%s %s%s"):format(self:ItemName(entry.isPoison and rank.item or entry.item),
                entry.isPoison and ("(rank " .. index .. ")") or "", sure and "" or " (guessed by level)")
        end
    end
    L[#L + 1] = "Recipes: " .. (#known > 0 and table.concat(known, ", ") or "none known yet (open Poisons once)")
    local trainable = self:TrainableRanks()
    if #trainable > 0 then
        local n = {}
        for i, t in ipairs(trainable) do n[i] = RankName(t) end
        L[#L + 1] = "At your trainer: " .. table.concat(n, ", ")
    end
    -- what's short, and where it would go
    local list = self:ShoppingList()
    local need = {}
    for id, n in pairs(list) do need[#need + 1] = ("%d %s"):format(n, self:ItemName(id)) end
    table.sort(need)
    L[#L + 1] = "To buy: " .. (#need > 0 and table.concat(need, ", ") or "nothing")
    local best = next(list) and self:BestStop(list)
    if best then L[#L + 1] = ("Best vendor: %s, %s"):format(self:DescribeVendor(best)) end
    -- other addons
    local spf = self.HasShortestPath and self:HasShortestPath()
    L[#L + 1] = ("Shortest Path Forever: %s%s"):format(YesNo(spf),
        spf and (self.db.useShortestPath == false and " (switched off)" or " (routes the arrow)") or "")
    if spf then
        local missing = self:UnsyncedFlightContinents({ 0, 1 })
        if #missing > 0 then
            L[#L + 1] = "  Flight points not synced on: " .. table.concat(
                (function() local t = {} for i, c in ipairs(missing) do t[i] = c == 0 and "Eastern Kingdoms" or "Kalimdor" end return t end)(), ", ")
        else
            L[#L + 1] = "  Flight points synced on both continents"
        end
    end
    L[#L + 1] = "EllesmereUI poison reminders: " .. YesNo(self:EllesmereRemindsPoisons())
    L[#L + 1] = "Syndicator (alts): " .. YesNo(Loaded("Syndicator"))
    L[#L + 1] = "Auctionator (prices): " .. YesNo(Loaded("Auctionator"))
    local overlap = self:RestockerOverlap()
    L[#L + 1] = "Restocker: " .. YesNo(Loaded("Restocker"))
        .. (#overlap > 0 and (" (also restocks " .. table.concat(overlap, ", ") .. ")") or "")
    L[#L + 1] = "TomTom: " .. YesNo(TomTom ~= nil)
    return L
end

function SD:PrintStatus()
    for _, line in ipairs(self:StatusLines()) do self:Print(line) end
end
