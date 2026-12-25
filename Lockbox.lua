-- ShadyDealer: lockboxes.
--   At the mailbox   a small window beside it: one button, clicked again and again, takes
--                    a lockbox someone mailed you, picks it, and mails it back unopened.
--   On the bar       a Pick Lock icon: each click picks the next locked box in your bags.
--   In a trade       a Pick Lock icon beside the "Will not be traded" slot, while the other
--                    player has a locked box in it.
-- The game wants a real click for every cast, so it's one click per step, never by itself.
-- Boxes are never opened: the buttons cast Pick Lock and only then point it at the box.
local _, SD = ...
local Style = SD.Style
local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

local PICK_LOCK = 1804
local LOCKPICKING = 633        -- the skill
local THIEVES_TOOLS = 5060
local NOTE = "Lockpicking brought to you by The ShadyDealer"   -- in the letter a box goes back with
local WAITS = { 4, 6, 10, 15, 25 }   -- a fresh pick can't be mailed yet: seconds before each new try
local ATTACH = 0.5             -- seconds between putting a box in a letter and sending it
local SETTLE = 3               -- seconds a box may still read "Locked" after it's picked

-- [itemID] = Lockpicking skill it takes. Anything else that says "Locked" counts too.
local BOXES = {
    [4632] = 1, [4633] = 25, [4634] = 70, [4636] = 125, [4637] = 175, [4638] = 225,  -- lockboxes
    [5758] = 225, [5759] = 225, [5760] = 225,
    [6354] = 1, [6355] = 70, [13875] = 175, [13918] = 250,                           -- fished-up chests
    [16882] = 1, [16883] = 70, [16884] = 175, [16885] = 250,                         -- junkboxes
}

-------------------------------------------------------------------------------
-- Reading boxes and skill
-------------------------------------------------------------------------------
function SD:KnowsPickLock()
    local known = IsPlayerSpell or IsSpellKnown
    return self.isRogue and known and known(PICK_LOCK) or false
end

-- Your Lockpicking, with bonuses, or nil when the game doesn't say.
function SD:LockpickingSkill()
    local S = C_SkillInfo
    if not (S and S.GetNumSkillLines and S.GetSkillLineInfo) then return nil end
    for i = 1, S.GetNumSkillLines() or 0 do
        local s = S.GetSkillLineInfo(i)
        if s and s.skillID == LOCKPICKING and not s.isHeader then
            return (s.rank or 0) + (s.modifier or 0) + (s.tempPoints or 0)
        end
    end
    return nil
end

-- What a tooltip says: true locked, false not locked, nil can't tell yet.
-- The second value is the skill it asks for, when it names one.
local function ReadLock(data)
    local lines = data and data.lines
    local first = lines and lines[1] and lines[1].leftText
    if not first or first == "" or first == RETRIEVING_ITEM_INFO then return nil end
    for i, line in ipairs(lines) do
        if line.leftText == (LOCKED or "Locked") then
            local after = lines[i + 1] and lines[i + 1].leftText
            return true, after and tonumber(after:match("%((%d+)%)"))
        end
    end
    return false
end

local function Guid(bag, slot)
    if not (ItemLocation and C_Item and C_Item.GetItemGUID) then return nil end
    local ok, guid = pcall(function() return C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot)) end)
    return ok and guid or nil
end

local seenLocked = {}   -- [itemID] = true: not in BOXES, but it has said "Locked"
local notBox = {}       -- [itemID] = when to look at it again
local settled = {}      -- [guid] = when a box you just picked can be trusted to read right

-- Every lockbox in your bags: { bag, slot, id, guid, need, state }, state being
-- "locked", "picked", "settling" (just picked, still reads Locked) or "unknown".
function SD:LockboxesInBags()
    local out = {}
    if not (C_Container and C_Container.GetContainerNumSlots and C_TooltipInfo and C_TooltipInfo.GetBagItem) then return out end
    local now = GetTime()
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and (BOXES[id] or seenLocked[id] or (notBox[id] or 0) <= now) then
                local locked, need = ReadLock(C_TooltipInfo.GetBagItem(bag, slot))
                if locked then seenLocked[id] = true end
                if BOXES[id] or seenLocked[id] then
                    local guid = Guid(bag, slot)
                    local state = locked == nil and "unknown" or (locked and "locked" or "picked")
                    if locked and guid and (settled[guid] or 0) > now then state = "settling" end
                    out[#out + 1] = { bag = bag, slot = slot, id = id, guid = guid, need = need or BOXES[id], state = state }
                elseif locked == false then
                    notBox[id] = now + 30
                end
            end
        end
    end
    return out
end

local function CanPick(need, skill) return not (need and skill) or skill >= need end

-- The boxes Pick Lock can do now, and how many need more skill.
function SD:PickableBoxes()
    local ready, tooHard = {}, 0
    local skill = self:LockpickingSkill()
    for _, box in ipairs(self:LockboxesInBags()) do
        if box.state == "locked" then
            if CanPick(box.need, skill) then ready[#ready + 1] = box else tooHard = tooHard + 1 end
        end
    end
    return ready, tooHard
end

-------------------------------------------------------------------------------
-- A button that picks one box
-------------------------------------------------------------------------------
local lastPick          -- guid of the box the last click aimed at
local Refresh           -- set below: bar icon and window

local function PickName()
    return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(PICK_LOCK) or "Pick Lock"
end

-- Point the button at a box (nil: at nothing). Not in combat: it's a secure button.
local function Aim(btn, box)
    if InCombatLockdown() then return end
    btn.box = box
    btn:SetAttribute("type1", box and "spell" or nil)
    btn:SetAttribute("spell", box and PickName() or nil)
    -- The game uses these only while a spell waits for an item, so a box can't be opened by it.
    btn:SetAttribute("target-bag", box and box.bag or nil)
    btn:SetAttribute("target-slot", box and box.slot or nil)
end

local function SecurePick(name, parent)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)      -- once per click, on the release
    return b
end

-- The bar's Pick Lock icon (HUD.lua lays it out).
function SD:MakePickLockButton(parent)
    local b = SecurePick("ShadyDealerPickLock", parent)
    b:SetScript("PostClick", function(self, button, down)
        if button == "LeftButton" and not down and self.box then lastPick = self.box.guid end
    end)
    b:SetScript("OnEnter", function(self)
        local ready, tooHard = SD:PickableBoxes()
        local lines = {}
        for _, box in ipairs(ready) do lines[#lines + 1] = SD:ItemName(box.id) end
        if #ready == 0 then lines[1] = "No locked boxes you can pick in your bags." end
        if tooHard > 0 then lines[#lines + 1] = ("%d more need a higher Lockpicking skill."):format(tooHard) end
        if (GetItemCount(THIEVES_TOOLS) or 0) == 0 then lines[#lines + 1] = "You have no Thieves' Tools in your bags." end
        if #ready > 0 then lines[#lines + 1] = "Click: pick the next one. One click per box; stand still while it picks." end
        lines[#lines + 1] = "It never opens them."
        Style.Tooltip(self, "Pick Lock", lines)
    end)
    return b
end

function SD:UpdatePickLockButton(b)
    local ready = self:PickableBoxes()
    b.icon:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(PICK_LOCK) or 136058)
    b.icon:SetDesaturated(#ready == 0)
    b.count:SetText(#ready > 0 and #ready or "")
    b.count:SetTextColor(1, 1, 1)
    b.setBorder(0, 0, 0, 1)
    Aim(b, ready[1])
end

-------------------------------------------------------------------------------
-- Whose box is it
-------------------------------------------------------------------------------
-- SD.char.lockboxes[guid] = { from, item, at, locked }. Every item has its own ID (guid),
-- so two of the same box from different friends each go back to the right one.
-- When that can't be told for sure, the box is left alone rather than guessed.
local pending = {}      -- taken from the mail, not in your bags yet: { id, from, before, till }

local function Records()
    SD.char.lockboxes = SD.char.lockboxes or {}
    return SD.char.lockboxes
end

local function GuidsOf(id)
    local out = {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == id then
                local guid = Guid(bag, slot)
                if guid then out[guid] = true end
            end
        end
    end
    return out
end

local function MatchArrivals()
    if #pending == 0 then return end
    local ids = {}
    for _, p in ipairs(pending) do ids[p.id] = ids[p.id] or {}; table.insert(ids[p.id], p) end
    for id, list in pairs(ids) do
        local new, sameSender = {}, true
        for guid in pairs(GuidsOf(id)) do
            if not list[1].before[guid] and not Records()[guid] then new[#new + 1] = guid end
        end
        for _, p in ipairs(list) do sameSender = sameSender and p.from == list[1].from end
        if #new > 0 then
            local sure = sameSender and #new <= #list
            for i = 1, #new do
                if sure then Records()[new[i]] = { from = list[i].from, item = id, at = time() } end
            end
            for i = 1, sure and #new or #list do list[i].done = true end
        end
    end
    for i = #pending, 1, -1 do
        if pending[i].done or pending[i].till < GetTime() then table.remove(pending, i) end
    end
end

-- Mail on Forever goes to "First Surname". Names can come with a realm tag on the end, or with a
-- hyphen where the space should be.
local function MailName(name)
    local rest = name:match("^(%S+%s+%S-)%-")
    if rest then return rest end
    local first, last = name:match("^([^%s%-]+)%-([^%s%-]+)$")
    return first and (first .. " " .. last) or name
end

local function MyMailName()
    local first, last = UnitName("player")
    return (last and last ~= "") and (first .. " " .. last) or first
end

-- One lockbox attachment of a letter from a player, or nil: { index, slot, id, from, need, key }.
local mailShowsLock = false     -- has a letter's tooltip said "Locked" this session?
local function MailBox(i, a)
    local _, _, from, subject, _, cod, _, _, _, returned, _, canReply, isGM = GetInboxHeaderInfo(i)
    if not from or from == "" or not canReply or isGM or returned or (cod or 0) > 0 then return nil end
    from = MailName(from)
    if from == MyMailName() then return nil end
    local link = GetInboxItemLink and GetInboxItemLink(i, a)
    local _, id = GetInboxItem(i, a)
    id = type(id) == "number" and id or (link and tonumber(link:match("item:(%d+)")))
    if not id then return nil end
    local locked, need
    if C_TooltipInfo and C_TooltipInfo.GetInboxItem then locked, need = ReadLock(C_TooltipInfo.GetInboxItem(i, a)) end
    if locked then mailShowsLock = true; seenLocked[id] = true end
    if not locked and (not BOXES[id] or mailShowsLock) then return nil end
    return { index = i, slot = a, id = id, from = from, need = need or BOXES[id],
             key = table.concat({ from, id, subject or "" }, "|") }
end

local function BoxesInMail()
    local out = {}
    if not (GetInboxNumItems and GetInboxHeaderInfo and GetInboxItem) then return out end
    for i = 1, GetInboxNumItems() or 0 do
        for a = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
            local box = MailBox(i, a)
            if box then out[#out + 1] = box end
        end
    end
    return out
end

-- A lockbox leaves a letter, by this window or by hand: remember who it's from.
local function Taken(i, a)
    if not SD:KnowsPickLock() or SD.db.lockboxMail == false then return end
    MatchArrivals()
    local box = MailBox(i, a)
    if box then
        pending[#pending + 1] = { id = box.id, from = box.from, before = GuidsOf(box.id), till = GetTime() + 10 }
    end
end

local hooked = false
local taking = false    -- our own button: it has noted the box already
local function HookMail()
    if hooked or not (hooksecurefunc and TakeInboxItem) then return end
    hooked = true
    hooksecurefunc("TakeInboxItem", function(i, a) if not taking then pcall(Taken, i, a or 1) end end)
    if AutoLootMailItem then
        hooksecurefunc("AutoLootMailItem", function(i)
            for a = 1, ATTACHMENTS_MAX_RECEIVE or 16 do pcall(Taken, i, a) end
        end)
    end
end

-------------------------------------------------------------------------------
-- What the next click does
-------------------------------------------------------------------------------
local skipped = {}      -- [key] = true: left in the mail this session
local busy              -- waiting for the game: { kind, guid, from, id, till }
local problem           -- why the last click didn't work
local sent = 0          -- sent back since the mailbox opened
local refused           -- a send the game just turned down: { name, at, says }
local resend = {}       -- [guid] = { at, try, auto }: refused because it was only just picked; goes again by itself
local gameSays          -- the red text the game showed while a letter was on its way

-- { kind = "send" | "pick" | "take" | "wait" | "none", box, from, left, tooHard }
function SD:LockboxStep()
    MatchArrivals()
    if busy and busy.till < GetTime() then
        problem = busy.kind == "take" and "The box didn't arrive. Are your bags full?" or "The mailbox didn't answer. Check it before trying again."
        busy = nil
    end
    local skill = self:LockpickingSkill()
    local records = Records()
    local send, pick, take, wait, hard, later
    local left = 0
    for _, box in ipairs(self:LockboxesInBags()) do
        local rec = box.guid and records[box.guid]
        if rec then
            if box.state == "locked" or box.state == "settling" then rec.locked = true end
            box.from = rec.from
            if box.state == "picked" and not rec.locked then
                records[box.guid] = nil     -- it came unlocked: nothing to do for them
            elseif box.state == "locked" and not CanPick(box.need, skill) then
                hard = hard or box
            else
                left = left + 1
                local again = resend[box.guid]
                if box.state == "picked" and again and again.at > GetTime() then later = later or box
                elseif box.state == "picked" then send = send or box
                elseif box.state == "locked" then pick = pick or box
                else wait = wait or box end
            end
        end
    end
    for _, box in ipairs(BoxesInMail()) do
        if not skipped[box.key] then
            if CanPick(box.need, skill) then
                left = left + 1
                take = take or box
            else
                hard = hard or box
            end
        end
    end
    local step = { left = left, tooHard = hard, skill = skill }
    local casting = UnitCastingInfo and UnitCastingInfo("player") ~= nil
    if busy or casting or #pending > 0 then
        step.kind, step.box = "wait", busy or send or pick or wait or take
        step.casting = casting
    elseif send then step.kind, step.box = "send", send
    elseif wait then step.kind, step.box = "wait", wait
    elseif pick then step.kind, step.box = "pick", pick
    elseif take then step.kind, step.box = "take", take
    elseif later then step.kind, step.box = "wait", later
        step.later = math.max(1, math.ceil(resend[later.guid].at - GetTime()))     -- seconds to go
    else step.kind = "none" end
    return step
end

local function RoomInBags()
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local free, family = C_Container.GetContainerNumFreeSlots(bag)
        if (free or 0) > 0 and (family or 0) == 0 then return true end
    end
    return false
end

local function Take(box)
    if not RoomInBags() then problem = "Your bags are full. Make room for the box first." return end
    busy = { kind = "take", id = box.id, from = box.from, till = GetTime() + 8 }
    Taken(box.index, box.slot)
    taking = true
    TakeInboxItem(box.index, box.slot)
    taking = false
end

-- Something of yours in the game's Send Mail tab? Then sending would mix with it.
local function LetterStarted()
    for i = 1, ATTACHMENTS_MAX_SEND or 12 do
        if HasSendMailItem and HasSendMailItem(i) then return true end
    end
    if (GetSendMailMoney and GetSendMailMoney() or 0) > 0 or (GetSendMailCOD and GetSendMailCOD() or 0) > 0 then return true end
    for _, box in ipairs({ SendMailNameEditBox or false, SendMailBodyEditBox or false }) do
        if box and (box:GetText() or "") ~= "" then return true end
    end
    return false
end

local function SendBack(box)
    if GetCursorInfo() then problem = "Put down what you're holding first." return end
    if LetterStarted() then problem = "You've started a letter in Send Mail. Send or clear it first." return end
    local tabOpen = SendMailFrame and SendMailFrame:IsShown() or false
    local function Undo(why)
        problem = why
        if GetCursorInfo() then ClearCursor() end
        if ClearSendMail then ClearSendMail() end
        if SetSendMailShowing then SetSendMailShowing(tabOpen) end
    end
    if SetSendMailShowing then SetSendMailShowing(true) end
    C_Container.PickupContainerItem(box.bag, box.slot)
    if GetCursorInfo() ~= "item" then return Undo("Couldn't pick up the box. Try again.") end
    ClickSendMailItemButton(1)
    -- only ever this box: the letter must hold it, and nothing may be left on the cursor
    local _, id = GetSendMailItem(1)
    if GetCursorInfo() or id ~= box.id then return Undo("The game won't let this box be mailed.") end
    if (GetSendMailPrice and GetSendMailPrice() or 0) > (GetMoney() or 0) then return Undo("You can't afford the postage.") end
    local this = { kind = "send", id = box.id, from = MailName(box.from), guid = box.guid, till = GetTime() + 10,
                   tabOpen = tabOpen }
    busy = this
    -- Let the attachment settle first: sent in the same instant, the game may refuse it (Forever, Dec 25).
    C_Timer.After(ATTACH, function()
        if busy ~= this then return end     -- the mailbox closed meanwhile
        local _, now = GetSendMailItem(1)
        if now ~= this.id then
            busy = nil
            Undo("The box came out of the letter. Try again.")
            return Refresh()
        end
        if SetSendMailCOD then SetSendMailCOD(0) end
        if SetSendMailMoney then SetSendMailMoney(0) end
        gameSays = nil
        this.till = GetTime() + 10
        SendMail(this.from, "Unlocked: " .. SD:ItemName(this.id), SD.db.lockboxNote ~= false and NOTE or "")
    end)
end

-- A box the game wasn't ready to mail goes again when its wait is over.
local function SendAgain()
    if InCombatLockdown() or not SD:MailboxOpen() then return end
    local step = SD:LockboxStep()
    local again = step.kind == "send" and resend[step.box.guid]
    if again and again.auto then
        again.auto = false
        SendBack(step.box)
    end
end

local function Same(a, b)
    return a and b and a.kind == b.kind and a.box and b.box and a.box.id == b.box.id
        and a.box.from == b.box.from and a.box.guid == b.box.guid
end

-- The window's button, after the game has done the secure part (picking).
local function Clicked(btn)
    if InCombatLockdown() or not SD:MailboxOpen() then return end
    local shown = btn.step
    if not shown then return end
    problem = nil
    if shown.kind == "pick" then
        if btn.box then lastPick = btn.box.guid end
        return
    end
    -- the bags or the mail changed since it was drawn: show the new step, do nothing
    local step = SD:LockboxStep()
    if Same(step, shown) then
        if step.kind == "take" then Take(step.box) elseif step.kind == "send" then SendBack(step.box) end
    end
    Refresh()
end

local function Skip()
    local step = SD:LockboxStep()
    if not step.box or step.kind == "wait" then return end
    problem = nil
    if step.kind == "take" then
        skipped[step.box.key] = true
    else
        Records()[step.box.guid] = nil
        SD:Print(("%s from %s stays in your bags."):format(SD:ItemName(step.box.id), step.box.from))
    end
    Refresh()
end

-------------------------------------------------------------------------------
-- The window beside the mailbox
-------------------------------------------------------------------------------
local win
local closed = false    -- closed with the X: until the mailbox is opened again
local wanted = false    -- opened with the mailbox's ShadyDealer button: stays, even with nothing to do

local LABEL = { take = "1. Take it out", pick = "2. Pick the lock", send = "3. Send it back" }

-- Beside the mailbox, or beside an open letter. By screen position, not anchored to them:
-- the game would lock its own mail window in combat if a secure button hung on it.
local function Place()
    local beside = OpenMailFrame and OpenMailFrame:IsShown() and OpenMailFrame or MailFrame
    local right = beside and beside:IsShown() and beside:GetRight()
    local x, y
    if right and beside:GetTop() then
        local scale = beside:GetEffectiveScale() / UIParent:GetEffectiveScale()
        x, y = math.floor(right * scale + 8), math.floor(beside:GetTop() * scale - 16)
    end
    if win.x == x and win.y == y and win.placed then return end
    win.x, win.y, win.placed = x, y, true
    win:ClearAllPoints()
    if x then win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y) else win:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
end

local function MakeWindow()
    win = CreateFrame("Frame", "ShadyDealerLockboxes", UIParent)
    win:SetSize(240, 126)
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    Style.Panel(win, 0.95)
    win:Hide()
    local title = Style.Text(win, 12)
    title:SetPoint("TOPLEFT", 10, -9)
    title:SetText("Lockboxes")
    Style.OnAccent(function(r, g, b) title:SetTextColor(r, g, b) end)
    local x = CreateFrame("Button", nil, win)
    x:SetSize(18, 18); x:SetPoint("TOPRIGHT", -5, -5)
    Style.Button(x, "x", 11, function() closed, wanted = true, false; Refresh() end)
    x.sdLabel:ClearAllPoints(); x.sdLabel:SetPoint("CENTER")
    win.what = Style.Text(win, 12)
    win.what:SetPoint("TOPLEFT", 10, -30); win.what:SetPoint("TOPRIGHT", -10, -30)
    win.what:SetJustifyH("LEFT"); win.what:SetWordWrap(false)
    win.note = Style.Text(win, 10)
    win.note:SetPoint("TOPLEFT", 10, -48); win.note:SetPoint("TOPRIGHT", -10, -48)
    win.note:SetHeight(26); win.note:SetJustifyH("LEFT"); win.note:SetJustifyV("TOP")
    local go = SecurePick("ShadyDealerLockboxGo", win)
    go:SetSize(160, 32); go:SetPoint("BOTTOMLEFT", 10, 12)
    Style.Button(go, "", 13)     -- no click handler: the game's secure one must stay
    go:SetScript("PostClick", function(self, button, down)
        if button == "LeftButton" and not down then Clicked(self) end
    end)
    win.go = go
    win.skip = CreateFrame("Button", nil, win)
    win.skip:SetSize(52, 32); win.skip:SetPoint("BOTTOMRIGHT", -10, 12)
    Style.Button(win.skip, "Skip", 11, Skip)
end

local function Draw()
    local step = SD:LockboxStep()
    if not (win:IsShown() or wanted) and step.kind == "none" and not step.tooHard then return end
    win.go.step = step
    Aim(win.go, step.kind == "pick" and step.box or nil)
    local box = step.box
    if box then
        win.what:SetText(("%s from %s"):format(SD:ItemName(box.id), box.from or "?"))
    else
        win.what:SetText(sent > 0 and ("All done: %d sent back."):format(sent) or "No lockboxes to pick.")
    end
    local note, bad = "", false
    if problem then note, bad = problem, true
    elseif step.kind == "pick" and (GetItemCount(THIEVES_TOOLS) or 0) == 0 then note, bad = "You need Thieves' Tools in your bags.", true
    elseif step.later then note = "The game won't mail a box right after it's picked. It'll send by itself."
    elseif step.kind == "wait" then note = step.casting and "Picking... stand still." or "One moment..."
    elseif step.kind == "send" then note = "Picked, and still unopened."
    elseif step.left > 1 then note = ("%d boxes to do."):format(step.left)
    elseif step.kind == "none" and not step.tooHard and sent == 0 then
        note = "Locked boxes people mail you show up here."
    elseif step.kind == "none" and step.tooHard then
        note = ("%s needs %d Lockpicking; you have %d."):format(SD:ItemName(step.tooHard.id), step.tooHard.need or 0, step.skill or 0)
    end
    win.note:SetText(note)
    if bad then win.note:SetTextColor(1, 0.45, 0.35) else win.note:SetTextColor(1, 1, 1, 0.65) end
    win.go.sdLabel:SetText(LABEL[step.kind] or (step.later and ("Sending in %d..."):format(step.later) or step.kind == "wait" and "Wait..." or sent > 0 and "Done" or "Nothing to do"))
    win.go:SetAlpha(LABEL[step.kind] and 1 or 0.45)
    win.skip:SetShown(LABEL[step.kind] ~= nil)
    Place()
    win:Show()
end

-- The ShadyDealer button in the mailbox's title bar, by the X: always there, opens and
-- closes the window. An ordinary button, so it may hang on the game's mail window.
local tab
local function MailButton()
    if not MailFrame then return end
    if not tab then
        tab = CreateFrame("Button", "ShadyDealerMailButton", MailFrame)
        tab:SetSize(98, 20)
        local close = MailFrame.CloseButton or MailFrameCloseButton
        -- the X sits a little above the middle of the title bar: come down to the middle
        if close then tab:SetPoint("RIGHT", close, "LEFT", -4, -1.7) else tab:SetPoint("TOPRIGHT", -32, -3) end
        tab:SetFrameLevel(((close or MailFrame):GetFrameLevel() or 0) + 5)
        Style.Button(tab, "ShadyDealer", 11, function()
            if InCombatLockdown() then SD:Print("The lockbox window opens after combat.") return end
            if win and win:IsShown() then closed, wanted = true, false else closed, wanted = false, true end
            Refresh()
        end)
        local icon = tab:CreateTexture(nil, "ARTWORK")
        icon:SetTexture("Interface\\AddOns\\ShadyDealer\\media\\icon")
        icon:SetSize(16, 16)
        icon:SetPoint("LEFT", 4, 0)
        tab.sdLabel:ClearAllPoints()
        tab.sdLabel:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        tab:HookScript("OnEnter", function(self)
            Style.Tooltip(self, "ShadyDealer lockboxes", { "Click: open or close the lockbox window.",
                "It takes out locked boxes people mailed you, picks them and sends them back unopened." })
        end)
        tab:HookScript("OnLeave", GameTooltip_Hide)
    end
    tab:SetShown(SD.db.lockboxMail ~= false and SD:KnowsPickLock())
end

-------------------------------------------------------------------------------
-- The Pick Lock icon in the trade window
-------------------------------------------------------------------------------
local TRADE_SLOT = 7            -- "Will not be traded"
local TRADE_BUTTON = "TradeRecipientItem7ItemButton"
local trade                     -- the icon
local tradePicked = false       -- link of a box just picked in the slot: it may read Locked until the trade is done

-- In a trade the spell only waits on the item ("Pick Lock" in green in the slot): the lock opens when
-- both players accept. Until then the box still reads Locked.
local function SpellWaiting()
    return GetTradeTargetItemInfo and select(6, GetTradeTargetItemInfo(TRADE_SLOT)) ~= nil or false
end

-- The locked box the other player put in the slot: { id, need, can, skill }, or nil.
function SD:TradeBox()
    if not (TradeFrame and TradeFrame:IsShown() and GetTradeTargetItemLink) then tradePicked = false return nil end
    local link = GetTradeTargetItemLink(TRADE_SLOT)
    if not link then tradePicked = false return nil end
    if tradePicked == link or SpellWaiting() or not (C_TooltipInfo and C_TooltipInfo.GetTradeTargetItem) then return nil end
    tradePicked = false
    local locked, need = ReadLock(C_TooltipInfo.GetTradeTargetItem(TRADE_SLOT))
    if not locked then return nil end
    local id = tonumber(link:match("item:(%d+)"))
    need = need or BOXES[id]
    local skill = self:LockpickingSkill()
    local knows = self:KnowsPickLock()
    return { id = id, need = need, skill = skill, knows = knows, can = knows and CanPick(need, skill) }
end

local function MakeTradeButton()
    trade = SecurePick("ShadyDealerTradePick", UIParent)
    trade:SetSize(36, 36)
    trade:SetFrameStrata("HIGH")
    trade:SetClampedToScreen(true)
    trade:Hide()
    trade.icon = trade:CreateTexture(nil, "ARTWORK")
    trade.icon:SetPoint("TOPLEFT", 1, -1); trade.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    trade.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    trade.icon:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(PICK_LOCK) or 136058)
    Style.Border(trade, 0, 0, 0, 1)
    -- the glow: a soft ring that pulses while you can pick the box
    trade.glow = CreateFrame("Frame", nil, trade)
    trade.glow:SetAllPoints()
    local ring = trade.glow:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    ring:SetBlendMode("ADD")
    ring:SetVertexColor(1, 0.85, 0.2)
    ring:SetPoint("CENTER")
    ring:SetSize(68, 68)
    trade.glow:SetScript("OnUpdate", function(self) self:SetAlpha(0.65 + 0.35 * math.sin(GetTime() * 4)) end)
    trade:SetScript("PostClick", function(self, button, down)
        if button == "LeftButton" and not down and self.can then lastPick = "trade" end
    end)
    trade:SetScript("OnEnter", function(self)
        local box = SD:TradeBox()
        if not box then return end
        local lines = {}
        if box.can then
            lines[1] = "Click: pick " .. SD:ItemName(box.id) .. ". Stand still while it picks."
            if (GetItemCount(THIEVES_TOOLS) or 0) == 0 then lines[2] = "You have no Thieves' Tools in your bags." end
        elseif not box.knows then
            lines[1] = "You don't know Pick Lock yet. Rogues can learn it from level 16."
            if box.need then lines[2] = { "This box needs Lockpicking", box.need } end
        else
            lines[1] = ("Your Lockpicking isn't high enough for %s."):format(SD:ItemName(box.id))
            lines[2] = { "It needs", box.need }
            lines[3] = { "You have", box.skill }
        end
        Style.Tooltip(self, "Pick Lock", lines)
    end)
    trade:SetScript("OnLeave", GameTooltip_Hide)
end

-- Right beside the trade window, level with the slot. By screen position, like the mailbox window.
local function PlaceTrade()
    local slot = _G[TRADE_BUTTON]
    local right, _, y = TradeFrame:GetRight(), nil, nil
    if slot and slot.GetCenter then _, y = slot:GetCenter() end
    trade:ClearAllPoints()
    if right and y then
        local ui = UIParent:GetEffectiveScale()
        trade:SetPoint("LEFT", UIParent, "BOTTOMLEFT", right * TradeFrame:GetEffectiveScale() / ui + 8,
            y * slot:GetEffectiveScale() / ui)
    else
        trade:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

-- Not in combat: it's a secure button.
local function UpdateTrade()
    if InCombatLockdown() then return end
    local box = SD.db.lockboxTrade ~= false and SD.isRogue and SD:TradeBox() or nil
    if not box then
        if trade and trade:IsShown() then
            trade:Hide()
            if lastPick == "trade" and TradeFrame:IsShown() and SpellWaiting() then
                SD:Print("Pick Lock is on the box. It unlocks when you both accept the trade.")
            end
        end
        return
    end
    if not trade then MakeTradeButton() end
    trade.can = box.can
    trade:SetAttribute("type1", box.can and "macro" or nil)
    -- cast it, then click the slot: the game's own way to use a spell on the other player's item
    trade:SetAttribute("macrotext1", box.can and ("/cast " .. PickName() .. "\n/click " .. TRADE_BUTTON) or nil)
    trade.icon:SetDesaturated(not box.can)
    trade.glow:SetShown(box.can)
    PlaceTrade()
    if not trade:IsShown() then trade:Show() end
end

function Refresh()
    if not SD.db then return end
    UpdateTrade()
    if SD:MailboxOpen() then MailButton() end
    if InCombatLockdown() then return end
    local bar = ShadyDealerPickLock
    if bar and bar:IsShown() then SD:UpdatePickLockButton(bar) end
    if SD:MailboxOpen() and not closed and SD.db.lockboxMail ~= false and SD:KnowsPickLock() then
        if not win then MakeWindow() end
        Draw()
    elseif win and win:IsShown() then
        win:Hide()
    end
end

-- The mailbox closed (Extras.lua notices it).
function SD:LockboxMailClosed()
    busy, problem, wanted = nil, nil, false
    wipe(resend)
    C_Timer.After(0, Refresh)
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "UI_ERROR_MESSAGE",
                     "BAG_UPDATE_DELAYED", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED",
                     "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                     "TRADE_SHOW", "TRADE_UPDATE", "TRADE_TARGET_ITEM_CHANGED", "TRADE_CLOSED" }) do
    ev:RegisterEvent(e)
end

-- "Internal Bag Error" is what a box picked moments ago gets (Forever, Dec 25; the same click worked
-- half a minute later). Plan another try: true, or false when it isn't that or it has had enough tries.
local function TryLater(this)
    if this.says ~= (ERR_INTERNAL_BAG_ERROR or "Internal Bag Error") and this.says ~= "Internal Bag Error" then return false end
    local try = (resend[this.guid] and resend[this.guid].try or 0) + 1
    if not WAITS[try] then resend[this.guid] = nil return false end
    resend[this.guid] = { at = GetTime() + WAITS[try], try = try, auto = true }
    this.again, problem = true, nil
    return true
end

-- The game turned a letter down: say so, with its own reason when it gives one.
local function Refused(failed)
    local this = { name = SD:ItemName(failed.id), at = GetTime(), says = gameSays, guid = failed.guid }
    refused, gameSays = this, nil
    problem = this.says and ("Not sent: " .. this.says) or "The mailbox refused it. The box is still in your bags."
    if TryLater(this) then return end
    C_Timer.After(0.6, function()
        if this.again then return end
        SD:Print(("The mailbox refused %s for %s, so it's still in your bags. %s"):format(this.name, failed.from,
            this.says and ("The game says: " .. this.says) or "The game gave no reason."))
    end)
end

-- While the mailbox is open, keep up with it (a picked box changes without a clear event).
local since = 0
ev:SetScript("OnUpdate", function(_, elapsed)
    since = since + (elapsed or 0)
    if since < 0.25 then return end
    since = 0
    if win and win:IsShown() then SendAgain(); Refresh()
    elseif (TradeFrame and TradeFrame:IsShown()) or (trade and trade:IsShown()) then UpdateTrade() end
end)

ev:SetScript("OnEvent", function(_, event, a1, a2, a3)
    if event == "PLAYER_LOGIN" then
        if not SD.isRogue then ev:UnregisterAllEvents(); ev:SetScript("OnUpdate", nil) return end
        HookMail()
        -- boxes gone for a month (sold, opened, handed over) are forgotten
        for guid, rec in pairs(Records()) do
            if time() - (rec.at or 0) > 30 * 86400 then SD.char.lockboxes[guid] = nil end
        end
        return
    end
    if event == "MAIL_SHOW" then
        closed, wanted, sent, problem, busy = false, false, 0, nil, nil
        wipe(resend)
        HookMail()
        Refresh()
        C_Timer.After(0.6, Refresh)
        return
    elseif event == "MAIL_SEND_SUCCESS" then
        if busy and busy.kind == "send" then
            Records()[busy.guid], resend[busy.guid] = nil, nil
            sent = sent + 1
            SD:Print(("Sent %s back to %s, unlocked and unopened."):format(SD:ItemName(busy.id), busy.from))
            if SetSendMailShowing then SetSendMailShowing(busy.tabOpen) end
            busy = nil
        end
    elseif event == "MAIL_FAILED" then
        -- Let go of it first: emptying the letter makes the game say MAIL_SEND_SUCCESS right away,
        -- and that must not count as this box being sent.
        local failed = busy
        busy = nil
        if failed and failed.kind == "send" then
            if ClearSendMail then ClearSendMail() end
            if SetSendMailShowing then SetSendMailShowing(failed.tabOpen) end
            Refused(failed)
        elseif failed then
            wipe(pending)
            problem = "The mailbox didn't hand it over."
        end
    elseif event == "UI_ERROR_MESSAGE" then
        -- the game's own reason can come just before or just after MAIL_FAILED
        if type(a2) ~= "string" then return end
        if busy and busy.kind == "send" then gameSays = a2
        elseif refused and not refused.says and GetTime() - refused.at < 0.5 then
            refused.says = a2
            if not TryLater(refused) then problem = "Not sent: " .. a2 end
        else return end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if a1 ~= "player" or a3 ~= PICK_LOCK then return end
        if lastPick == "trade" then
            tradePicked = GetTradeTargetItemLink and GetTradeTargetItemLink(TRADE_SLOT) or false
            lastPick = nil
        end
        if lastPick then settled[lastPick] = GetTime() + SETTLE; lastPick = nil end
        C_Timer.After(0.3, Refresh); C_Timer.After(1, Refresh); C_Timer.After(SETTLE + 0.2, Refresh)
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
        if a1 ~= "player" or a3 ~= PICK_LOCK then return end
        lastPick = nil
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- the last moment a window with a secure button may be hidden
        if not InCombatLockdown() then
            if win and win:IsShown() then win:Hide() end
            if trade and trade:IsShown() then trade:Hide() end
        end
        return
    elseif event == "BAG_UPDATE_DELAYED" then
        MatchArrivals()
        if busy and busy.kind == "take" and #pending == 0 then busy = nil end
    end
    Refresh()
end)
