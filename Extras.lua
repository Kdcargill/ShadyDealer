-- ShadyDealer: working with the rest of your setup.
--   Bank and alts   your own bank counts toward targets (the guide adds a bank step,
--                   and takes its items out when you open the bank); extras beyond
--                   your targets can go in when you open it;
--   Mailbox         what waits in your mail (Auction House buys arrive there) counts too:
--                   the guide adds a mailbox step instead of buying it again;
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

-------------------------------------------------------------------------------
-- Taking the guide's bank items out, and putting extras in
-------------------------------------------------------------------------------
-- One move at a time: the next starts only once the game has finished the last,
-- and each is sized from what your bags hold then, so the exact number moves.
local bankOpen = false
local job           -- { put, goals = { { id, want, goal } }, move, tries, after }: put = into the bank;
                    -- goal = how many your bags end up with
local POLL, MAX_POLLS = 0.1, 40

function SD:IsBankOpen() return bankOpen end

-- The bags that make up your bank. WoW Forever and newer clients have bank tabs
-- (there -1 is the keyring); older ones the bank itself (-1) and its bag slots.
local function BankBags()
    local index = Enum and Enum.BagIndex or {}
    local bags = {}
    for i = 1, 9 do bags[#bags + 1] = index["CharacterBankTab_" .. i] end
    if #bags == 0 then
        bags[1] = -1
        local first = (NUM_BAG_SLOTS or 4) + 1
        for bag = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do bags[#bags + 1] = bag end
    end
    return bags
end

local function OwnBags()
    local bags = {}
    for bag = 0, NUM_BAG_SLOTS or 4 do bags[#bags + 1] = bag end
    return bags
end

local function SlotLocked(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    return info and info.isLocked or false
end

-- The stack to move from: the smallest that covers it, else the biggest.
local function StackIn(bags, id, need)
    local best
    for _, bag in ipairs(bags) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == id and not info.isLocked then
                local n = info.stackCount or 1
                local better = not best or (n >= need and (best.count < need or n < best.count))
                    or (n < need and best.count < need and n > best.count)
                if better then best = { bag = bag, slot = slot, count = n } end
            end
        end
    end
    return best
end

-- Where up to n of an item fit in these bags, and how many: a stack with room for
-- all of it, else an empty slot, else a stack with room for some.
local function SpaceIn(bags, id, n)
    local maxStack = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(id) or 1
    local empty, partial
    for _, bag in ipairs(bags) do
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if not info then
                -- not in special bags (herbs, enchanting): they may refuse it
                if not empty and (family or 0) == 0 then empty = { bag = bag, slot = slot, count = n } end
            elseif info.itemID == id and not info.isLocked then
                local room = maxStack - (info.stackCount or 1)
                if room >= n then return { bag = bag, slot = slot, count = n } end
                if room > 0 and not partial then partial = { bag = bag, slot = slot, count = room } end
            end
        end
    end
    return empty or partial
end

-- How many of a goal's items still have to move.
local function Left(g)
    local over = job.put and 1 or -1
    return math.max(0, (SD:Count(g.id) - g.goal) * over)
end

-- Done, or stopped: say what moved, and why it stopped if it did.
local function Finish(problem)
    local j = job
    if not j then return end
    local moved = {}
    for _, g in ipairs(j.goals) do
        local n = g.want - Left(g)
        if n > 0 then moved[#moved + 1] = ("%d %s"):format(n, SD:ItemName(g.id)) end
    end
    job = nil
    if #moved > 0 then
        SD:Print((j.put and "Put %s in your bank." or "Took %s out of your bank."):format(table.concat(moved, ", ")))
    end
    if problem then SD:Print(problem) end
    if j.after then j.after() end
end

local function MoveNext()
    local j = job
    if not j then return end
    if not bankOpen then
        return Finish(j.put and "The bank closed before all your extras were in." or "The bank closed before everything was out.")
    end
    local again = j.put and "open the bank again" or "click Take it out"
    local function Wait(problem)
        j.tries = j.tries + 1
        if j.tries > MAX_POLLS then return Finish(problem) end
        C_Timer.After(POLL, MoveNext)
    end
    local m = j.move
    if m then
        if Left(m.goal) >= m.left or SlotLocked(m.bag, m.slot) or SlotLocked(m.toBag, m.toSlot) then
            return Wait(("The game didn't hand over %s. To try again, %s."):format(SD:ItemName(m.goal.id), again))
        end
        j.move, j.tries = nil, 0
    end
    -- never touch something you're holding
    if GetCursorInfo() then return Wait(("Put down what you're holding, then %s."):format(again)) end
    local fromBags, toBags = BankBags(), OwnBags()
    if j.put then fromBags, toBags = toBags, fromBags end
    local full
    for _, g in ipairs(j.goals) do
        local need = Left(g)
        if need > 0 then
            local from = StackIn(fromBags, g.id, need)
            if not from then
                return Wait(("Couldn't find enough %s in your %s."):format(SD:ItemName(g.id), j.put and "bags" or "bank"))
            end
            local to = SpaceIn(toBags, g.id, math.min(need, from.count))
            if to then
                j.move = { goal = g, left = need, bag = from.bag, slot = from.slot, toBag = to.bag, toSlot = to.slot }
                j.tries = 0
                if to.count < from.count then
                    C_Container.SplitContainerItem(from.bag, from.slot, to.count)
                else
                    C_Container.PickupContainerItem(from.bag, from.slot)
                end
                if GetCursorInfo() == "item" then
                    C_Container.PickupContainerItem(to.bag, to.slot)
                    if GetCursorInfo() then ClearCursor() end   -- refused: back where it was
                end
                C_Timer.After(POLL, MoveNext)
                return
            end
            full = true   -- another item may still fit on a stack of its own
        end
    end
    Finish(full and (j.put and "Your bank is full, so some extras stayed in your bags."
        or "Your bags are full. Make room, then click Take it out.") or nil)
end

-- items: { [itemID] = how many to move }; after: what to do once it's done or stopped
local function StartMoving(items, put, after)
    if job or not bankOpen or not items then return end
    local goals = {}
    for id, n in pairs(items) do
        goals[#goals + 1] = { id = id, want = n, goal = SD:Count(id) + (put and -n or n) }
    end
    table.sort(goals, function(a, b) return a.id < b.id end)
    job = { put = put, goals = goals, tries = 0, after = after }
    MoveNext()
end

function SD:TakeFromBank(items) StartMoving(items, false) end

-- What your bags hold beyond the number you keep: { [itemID] = how many }.
-- An entry at 0 isn't tracked, so it's left alone. This reads your own number, not
-- SD:Target: with Reagent Economy, Flash Powder beyond it still goes in. When Restocker
-- keeps more of an item, its number wins, so the two don't move it back and forth.
function SD:ExtraSupplies()
    local extra = {}
    for _, entry in ipairs(self:AllEntries()) do
        local best = self:EntryItem(entry)
        local keep = self.db.targets[entry.key] or 0
        if keep > 0 then
            local over = self:Have(entry) - math.max(keep, self:RestockerAmount(best) or 0)
            -- lower ranks go first, when they count toward your number
            for _, rank in ipairs(entry.isPoison and not self.db.ignoreLowerRanks and entry.ranks or {}) do
                local n = rank.item ~= best and math.min(over, self:Count(rank.item)) or 0
                if n > 0 then extra[rank.item], over = n, over - n end
            end
            if over > 0 then extra[best] = over end
        end
    end
    return extra
end

function SD:DepositExtras(after) StartMoving(self:ExtraSupplies(), true, after) end

do
    local BANKER = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Banker or 8
    local function TakeGuideItems()
        if not (bankOpen and SD:StepsOpen()) then return end
        SD:RefreshSteps()
        if SD.db.takeFromBank ~= false then SD:TakeFromBank(SD:BankStepItems()) end
    end
    local function Opened()
        if bankOpen then return end
        bankOpen = true
        -- a moment for the game to list the bank
        C_Timer.After(0.3, function()
            if not bankOpen then return end
            -- extras go in first: that makes room for what comes out
            if SD.db.depositExtra then SD:DepositExtras(TakeGuideItems) else TakeGuideItems() end
        end)
    end
    local function Closed()
        if not bankOpen then return end
        bankOpen = false
        if SD:StepsOpen() then SD:RenderSteps() end
    end
    local ev = CreateFrame("Frame")
    -- which of these a client has varies: an unknown one is an error to register
    for _, e in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
        "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, kind)
        if event == "BANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and kind == BANKER) then
            Opened()
        elseif event == "BANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and kind == BANKER) then
            Closed()
        end
    end)
end

-------------------------------------------------------------------------------
-- Mailbox
-------------------------------------------------------------------------------
-- What's waiting in your mailbox. The game only lists mail while a mailbox is open,
-- so ShadyDealer reads it then (MAIL_SHOW to MAIL_CLOSED, even if a mail addon hides
-- the mail window), and adds what you buy at the Auction House the moment the game
-- says the purchase went through: it arrives by mail.
local mailOpen = false

function SD:MailCount(itemID)
    local mail = self.char and self.char.mail
    return mail and mail[itemID] or 0
end

function SD:MailboxOpen()
    return mailOpen or (MailFrame and MailFrame:IsShown()) or false
end

-- The item in one attachment slot: itemID and count. Newer clients return
-- name, itemID, texture, count; older ones name, texture, count (the link has the ID).
local function Attachment(i, a)
    local link = GetInboxItemLink and GetInboxItemLink(i, a)
    local id = link and tonumber(link:match("item:(%d+)"))
    local _, second, third, fourth = GetInboxItem(i, a)
    if not id and type(second) == "number" then id = second end
    if not id then return nil end
    local count = (second == id) and fourth or third
    return id, tonumber(count) or 1
end

function SD:ScanMail()
    if not (self.char and GetInboxNumItems and GetInboxItem and self:MailboxOpen()) then return end
    local mail = {}
    for i = 1, GetInboxNumItems() or 0 do
        -- cash on delivery: not yours until you pay for it
        local cod = GetInboxHeaderInfo and select(6, GetInboxHeaderInfo(i))
        if not cod or cod == 0 then
            for a = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
                local id, n = Attachment(i, a)
                if id then mail[id] = (mail[id] or 0) + n end
            end
        end
    end
    local old, changed = self.char.mail or {}, false
    for id, n in pairs(mail) do if old[id] ~= n then changed = true end end
    for id in pairs(old) do if not mail[id] then changed = true end end
    self.char.mail = mail
    if changed then self:Changed("bags") end
end

-- Something you just bought at the Auction House: on its way to your mailbox.
function SD:AddToMail(itemID, n)
    if not (self.char and itemID and n and n > 0) then return end
    if self:MailboxOpen() then return end   -- the mailbox read counts it
    self.char.mail = self.char.mail or {}
    self.char.mail[itemID] = (self.char.mail[itemID] or 0) + n
    if self.TrackedItem and self:TrackedItem(itemID) then
        self:Print(("Bought %d %s: waiting in your mailbox."):format(n, self:ItemName(itemID)))
    end
    self:Changed("bags")
end

-- Is itemID something ShadyDealer counts (a supply, a poison or a reagent)?
function SD:TrackedItem(itemID)
    if self.REAGENT_SET[itemID] then return true end
    for _, entry in ipairs(self:AllEntries()) do
        if entry.item == itemID then return true end
        for _, r in ipairs(entry.ranks or {}) do
            if r.item == itemID then return true end
            for reagent in pairs(r.reagents or {}) do if reagent == itemID then return true end end
        end
    end
    return false
end

do
    local commodity     -- the stackable purchase you confirmed, until the game answers
    local auctions = {} -- [auctionID] = { item, qty }: a single auction bought outright
    local won = {}      -- classic Auction House: buyouts waiting for "You won an auction for ..."
    local hooked = {}

    local function Hook(tbl, name, key, fn)
        if hooked[key] or not (hooksecurefunc and tbl and tbl[name]) then return end
        hooked[key] = true
        hooksecurefunc(tbl, name, fn)
    end

    -- Watch the Auction House's buy buttons (once the game has its Auction House API).
    function SD:HookAuctionPurchases()
        local AH = C_AuctionHouse
        -- Buy Now on stackable goods: counted when you confirm the price
        Hook(AH, "ConfirmCommoditiesPurchase", "commodity", function(itemID, qty)
            commodity = { item = itemID, qty = qty }
        end)
        -- Buyout of a single auction (a bid alone isn't counted: you may be outbid)
        Hook(AH, "PlaceBid", "bid", function(auctionID, bid)
            pcall(function()
                local info = AH.GetAuctionInfoByID and AH.GetAuctionInfoByID(auctionID)
                local key = info and info.itemKey
                local buyout = info and info.buyoutAmount
                if key and key.itemID and buyout and buyout > 0 and bid and bid >= buyout then
                    auctions[auctionID] = { item = key.itemID, qty = info.quantity or 1 }
                end
            end)
        end)
        -- The classic Auction House window
        if not hooked.classic and hooksecurefunc and PlaceAuctionBid and GetAuctionItemInfo then
            hooked.classic = true
            hooksecurefunc("PlaceAuctionBid", function(listType, index, bid)
                local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = GetAuctionItemInfo(listType, index)
                if name and itemID and buyout and buyout > 0 and bid and bid >= buyout then
                    won[#won + 1] = { name = name, item = itemID, qty = count or 1 }
                end
            end)
        end
    end
    SD:HookAuctionPurchases()

    local soon = false
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
                         "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASED", "COMMODITY_PURCHASE_FAILED",
                         "AUCTION_HOUSE_PURCHASE_COMPLETED", "CHAT_MSG_SYSTEM" }) do
        ev:RegisterEvent(e)
    end
    -- WoW Forever doesn't reliably send MAIL_CLOSED. The mail window hiding always ends the
    -- visit (the game closes the mailbox then), and so does the interaction ending.
    pcall(ev.RegisterEvent, ev, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
    local MAILBOX = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.MailInfo or 17
    local watched
    local function Closed()
        mailOpen = false
        if SD.LockboxMailClosed then SD:LockboxMailClosed() end
    end
    ev:SetScript("OnEvent", function(_, event, a1, a2)
        if event == "MAIL_SHOW" then
            mailOpen = true
            if MailFrame and watched ~= MailFrame then
                watched = MailFrame
                MailFrame:HookScript("OnHide", Closed)
            end
            C_Timer.After(0.5, function() SD:ScanMail() end)   -- the inbox fills in a moment later
        elseif event == "MAIL_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and a1 == MAILBOX) then
            Closed()
        elseif event == "MAIL_INBOX_UPDATE" then
            if soon then return end                             -- it comes in bursts: read once
            soon = true
            C_Timer.After(0.2, function() soon = false; SD:ScanMail() end)
        elseif event == "AUCTION_HOUSE_SHOW" then
            SD:HookAuctionPurchases()
        elseif event == "AUCTION_HOUSE_CLOSED" then
            wipe(auctions); wipe(won)
        -- clients differ in which of these two they send: the first one counts it, once
        elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
            if commodity then SD:AddToMail(commodity.item, commodity.qty) end
            commodity = nil
        elseif event == "COMMODITY_PURCHASED" then
            if commodity and (a1 == nil or a1 == commodity.item) then SD:AddToMail(commodity.item, a2 or commodity.qty) end
            commodity = nil
        elseif event == "COMMODITY_PURCHASE_FAILED" then
            commodity = nil
        elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
            local b = auctions[a1]
            auctions[a1] = nil
            if b then SD:AddToMail(b.item, b.qty) end
        elseif event == "CHAT_MSG_SYSTEM" then
            if #won == 0 or not ERR_AUCTION_WON_S or type(a1) ~= "string" then return end
            for i, w in ipairs(won) do
                if a1 == ERR_AUCTION_WON_S:format(w.name) then
                    table.remove(won, i)
                    SD:AddToMail(w.item, w.qty)
                    return
                end
            end
        end
    end)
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
                if level >= rank.level and not rank.book and not self:KnowsRecipe(rank) then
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
    if self.db.alertDungeon == false or not self:BagsReady() then return end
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
    -- Reagent Economy: the perk, and what the game says about the poisons you make
    local free, made = 0, 0
    for _, entry in ipairs(self.POISONS) do
        local rank = self:BestRank(entry)
        if rank then
            made = made + 1
            if self:IsFree(rank) then free = free + 1 end
        end
    end
    L[#L + 1] = ("Reagent Economy perk: %s. Poisons that need no reagents: %d of %d."):format(
        YesNo(self:HasReagentEconomy()), free, made)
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
