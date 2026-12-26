-- ShadyDealer: the step-by-step guide (in the spirit of Crafter's Journal's route
-- assistant). When you click to craft something and you're short on reagents, a
-- window opens in the middle of the screen with every step to reach your target:
-- which vendor to visit and what to buy there, what to get at the Auction House,
-- then what to make. The current step has an arrow pointing the way. Steps tick
-- themselves off as your bags fill up.
local _, SD = ...
local Style = SD.Style

local ARROW_TEX = "Interface\\AddOns\\ShadyDealer\\media\\arrow.tga"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t"
local VENDOR_ICON, AUCTION_ICON = 133784, 132889   -- coin pouch, coins
local WIDTH, ROW_H, MAX_STOPS = 340, 15, 6
local TOP = 36   -- where the current-step box starts

local S = { entries = nil, steps = {}, done = {}, titles = {}, view = nil, lastKey = nil }
local frame

-------------------------------------------------------------------------------
-- Planning
-------------------------------------------------------------------------------
local function StepKey(step)
    if step.kind == "vendor" then return "v" .. step.place.npc end
    if step.kind == "auction" then return "ah" end
    if step.kind == "bank" then return "bank" end
    if step.kind == "mail" then return "mail" end
    if step.kind == "learn" then return "learn" .. step.entry.key .. (step.rank and step.rank.recipe or "") end
    if step.entry then return step.kind .. step.entry.key .. (step.part and "part" or "") end
    return step.kind
end

local function ItemsText(items)
    local parts = {}
    for id, n in pairs(items) do parts[#parts + 1] = ("%d %s"):format(n, SD:ItemName(id)) end
    table.sort(parts)
    return table.concat(parts, ", ")
end

local function NameOf(entry)
    return SD:ItemName(entry.isPoison and SD:EntryItem(entry) or entry.item)
end

-- Sort crafts into what your bags have the reagents for now, and what has to wait
-- for a trip. Whole batches claim shared reagents first; then a batch you can only
-- start is split: a `part` step now, and the rest after the trip.
function SD:SplitCrafts(crafts)
    local left, now, later = {}, {}, {}
    local function Claim(c, partly)
        local reagents = self:ReagentsFor(c.rank)
        local times = self:CraftsFor(c.rank, c.count)
        local n = times
        for id, per in pairs(reagents) do
            left[id] = left[id] or self:Count(id)
            n = math.min(n, math.floor(left[id] / per))
        end
        if n < 1 or (n < times and not partly) then return 0 end
        for id, per in pairs(reagents) do left[id] = left[id] - per * n end
        return n < times and n * (c.rank.makes or 1) or c.count
    end
    local waiting = {}
    for _, c in ipairs(crafts) do
        if c.ready and Claim(c) > 0 then now[#now + 1] = { kind = "craft", entry = c.entry, count = c.count }
        else waiting[#waiting + 1] = c end
    end
    for _, c in ipairs(waiting) do
        local n = c.ready and Claim(c, true) or 0
        if n > 0 then
            now[#now + 1] = { kind = "craft", entry = c.entry, count = n, part = true, short = self:Shortfall(c.entry) }
        end
        later[#later + 1] = { kind = "craft", entry = c.entry, count = c.count - n }
    end
    return now, later
end

-- The steps to bring `entries` up to their targets, in order: what you can make
-- from your bags right now (no trip should hold that up in a dungeon), then the
-- trainer, mailbox, bank, vendors and Auction House, then the crafts that needed
-- them. Each step:
-- { kind = "vendor"|"auction"|"bank"|"mail"|"craft"|"learn"|"done", place, items, entry, count, key }
function SD:PlanSteps(entries)
    local steps, totals, direct, crafts, learn, bank, mail = {}, {}, {}, {}, {}, {}, {}
    -- What's already yours: waiting in the mailbox first (Auction House buys), then the bank.
    local function Bank(id, want)
        local m = math.min(want, math.max(0, self:MailCount(id) - (mail[id] or 0)))
        if m > 0 then mail[id] = (mail[id] or 0) + m end
        local n = math.min(want - m, math.max(0, self:BankCount(id) - (bank[id] or 0)))
        if n > 0 then bank[id] = (bank[id] or 0) + n end
        return m + n
    end
    -- a better rank at the trainer: learn it first, and buy reagents for it
    local upgrade = {}
    for _, t in ipairs(self:TrainableRanks()) do upgrade[t.entry.key] = t end
    for _, entry in ipairs(entries) do
        local short = self:Shortfall(entry)
        if short > 0 then
            -- what's already made, waiting in your bank
            short = short - Bank(entry.kind == "craft" and self:EntryItem(entry) or entry.item, short)
        end
        if short > 0 then
            if entry.kind == "vendor" or (entry.cook and not self:BestRank(entry)) then
                -- Thistle Tea without Cooking and the recipe: buy the tea itself
                -- (no vendor sells it, so it goes to the Auction House step)
                direct[entry.item] = (direct[entry.item] or 0) + short
            elseif entry.kind == "craft" then
                local known = self:BestRank(entry)
                local up = upgrade[entry.key]
                local rank = (up and up.rank) or known or entry.ranks[1]
                local times = self:CraftsFor(rank, short)
                for reagent, per in pairs(self:ReagentsFor(rank)) do
                    totals[reagent] = (totals[reagent] or 0) + per * times
                end
                if up then learn[#learn + 1] = { entry = entry, rank = up.rank } end
                crafts[#crafts + 1] = { entry = entry, count = short, ready = known ~= nil and not up, rank = rank }
                if not known and not up then learn[#learn + 1] = { entry = entry, rank = entry.ranks[1] } end
            end
        end
    end
    local missing = {}
    for id, n in pairs(totals) do
        local m = n - self:Count(id)
        if m > 0 then m = m - Bank(id, m) end
        if m > 0 then missing[id] = m end
    end
    for id, n in pairs(direct) do missing[id] = (missing[id] or 0) + n end

    local now, later = self:SplitCrafts(crafts)
    for _, step in ipairs(now) do steps[#steps + 1] = step end
    -- learning comes before the shopping: it changes what you buy
    local trainer = self:NearestNPC(self.TRAINERS)
    for _, l in ipairs(learn) do
        steps[#steps + 1] = { kind = "learn", entry = l.entry, rank = l.rank, place = trainer }
    end
    if next(mail) then
        steps[#steps + 1] = { kind = "mail", items = mail }
    end
    if next(bank) then
        steps[#steps + 1] = { kind = "bank", place = self:NearestNPC(self.BANKERS), items = bank }
    end
    -- Vendor stops: the nearest vendor selling the most of what's left, again and again.
    local stops = {}
    for _ = 1, MAX_STOPS do
        local best, items = self:BestStop(missing)
        if not best then break end
        local buy = {}
        for _, id in ipairs(items) do
            if best.sells[id] then buy[id] = missing[id]; missing[id] = nil end
        end
        if not next(buy) then break end
        stops[#stops + 1] = { kind = "vendor", place = best, items = buy }
    end
    -- What no vendor sells (Fadeleaf) needs the Auction House. Only when you're going
    -- there anyway, what's cheaper there (Auctionator's prices) moves there too: a
    -- trip just to save a few copper on vials isn't worth it.
    local auction = {}
    for id, n in pairs(missing) do auction[id] = n end
    if next(auction) then
        for _, stop in ipairs(stops) do
            for id, n in pairs(stop.items) do
                if self:CheaperAtAuction(id) then auction[id] = n; stop.items[id] = nil end
            end
        end
    end
    for _, stop in ipairs(stops) do
        if next(stop.items) then steps[#steps + 1] = stop end
    end
    if next(auction) then
        steps[#steps + 1] = { kind = "auction", place = self:NearestNPC(self.AUCTIONEERS), items = auction }
    end
    for _, step in ipairs(later) do steps[#steps + 1] = step end
    if #steps == 0 then steps[1] = { kind = "done" } end
    for _, step in ipairs(steps) do step.key = StepKey(step) end
    return steps
end

-- A craft step: how many it will make (whole crafts) and how many crafts that is.
local function Made(step)
    local rank = SD:BestRank(step.entry)
    if not rank then return step.count, step.count end
    local crafts = SD:CraftsFor(rank, step.count)
    return crafts * (rank.makes or 1), crafts
end

-- Lines for a step: title, where, what (any may be nil).
-- "about 1g 20s" for a vendor or Auction House step, and your alts' stock of its items.
local function Extras(step)
    local parts = {}
    local cost, unknown = SD:CostOf(step.items, step.kind == "auction")
    if cost > 0 then parts[#parts + 1] = (unknown and "at least " or "about ") .. SD:Money(cost) end
    for id in pairs(step.items) do
        if step.kind == "auction" and SD.ITEM_VENDORS[id] and next(SD.ITEM_VENDORS[id]) then
            parts[#parts + 1] = SD:ItemName(id) .. " is cheaper here than at a vendor"
        end
        local alts = SD:AltText(id)
        if alts then parts[#parts + 1] = ("%s on %s"):format(SD:ItemName(id), alts) end
    end
    return #parts > 0 and ("  ·  " .. table.concat(parts, "  ·  ")) or ""
end

function SD:DescribeStep(step)
    if step.kind == "vendor" or step.kind == "auction" then
        local p = step.place
        local verb = step.kind == "auction" and "Buy at the Auction House" or "Buy"
        if not p then return "Visit an Auction House in a capital city", nil, verb .. ": " .. ItemsText(step.items) .. Extras(step) end
        local who, where = self:DescribeVendor(p)
        return "Go to " .. who, where, verb .. ": " .. ItemsText(step.items) .. Extras(step)
    elseif step.kind == "bank" then
        local p = step.place
        local who, where
        if p then who, where = self:DescribeVendor(p) end
        return p and ("Go to the bank: " .. who) or "Go to a bank", where, "Take out: " .. ItemsText(step.items)
    elseif step.kind == "mail" then
        return "Go to a mailbox", "It's waiting in your mail (Auction House buys arrive there)",
            "Take out: " .. ItemsText(step.items)
    elseif step.kind == "craft" then
        local made, crafts = Made(step)
        local title = ("Make %d %s"):format(made, NameOf(step.entry))
        if made ~= crafts then title = title .. (" (%d crafts)"):format(crafts) end
        return title, ("In %s (opens when you click below)"):format(step.entry.cook and "Cooking" or "Poisons"),
            SD:IsFree(SD:BestRank(step.entry)) and "Click Make once, then keep rolling the mouse wheel (or tapping Space) until it's done: the game has no Create All for free poisons, only one per press. Stand still, and keep the pointer off the Poisons window: there the wheel scrolls its list."
                or step.part and "Click Make once and stand still. Your bags have the reagents for these now; the rest come after your trip."
                or "Click Make once and stand still: it makes the whole batch."
    elseif step.kind == "learn" then
        local what = step.rank and self:ItemName(step.rank.item) or NameOf(step.entry)
        local p = step.place
        local who, where
        if p then who, where = self:DescribeVendor(p) end
        return "Learn " .. what, p and ("At " .. who .. ", " .. where) or "Visit your rogue trainer",
            "The guide carries on once you know it (open Poisons once so ShadyDealer sees it)."
    end
    return "You're all set", nil, "Everything is at your target."
end

local function ShortTitle(step)
    if step.kind == "vendor" then return ("Buy %s from %s"):format(ItemsText(step.items), step.place.name) end
    if step.kind == "auction" then return ("Buy %s at the Auction House"):format(ItemsText(step.items)) end
    if step.kind == "craft" then return ("Make %d %s"):format((Made(step)), NameOf(step.entry)) end
    if step.kind == "learn" then return "Learn " .. (step.rank and SD:ItemName(step.rank.item) or NameOf(step.entry)) end
    if step.kind == "bank" then return ("Take %s from your bank"):format(ItemsText(step.items)) end
    if step.kind == "mail" then return ("Take %s from your mailbox"):format(ItemsText(step.items)) end
    return "All set"
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function ViewStep()
    return S.steps[S.view or 1] or S.steps[1]
end

local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint(1)
    local p = SD.db.steps
    p.point, p.relPoint, p.x, p.y = point, relPoint, x, y
end

local function Build()
    frame = CreateFrame("Frame", "ShadyDealerSteps", UIParent)
    frame:SetSize(WIDTH, 220)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
    Style.Panel(frame, 0.92)
    Style.EscapeClose(frame)

    local brand = Style.Text(frame, 8)
    brand:SetPoint("TOPLEFT", 10, -7)
    brand:SetText("SHADYDEALER  ·  STEPS")
    brand:SetTextColor(1, 1, 1, Style.TEXT_SECTION)

    frame.title = Style.Text(frame, 13)
    frame.title:SetPoint("TOPLEFT", 10, -17)
    frame.title:SetPoint("RIGHT", -30, 0)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)
    Style.OnAccent(function(r, g, b) frame.title:SetTextColor(r, g, b) end)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(18, 18)
    close:SetPoint("TOPRIGHT", -4, -4)
    local x = Style.Text(close, 12)
    x:SetPoint("CENTER"); x:SetText("x"); x:SetTextColor(1, 1, 1, 0.6)
    close:SetScript("OnClick", function() SD:CloseSteps() end)
    close:SetScript("OnEnter", function() x:SetTextColor(1, 1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetTextColor(1, 1, 1, 0.6) end)

    -- The current step: arrow (or icon) on the left, words on the right.
    local box = CreateFrame("Frame", nil, frame)
    box:SetPoint("TOPLEFT", 6, -TOP)
    box:SetPoint("TOPRIGHT", -6, -TOP)
    box:SetHeight(72)
    local boxBg = box:CreateTexture(nil, "BACKGROUND")
    boxBg:SetAllPoints(); boxBg:SetColorTexture(0, 0, 0, 0.25)
    frame.box = box

    frame.arrow = box:CreateTexture(nil, "ARTWORK")
    frame.arrow:SetTexture(ARROW_TEX)
    frame.arrow:SetSize(36, 36)
    frame.arrow:SetPoint("TOPLEFT", 10, -8)
    frame.icon = box:CreateTexture(nil, "ARTWORK")
    frame.icon:SetSize(30, 30)
    frame.icon:SetPoint("CENTER", frame.arrow, "CENTER")
    frame.distance = Style.Text(box, 10)
    frame.distance:SetPoint("TOP", frame.arrow, "BOTTOM", 0, -2)
    frame.distance:SetWidth(56)

    frame.stepNo = Style.Text(box, 8)
    frame.stepNo:SetPoint("TOPLEFT", 62, -7)
    frame.stepNo:SetTextColor(1, 1, 1, Style.TEXT_DIM)
    frame.line1 = Style.Text(box, 12)
    frame.line1:SetPoint("TOPLEFT", frame.stepNo, "BOTTOMLEFT", 0, -2)
    frame.line1:SetPoint("RIGHT", box, "RIGHT", -8, 0)
    frame.line1:SetJustifyH("LEFT")
    frame.line1:SetWordWrap(false)
    frame.line2 = Style.Text(box, 10)
    frame.line2:SetPoint("TOPLEFT", frame.line1, "BOTTOMLEFT", 0, -2)
    frame.line2:SetPoint("RIGHT", box, "RIGHT", -8, 0)
    frame.line2:SetJustifyH("LEFT")
    frame.line2:SetWordWrap(false)
    frame.line2:SetTextColor(1, 1, 1, Style.TEXT_DIM)
    frame.line3 = Style.Text(box, 10)
    frame.line3:SetPoint("TOPLEFT", frame.line2, "BOTTOMLEFT", 0, -2)
    frame.line3:SetPoint("RIGHT", box, "RIGHT", -8, 0)
    frame.line3:SetJustifyH("LEFT")

    frame.action = Style.Button(CreateFrame("Button", nil, box), "", 11, function() SD:DoStep(ViewStep()) end)
    frame.action:SetSize(160, 20)
    frame.action:SetPoint("TOPLEFT", frame.line3, "BOTTOMLEFT", 0, -5) -- under the words, however many lines

    frame.rows = {}
    frame.hint = Style.Text(frame, 9)
    frame.hint:SetTextColor(1, 1, 1, Style.TEXT_DIM)
    frame.hint:SetText("Ticks off as your bags fill. Click a step to look ahead.")
    frame.hint:SetWidth(WIDTH - 20)
    frame.hint:SetJustifyH("LEFT")

    Style.OnAccent(function(r, g, b) frame.arrow:SetVertexColor(r, g, b) end)
    local elapsed = 0
    frame:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.1 then return end
        elapsed = 0
        SD:UpdateStepArrow()
    end)
    frame:Hide()
end

local function Row(i)
    local row = frame.rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, frame)
    row:SetHeight(ROW_H)
    row.text = Style.Text(row, 11)
    row.text:SetPoint("LEFT", 4, 0)
    row.text:SetPoint("RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.hl = row:CreateTexture(nil, "BACKGROUND")
    row.hl:SetAllPoints(); row.hl:SetColorTexture(1, 1, 1, 0.06); row.hl:Hide()
    row:SetScript("OnEnter", function(self) self.hl:Show() end)
    row:SetScript("OnLeave", function(self) self.hl:SetShown(self.selected) end)
    frame.rows[i] = row
    return row
end

-- The action button for a step: its label, and whether it does anything now.
local function ActionFor(step)
    local merchant = MerchantFrame and MerchantFrame:IsShown()
    if step.kind == "vendor" then
        return merchant and "Buy it now" or "Show on the map"
    elseif step.kind == "auction" then
        return SD:IsAuctionHouseOpen() and "Fill it in at the Auction House" or (step.place and "Show on the map")
    elseif step.kind == "craft" then
        local run = SD:CraftRun()
        if run and run.entry == step.entry then return ("%d to go (click to stop)"):format(run.left) end
        return ("Make %d"):format((Made(step)))
    elseif step.kind == "bank" and SD:IsBankOpen() then
        return "Take it out"
    elseif step.kind == "bank" or step.kind == "learn" then
        return step.place and "Show on the map" or nil
    elseif step.kind == "done" then
        return "Close"
    end
end

function SD:DoStep(step)
    if not step then return end
    if step.kind == "vendor" then
        if MerchantFrame and MerchantFrame:IsShown() then self:OnMerchantShow(true)
        else self:SetWaypoint(step.place, true); self:Print("Marked " .. step.place.name .. " on your map.") end
    elseif step.kind == "auction" then
        if self:IsAuctionHouseOpen() then
            local id, n = next(step.items)
            if id then self:BuyAtAuction(id, n) end
        elseif step.place then
            self:SetWaypoint(step.place, true); self:Print("Marked " .. step.place.name .. " on your map.")
        end
    elseif step.kind == "bank" and self:IsBankOpen() then
        self:TakeFromBank(step.items)
    elseif (step.kind == "bank" or step.kind == "learn") and step.place then
        self:SetWaypoint(step.place, true); self:Print("Marked " .. step.place.name .. " on your map.")
    elseif step.kind == "craft" then
        self:Craft(step.entry, true)
    elseif step.kind == "done" then
        self:CloseSteps()
    end
end

function SD:RenderSteps()
    if not (frame and frame:IsShown()) then return end
    local step = ViewStep()
    local index = S.view or 1
    local total = #S.done + #S.steps
    local current = step == S.steps[1]
    frame.stepNo:SetText(step.kind == "done" and "DONE" or
        ("STEP %d OF %d%s"):format(#S.done + index, total, current and "" or "  (looking ahead)"))
    local l1, l2, l3 = self:DescribeStep(step)
    frame.line1:SetText(l1 or "")
    frame.line2:SetText(l2 or "")
    S.where = l2
    frame.line3:SetText(l3 or "")
    local label = ActionFor(step)
    frame.action:SetShown(label ~= nil)
    if label then frame.action.sdLabel:SetText(label) end
    local located = step.place ~= nil
    frame.arrow:SetShown(located)
    frame.icon:SetShown(not located)
    if not located then
        local tex = step.entry and self:ItemIcon(step.entry.item or self:EntryItem(step.entry))
            or (step.kind == "auction" and AUCTION_ICON) or VENDOR_ICON
        frame.icon:SetTexture(tex)
        frame.distance:SetText("")
    end
    S.target = located and self:MakeTarget(step.place) or nil
    -- the box grows to fit the words and the button
    local function H(fs) return (fs:GetText() or "") ~= "" and (fs:GetStringHeight() or 12) or 0 end
    local boxH = 7 + H(frame.stepNo) + 2 + H(frame.line1) + 2 + H(frame.line2) + 2 + H(frame.line3)
        + (label and (5 + 20) or 0) + 8
    boxH = math.max(boxH, 66)
    frame.box:SetHeight(boxH)

    -- every step, done ones first and ticked
    local r, g, b = Style.Accent()
    local y = -TOP - boxH - 5
    local n = 0
    for _, d in ipairs(S.done) do
        n = n + 1
        local row = Row(n)
        row:SetPoint("TOPLEFT", 8, y); row:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
        row.text:SetText(CHECK .. " " .. d.title)
        row.text:SetTextColor(1, 1, 1, 0.4)
        row.selected = false; row.hl:Hide()
        row:SetScript("OnClick", nil)
        row:Show()
        y = y - ROW_H
    end
    for i, st in ipairs(S.steps) do
        n = n + 1
        local row = Row(n)
        row:SetPoint("TOPLEFT", 8, y); row:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
        local mark = i == 1 and "> " or "   "
        row.text:SetText(mark .. ("%d. "):format(#S.done + i) .. ShortTitle(st))
        if i == 1 then row.text:SetTextColor(r, g, b, 1) else row.text:SetTextColor(1, 1, 1, 0.85) end
        row.selected = (i == index)
        row.hl:SetShown(row.selected)
        row:SetScript("OnClick", function() S.view = (i ~= 1) and i or nil; SD:RenderSteps() end)
        row:Show()
        y = y - ROW_H
        -- the step under way, routed by Shortest Path Forever: its travel legs under it
        if i == 1 and st.place then
            local function Sub(text, cr, cg, cb, ca)
                n = n + 1
                local sub = Row(n)
                sub:SetPoint("TOPLEFT", 8, y); sub:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
                sub.text:SetText("      " .. text)
                sub.text:SetTextColor(cr, cg, cb, ca)
                sub.selected = false; sub.hl:Hide()
                sub:SetScript("OnClick", nil)
                sub:Show()
                y = y - ROW_H
            end
            local _, short = self:FlightSyncWarning(st.place)
            if short then Sub("! " .. short, 1, 0.55, 0.2, 1) end
            for li, leg in ipairs(self:RouteLegs(st.place) or {}) do
                local time = self:TimeText(leg.seconds)
                Sub((li == 1 and "> " or "- ") .. (leg.text or "") .. (time and ("  (" .. time .. ")") or ""),
                    1, 1, 1, li == 1 and 0.85 or 0.5)
            end
        end
    end
    for i = n + 1, #frame.rows do frame.rows[i]:Hide() end
    frame.hint:ClearAllPoints()
    frame.hint:SetPoint("TOPLEFT", 10, y - 4)
    -- the whole trip's cost, and whether you have the gold
    local tripCost, unknown = 0, false
    for _, st in ipairs(S.steps) do
        if st.kind == "vendor" or st.kind == "auction" then
            local c, u = self:CostOf(st.items, st.kind == "auction")
            tripCost, unknown = tripCost + c, unknown or u
        end
    end
    local money = GetMoney and GetMoney() or 0
    if tripCost > money then
        frame.hint:SetText(("|cffff5555Not enough gold: about %s needed, you have %s.|r"):format(self:Money(tripCost), self:Money(money)))
    elseif tripCost > 0 then
        frame.hint:SetText(("%s%s in all (you have %s). Ticks off as your bags fill.")
            :format(unknown and "At least " or "About ", self:Money(tripCost), self:Money(money)))
    else
        frame.hint:SetText("Ticks off as your bags fill. Click a step to look ahead.")
    end
    -- the hint wraps to a second line when it lists the cost: make room for all of it
    local hintH = math.max(12, math.ceil(frame.hint:GetStringHeight() or 12))
    frame:SetHeight(-y + 4 + hintH + 10)
    self:UpdateStepArrow()
end

function SD:UpdateStepArrow()
    if not (frame and frame:IsShown() and S.target) then return end
    -- follows Shortest Path Forever's route when it's routing to this step
    local state, text, rotation, step = self:Aim(S.target)
    -- the route's legs changed (moved on, or the first plan arrived): redraw the list
    local first = S.steps[1]
    local legs = first and first.place and self:RouteLegs(first.place)
    local sig = legs and (#legs .. ":" .. tostring(legs[1].text)) or ""
    if sig ~= S.legSig then
        S.legSig = sig
        self:RenderSteps()
        return
    end
    frame.line2:SetText(step and ("Next: " .. step) or S.where or "")
    local r, g, b = Style.Accent()
    if state == "ok" then
        frame.arrow:SetVertexColor(r, g, b, 1)
        frame.arrow:SetRotation(rotation or 0)
        frame.distance:SetText(text)
    elseif state == "here" then
        frame.arrow:SetVertexColor(r, g, b, 0.35)
        frame.arrow:SetRotation(0)
        frame.distance:SetText("You're here")
    else
        frame.arrow:SetVertexColor(r, g, b, 0.25)
        frame.arrow:SetRotation(0)
        frame.distance:SetText(state == "other" and "Other continent" or "No position")
    end
end

-- Work the plan out again. Bags changed: steps that are gone count as done.
-- moved: you went somewhere else, so the nearest vendors, bank and Auction House
-- are picked again from where you are now; a stop swapped for a nearer one isn't done.
function SD:RefreshSteps(moved)
    if not S.entries then return end
    local old = S.steps
    S.steps = self:PlanSteps(S.entries)
    -- a finished step keeps the amount it started with ("Make 20", not the last "Make 1")
    for _, st in ipairs(S.steps) do S.titles[st.key] = S.titles[st.key] or ShortTitle(st) end
    if not moved then
        local still = {}
        for _, st in ipairs(S.steps) do still[st.key] = true end
        for _, st in ipairs(old) do
            -- a part batch also goes when you fetch the rest first: only done if you made some
            local skipped = st.part and self:Shortfall(st.entry) >= st.short
            if st.kind ~= "done" and not still[st.key] and not skipped then
                S.done[#S.done + 1] = { title = S.titles[st.key] or ShortTitle(st) }
                S.titles[st.key] = nil
            end
        end
    end
    if S.view and not S.steps[S.view] then S.view = nil end
    -- a new current step, or the same one somewhere nearer: mark it on the map
    local first = S.steps[1]
    local key = first.key .. (first.place and ("@" .. tostring(first.place.npc)) or "")
    if key ~= S.lastKey then
        S.lastKey = key
        S.view = nil
        if first.place then self:SetWaypoint(first.place, true) else self:StopRoute() end
        if first.kind == "done" and #S.done > 0 then self:Print("Steps done: you're stocked.") end
    end
    self:RenderSteps()
end

-- Open the guide for some entries (one supply, or all of them).
function SD:OpenSteps(entries, title)
    if not frame then Build() end
    S.entries, S.steps, S.done, S.view, S.lastKey = entries, {}, {}, nil, nil
    S.titles = {}
    frame.title:SetText(title or ("Restock " .. NameOf(entries[1])))
    local p = self.db.steps
    frame:ClearAllPoints()
    frame:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
    self:HideArrow()   -- the guide has its own arrow
    frame:Show()
    self:RefreshSteps()
end

function SD:CloseSteps()
    self:StopRun()
    S.entries, S.target = nil, nil
    if frame then frame:Hide() end
    self:StopRoute()
end

function SD:StepsOpen() return frame ~= nil and frame:IsShown() and S.entries ~= nil end
-- What the guide's bank step says to take out, or nil.
function SD:BankStepItems()
    for _, step in ipairs(self:StepsOpen() and S.steps or {}) do
        if step.kind == "bank" then return step.items end
    end
end
function SD:CurrentSteps() return S.steps, S.done end

SD:OnChange(function(why)
    if why == "position" and frame then   -- another profile: the guide moves to its place
        local p = SD.db.steps
        frame:ClearAllPoints()
        frame:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
    end
    if why == "run" and SD:StepsOpen() then SD:RenderSteps() end
    if (why == "bags" or why == "targets" or why == "recipes" or why == "settings") and SD:StepsOpen() then
        SD:RefreshSteps()
    end
end)

-- The action button's label changes when you open or close a vendor or the Auction House.
local ev = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
    ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function() if SD:StepsOpen() then C_Timer.After(0.1, function() SD:RenderSteps() end) end end)

-- A new zone (or a loading screen, a boat, a portal): work the steps out again
-- from where you are, so the nearest vendor, bank and Auction House stay nearest.
local moved = CreateFrame("Frame")
moved:RegisterEvent("ZONE_CHANGED_NEW_AREA")
moved:RegisterEvent("PLAYER_ENTERING_WORLD")
moved:SetScript("OnEvent", function() if SD:StepsOpen() then SD:RefreshSteps(true) end end)
