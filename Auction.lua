-- ShadyDealer: shopping at the Auction House.
-- Clicking a craftable supply (Blinding Powder) on the tracker bar while the Auction
-- House is open searches for the reagent you're short on and opens its buy page with
-- the amount already filled in. It never buys by itself: "Buy Now" is your click.
local _, SD = ...

local state = {}
local RESULTS_WAIT, RESULTS_RETRIES = 2, 4   -- seconds to wait for results, and retries
local HOLD_GAP, HOLD_TICKS = 0.1, 20         -- keep the amount for 2 s (Blizzard resets it to 1)

function SD:IsAuctionHouseOpen()
    return (AuctionHouseFrame and AuctionHouseFrame:IsShown())
        or (AuctionFrame and AuctionFrame:IsShown()) or false
end

-- What to buy to make the rest of an entry's target: reagentID -> count still missing.
-- Uses the best rank you know, or the first rank if you haven't learned it yet.
function SD:ReagentsToBuy(entry)
    local out = {}
    -- Thistle Tea without Cooking and the recipe: the tea itself
    if entry.cook and not self:BestRank(entry) then
        local short = self:Shortfall(entry)
        if short > 0 then out[entry.item] = short end
        return out
    end
    local rank = self:BestRank(entry) or (entry.ranks and entry.ranks[1])
    if not rank then return out end
    local crafts = self:CraftsFor(rank, self:Shortfall(entry))
    for reagent, per in pairs(self:ReagentsFor(rank)) do
        local need = per * crafts - self:Count(reagent)
        if need > 0 then out[reagent] = need end
    end
    return out
end

-- Type the name into the Auction House search and run it (fallback).
function SD:SearchAuction(itemID, tries)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
    if not name and (tries or 0) >= 10 then name = self.FALLBACK_NAMES[itemID] end
    if not name then
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
        if (tries or 0) < 10 then C_Timer.After(0.3, function() SD:SearchAuction(itemID, (tries or 0) + 1) end) end
        return
    end
    local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
    if bar then
        if bar.SetSearchText then bar:SetSearchText(name) end
        if bar.StartSearch then bar:StartSearch() end
    elseif BrowseName then -- classic Auction House window
        BrowseName:SetText(name)
        if AuctionFrameBrowse_Search then AuctionFrameBrowse_Search() end
    end
end

local function BuyDisplay()
    local buy = AuctionHouseFrame and AuctionHouseFrame.CommoditiesBuyFrame
    local display = buy and (buy.BuyDisplay or (buy.GetBuyDisplay and buy:GetBuyDisplay()))
    if display and buy:IsShown() then return display end
end

local function SetQuantity(n)
    local display = BuyDisplay()
    if not display then return false end
    if display.GetQuantitySelected then
        local ok, cur = pcall(display.GetQuantitySelected, display)
        if ok and cur == n then return true end
    end
    if display.SetQuantitySelected then return pcall(display.SetQuantitySelected, display, n) end
    local input = display.QuantityInput
    if input and input.SetQuantity then return pcall(input.SetQuantity, input, n) end
    return false
end

local function HasResults(itemID)
    local A = C_AuctionHouse
    if not (A and A.GetNumCommoditySearchResults) then return false end
    local ok, n = pcall(A.GetNumCommoditySearchResults, itemID)
    return ok and (n or 0) > 0
end

local function Select(itemID)
    return pcall(function()
        AuctionHouseFrame:SelectBrowseResult({ itemKey = C_AuctionHouse.MakeItemKey(itemID),
            minPrice = 0, totalQuantity = 0, containsOwnerItem = false })
    end)
end

local function Back()
    local f = AuctionHouseFrame
    if f.SetDisplayMode and AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy then
        pcall(f.SetDisplayMode, f, AuctionHouseFrameDisplayMode.Buy)
    end
end

-- Open the buy page for a reagent with `qty` filled in, or search for it.
function SD:BuyAtAuction(itemID, qty)
    local f, A = AuctionHouseFrame, C_AuctionHouse
    if not (A and A.MakeItemKey and f and f.SelectBrowseResult and f.CommoditiesBuyFrame) then
        return self:SearchAuction(itemID)
    end
    if f.CommoditiesBuyFrame:IsShown() and not HasResults(itemID) then Back() end
    if not Select(itemID) or not f.CommoditiesBuyFrame:IsShown() then return self:SearchAuction(itemID) end
    local job = { item = itemID, qty = qty }
    state.job = job
    local function Hold(ticks)
        if ticks <= 0 or state.job ~= job or not f.CommoditiesBuyFrame:IsShown() then return end
        SetQuantity(qty)
        C_Timer.After(HOLD_GAP, function() Hold(ticks - 1) end)
    end
    function job.apply()
        if state.job ~= job or not HasResults(itemID) then return end
        job.got = true
        SetQuantity(qty)
        if not job.holding then
            job.holding = true
            C_Timer.After(HOLD_GAP, function() Hold(HOLD_TICKS) end)
        end
    end
    job.apply()
    -- No results after a while (the server dropped the search): back and ask again.
    local function Watch(tries)
        C_Timer.After(RESULTS_WAIT, function()
            if state.job ~= job or job.got or not f.CommoditiesBuyFrame:IsShown() then return end
            job.apply()
            if job.got or tries >= RESULTS_RETRIES then return end
            Back()
            C_Timer.After(0.2, function() if state.job == job and not job.got then Select(itemID) end end)
            Watch(tries + 1)
        end)
    end
    Watch(0)
end

-- The tracker bar's click on a craftable supply while the Auction House is open.
function SD:ShopForEntry(entry)
    local name = self:ItemName(entry.item or self:EntryItem(entry))
    if self:Shortfall(entry) <= 0 then
        self:Print(("You have all the %s you want (%d)."):format(name, self:Target(entry)))
        return
    end
    local buy = self:ReagentsToBuy(entry)
    local first
    for reagent, n in pairs(buy) do
        if not first then first = reagent end
        if reagent == entry.item then self:Print(("Buying %d %s."):format(n, name))
        else self:Print(("Buying for %s: %d %s."):format(name, n, self:ItemName(reagent))) end
    end
    if not first and self:IsFree(self:BestRank(entry)) then
        self:Print(("Your %s needs no reagents (Reagent Economy). Close the Auction House and click it to make it."):format(name))
        return
    end
    if not first then
        self:Print(("You have the reagents for your %s. Close the Auction House and click it to make it."):format(name))
        return
    end
    self:BuyAtAuction(first, buy[first])
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
ev:SetScript("OnEvent", function(_, _, itemID)
    local job = state.job
    if job and job.item == itemID and job.apply then C_Timer.After(0, job.apply) end
end)
