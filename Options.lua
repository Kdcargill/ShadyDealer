-- ShadyDealer: the menu. ShadyDealer's own window, drawn to look like
-- EllesmereUI's options panel (sidebar, header, tabs, striped rows).
local _, SD = ...
local Style = SD.Style

-- Sidebar rows (modules) and their tabs (pages).
local MODULES = {
    { key = "Supplies", title = "Supplies",
      description = "How much of each powder and poison to keep, and what you have now.",
      pages = { "Stock", "Poisons" } },
    { key = "Vendors", title = "Vendors",
      description = "Where to buy what you need, nearest first, and buying it automatically.",
      pages = { "Nearest Vendor", "Auto Buy" } },
    { key = "Settings", title = "Alerts and Bar",
      description = "Warnings when supplies run low or poisons wear off, and the tracker bar.",
      pages = { "Alerts", "Tracker Bar" } },
    { key = "Profiles", title = "Profiles",
      description = "Share settings and screen positions between your characters.",
      pages = { "Profiles" } },
}

local function Blank() return {} end

local function Set(key, value)
    SD.db[key] = value
    SD:Changed("settings")
end

local function HudSet(key, value)
    SD.db.hud[key] = value
    SD:Changed("settings")
end

-------------------------------------------------------------------------------
-- Page builders. W is the widget set in Style.lua.
-------------------------------------------------------------------------------
local Build = {}

local function SupplyRow(W, parent, y, entry)
    local item = SD:EntryItem(entry)
    local name = SD:ItemName(item)
    local have, target = SD:Have(entry), SD:Target(entry)
    local status = SD:NotNeeded(entry) and "not needed with Reagent Economy" or SD:Available(entry) and ("%d in bags"):format(have) or "not learned yet"
    local left = {
        type = "slider", text = ("%s  |cff888888(%s)|r"):format(name, status),
        min = 0, max = 100, step = 1, typeMax = 1000,
        tooltip = (entry.note or "") .. " Keep this many in your bags; 0 stops tracking it. Drag the slider or type a number in the box (up to 1000).",
        getValue = function() return SD.db.targets[entry.key] or 0 end,
        setValue = function(v) SD.db.targets[entry.key] = v; SD:Changed("targets") end,
    }
    local right
    if SD:NotNeeded(entry) then
        right = { type = "label", text = "Vanish is free with Reagent Economy" }
    elseif entry.kind == "vendor" then
        right = { type = "labeledButton", text = "Nearest seller", buttonText = "Show the way",
                  onClick = function() SD:WaypointForItem(entry.item) end }
    elseif entry.kind == "craft" then
        local rank = SD:BestRank(entry)
        local short = SD:Shortfall(entry)
        if rank then
            local can = SD:CanCraftCount(rank) * (rank.makes or 1)   -- items the reagents make
            right = { type = "labeledButton",
                      text = short <= 0 and "Stocked" or SD:IsFree(rank) and ("Need %d, free to make"):format(short)
                          or ("Need %d, reagents for %d"):format(short, can),
                      buttonText = "Craft", onClick = function() SD:Craft(entry) end,
                      tooltip = ("Opens %s if needed, then makes what you are short. Each craft needs your click."):format(entry.cook and "Cooking" or "Poisons") }
        elseif entry.cook then
            right = { type = "labeledButton", text = "No Cooking recipe: buy it at the Auction House",
                      buttonText = "Steps", onClick = function() SD:Craft(entry) end,
                      tooltip = "Cook it yourself once you have Cooking and the Thistle Tea recipe (open Cooking once so ShadyDealer sees it). Until then the guide sends you to the Auction House for it." }
        else
            right = { type = "label", text = "Learn it from a rogue trainer" }
        end
    else
        right = { type = "label", text = have < target and ("Short by %d"):format(target - have) or "Stocked" }
    end
    local _, h = W:DualRow(parent, y, left, right)
    return h
end

Build["Supplies:Stock"] = function(W, parent, y)
    local _, h = W:SectionHeader(parent, "Powders and Tea", y); y = y - h
    for _, entry in ipairs(SD.SUPPLIES) do y = y - SupplyRow(W, parent, y, entry) end
    _, h = W:SectionHeader(parent, "How Poisons Count", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Count only your best rank",
        tooltip = "On: lower-rank poisons in your bags don't count toward the target.",
        getValue = function() return SD.db.ignoreLowerRanks end,
        setValue = function(v) Set("ignoreLowerRanks", v) end,
    }, {
        type = "slider", text = "Low at % of target", min = 0, max = 100, step = 5,
        tooltip = "A supply counts as low at or below this share of its target: 50% means 10 or fewer when you keep 20. Low supplies get a warning, a red count on the bar and a note when you join a group or enter a dungeon.",
        getValue = function() return SD.db.warnPct end,
        setValue = function(v) Set("warnPct", v) end,
    }); y = y - h
    return y
end

Build["Supplies:Poisons"] = function(W, parent, y)
    local _, h = W:SectionHeader(parent, "Poisons to Keep", y); y = y - h
    for _, entry in ipairs(SD.POISONS) do y = y - SupplyRow(W, parent, y, entry) end
    _, h = W:SectionHeader(parent, "Weapons", y); y = y - h
    local values, order = {}, {}
    for _, p in ipairs(SD.POISONS) do values[p.key] = p.name; order[#order + 1] = p.key end
    _, h = W:DualRow(parent, y, {
        type = "dropdown", text = "Main hand poison", values = values, order = order,
        tooltip = "Left-click a poison on the tracker bar to put it on your main hand.",
        getValue = function() return SD.db.mainHandPoison end,
        setValue = function(v) Set("mainHandPoison", v) end,
    }, {
        type = "dropdown", text = "Off hand poison", values = values, order = order,
        tooltip = "Right-click a poison on the tracker bar to put it on your off hand.",
        getValue = function() return SD.db.offHandPoison end,
        setValue = function(v) Set("offHandPoison", v) end,
    }); y = y - h
    return y
end

Build["Vendors:Nearest Vendor"] = function(W, parent, y)
    local _, h
    local list = SD:ShoppingList()
    local items = {}
    for itemID in pairs(list) do items[#items + 1] = itemID end
    table.sort(items)

    _, h = W:WideButton(parent, "Take me to the nearest vendor", y, function() SD:GoToBestVendor() end); y = y - h

    _, h = W:SectionHeader(parent, "Shopping List", y); y = y - h
    if #items == 0 then
        _, h = W:DualRow(parent, y, { type = "label", text = "Your supplies are stocked." }, Blank()); y = y - h
    else
        for i = 1, #items, 2 do
            local function half(itemID)
                if not itemID then return Blank() end
                local sold = SD.ITEM_VENDORS[itemID] and #SD.ITEM_VENDORS[itemID] > 0
                return { type = "label", text = ("%d  %s%s"):format(list[itemID], SD:ItemName(itemID),
                    sold and "" or "  |cff888888(no vendor: gather or Auction House)|r") }
            end
            _, h = W:DualRow(parent, y, half(items[i]), half(items[i + 1])); y = y - h
        end
    end

    -- With nothing to buy, still show where Flash Powder is.
    local lookup = #items > 0 and items or { 5140 }
    local vendors = SD:FindVendors(lookup)
    _, h = W:SectionHeader(parent, #items > 0 and "Vendors Near You" or "Flash Powder Near You", y); y = y - h
    if not SD:PlayerWorldPos() then
        _, h = W:DualRow(parent, y, { type = "label", text = "Your position can't be read here (inside an instance?). Showing every vendor." }, Blank()); y = y - h
    end
    for i = 1, math.min(8, #vendors) do
        local v = vendors[i]
        local name, where = SD:DescribeVendor(v)
        local sells = {}
        for _, itemID in ipairs(lookup) do
            if v.sells[itemID] then sells[#sells + 1] = SD:ItemName(itemID) end
        end
        _, h = W:DualRow(parent, y,
            { type = "label", text = name, tooltip = "Sells " .. table.concat(sells, ", ") },
            { type = "labeledButton", text = where, buttonText = "Waypoint",
              onClick = function() SD:SetWaypoint(v) end }); y = y - h
    end
    if #vendors == 0 then
        _, h = W:DualRow(parent, y, { type = "label", text = "No vendor of your faction sells these." }, Blank()); y = y - h
    end
    return y
end

Build["Vendors:Auto Buy"] = function(W, parent, y)
    local _, h = W:SectionHeader(parent, "At the Vendor", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Buy what's missing when I talk to a vendor",
        getValue = function() return SD.db.autoBuy end,
        setValue = function(v) Set("autoBuy", v) end,
    }, {
        type = "toggle", text = "Include poison reagents",
        tooltip = "Buys dusts, essences, Deathweed and vials for the poisons you're short on.",
        getValue = function() return SD.db.buyReagents end,
        setValue = function(v) Set("buyReagents", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "slider", text = "Ask before spending over (gold)", min = 0, max = 200, step = 1, typeMax = 9999,
        getValue = function() return SD.db.goldCap end,
        setValue = function(v) Set("goldCap", v) end,
    }, {
        type = "label",
        text = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Restocker"))
            and "Restocker: ShadyDealer buys only what it won't" or "Restocker isn't installed",
        tooltip = "When Restocker also restocks an item, ShadyDealer buys only what Restocker won't, so nothing is bought twice.",
    }); y = y - h
    _, h = W:SectionHeader(parent, "Bank, Alts and Prices", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Count my bank",
        tooltip = "Supplies in your bank count toward your targets; the step-by-step guide adds a step to take them out. (Your bank is known once you've opened it this session or before.)",
        getValue = function() return SD.db.useBank ~= false end,
        setValue = function(v) Set("useBank", v) end,
    }, {
        type = "toggle", text = "Show what my alts have",
        tooltip = "With Syndicator installed, the guide notes which of your other characters hold an item, so you can mail it over.",
        getValue = function() return SD.db.useAlts ~= false end,
        setValue = function(v) Set("useAlts", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Buy where it's cheaper",
        tooltip = "With Auctionator's prices, when the guide sends you to the Auction House anyway (for Fadeleaf), anything that costs less there than at a vendor is bought there too. It never adds an Auction House trip just to save a little. Vendor prices are learned when you visit vendors.",
        getValue = function() return SD.db.preferCheaper ~= false end,
        setValue = function(v) Set("preferCheaper", v) end,
    }, {
        type = "toggle", text = "Take supplies out of my bank",
        tooltip = "Open the bank while the step-by-step guide has a bank step, and ShadyDealer moves exactly what the step lists into your bags. Off: click Take it out on the step instead.",
        getValue = function() return SD.db.takeFromBank ~= false end,
        setValue = function(v) Set("takeFromBank", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Put my extras in the bank",
        tooltip = "Open the bank, and any powder, tea or poison you carry beyond the number you keep (Supplies) goes in; exactly that number stays in your bags. Anything set to 0 is left alone, and so are reagents.",
        getValue = function() return SD.db.depositExtra == true end,
        setValue = function(v) Set("depositExtra", v) end,
    }, Blank()); y = y - h
    _, h = W:SectionHeader(parent, "Finding a Vendor", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Step-by-step guide",
        tooltip = "When you click to make something and you're short on reagents, a window shows every step: where to go (with an arrow), what to buy, then what to make. /sd steps opens it for everything.",
        getValue = function() return SD.db.steps.enabled end,
        setValue = function(v) SD.db.steps.enabled = v; if not v then SD:CloseSteps() end end,
    }, {
        type = "button", text = "Open the guide for everything",
        onClick = function() SD:OpenSteps(SD:AllEntries(), "Restock everything") end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Show the arrow to the vendor",
        tooltip = "A small window with an arrow that turns toward the vendor and counts down the distance. Drag it anywhere.",
        getValue = function() return SD.db.arrow.shown end,
        setValue = function(v) SD.db.arrow.shown = v; if not v then SD:HideArrow() end end,
    }, {
        type = "slider", text = "Arrow size %", min = 50, max = 200, step = 10,
        getValue = function() return math.floor(SD.db.arrow.scale * 100 + 0.5) end,
        setValue = function(v)
            SD.db.arrow.scale = v / 100
            if ShadyDealerArrow then ShadyDealerArrow:SetScale(v / 100) end
        end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Fastest route (Shortest Path Forever)",
        tooltip = "When Shortest Path Forever is installed, ShadyDealer's arrow follows its fastest route (flight paths, boats, zeppelins, portals) and shows each step, instead of pointing straight at the vendor. Its own arrow stays hidden while ShadyDealer's is up.",
        getValue = function() return SD.db.useShortestPath ~= false end,
        setValue = function(v) SD.db.useShortestPath = v; if not v then SD:StopRoute() end end,
        disabled = function() return not SD:HasShortestPath() end,
    }, { type = "label", text = SD:HasShortestPath() and "Shortest Path Forever found" or "Shortest Path Forever isn't installed" }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Also use TomTom arrows",
        tooltip = "When TomTom is installed, waypoints get its arrow too.",
        getValue = function() return SD.db.useTomTom end,
        setValue = function(v) Set("useTomTom", v) end,
    }, {
        type = "labeledButton", text = "Arrow position", buttonText = "Put it back",
        onClick = function()
            local a = SD.db.arrow
            a.point, a.relPoint, a.x, a.y = "TOP", "TOP", 0, -140
            if ShadyDealerArrow then
                ShadyDealerArrow:ClearAllPoints()
                ShadyDealerArrow:SetPoint("TOP", UIParent, "TOP", 0, -140)
            end
        end,
    }); y = y - h
    return y
end

Build["Settings:Alerts"] = function(W, parent, y)
    local _, h = W:SectionHeader(parent, "Warnings", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Check supplies before a dungeon",
        tooltip = "When you enter a dungeon or join a group, says which supplies are low (see Low at % of target).",
        getValue = function() return SD.db.alertDungeon ~= false end,
        setValue = function(v) Set("alertDungeon", v) end,
    }, {
        type = "toggle", text = "New poison ranks at the trainer",
        tooltip = "When you reach the level for a better rank of a poison you track, says so; the step-by-step guide adds a step to learn it.",
        getValue = function() return SD.db.alertNewRanks ~= false end,
        setValue = function(v) Set("alertNewRanks", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Low on supplies",
        getValue = function() return SD.db.alertLowStock end,
        setValue = function(v) Set("alertLowStock", v) end,
    }, {
        type = "toggle", text = "Weapon has no poison",
        tooltip = "Starts off when EllesmereUI's buff reminders already remind you about weapon poisons.",
        getValue = function() return SD:WeaponAlert("alertMissingPoison") end,
        setValue = function(v) Set("alertMissingPoison", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Poison about to wear off",
        tooltip = "Starts off when EllesmereUI's buff reminders already remind you about weapon poisons.",
        getValue = function() return SD:WeaponAlert("alertExpiring") end,
        setValue = function(v) Set("alertExpiring", v) end,
    }, {
        type = "slider", text = "Minutes left to warn", min = 1, max = 30, step = 1,
        getValue = function() return SD.db.expiringMins end,
        setValue = function(v) Set("expiringMins", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Play a sound",
        getValue = function() return SD.db.alertSound end,
        setValue = function(v) Set("alertSound", v) end,
    }, {
        type = "toggle", text = "Also write in chat",
        getValue = function() return SD.db.alertChat end,
        setValue = function(v) Set("alertChat", v) end,
    }); y = y - h
    _, h = W:SectionHeader(parent, "Alert Text", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "labeledButton", text = "Where alerts show", buttonText = "Move",
        tooltip = "Shows a sample alert you can drag anywhere. The arrows (up and down on its right side, left and right under its bottom right corner) nudge it 1 pixel (Shift: 10); X and Y count from the middle of the screen. Click Done when it's where you want it (also /sd alerts).",
        onClick = function() SD:MoveAlertText(true) end,
    }, {
        type = "slider", text = "Alert text size", min = 10, max = 32, step = 1,
        getValue = function() return SD.db.alertText.size end,
        setValue = function(v) SD:SetAlertTextSize(v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "labeledButton", text = "Alert text position", buttonText = "Put it back",
        onClick = function() SD:ResetAlertText() end,
    }); y = y - h
    return y
end

Build["Settings:Tracker Bar"] = function(W, parent, y)
    local _, h = W:SectionHeader(parent, "Tracker Bar", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Show the tracker bar",
        getValue = function() return SD.db.hud.shown end,
        setValue = function(v) HudSet("shown", v) end,
    }, {
        type = "toggle", text = "Lock position",
        tooltip = "Unlocked, drag the bar by its title strip.",
        getValue = function() return SD.db.hud.locked end,
        setValue = function(v) HudSet("locked", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "slider", text = "Icons per row", min = 1, max = 12, step = 1,
        tooltip = "Supplies and the vendor button go on top, the poisons on a row of their own below. More icons than this flow down into new rows.",
        getValue = function() return SD.db.hud.columns end,
        setValue = function(v) HudSet("columns", v) end,
    }, {
        type = "slider", text = "Icon size", min = 20, max = 56, step = 1,
        getValue = function() return SD.db.hud.iconSize end,
        setValue = function(v) HudSet("iconSize", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "slider", text = "Scale %", min = 50, max = 200, step = 5,
        getValue = function() return math.floor(SD.db.hud.scale * 100 + 0.5) end,
        setValue = function(v) HudSet("scale", v / 100) end,
    }, Blank()); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Show main and off hand poisons",
        tooltip = "Starts off when EllesmereUI's buff reminders already remind you about weapon poisons. Also in the bar's right-click menu.",
        getValue = function() return SD:ShowWeaponIcons() end,
        setValue = function(v) HudSet("showWeapons", v) end,
    }, {
        type = "toggle", text = "Show the vendor button",
        getValue = function() return SD.db.hud.showShop end,
        setValue = function(v) HudSet("showShop", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Show the Restock strip",
        tooltip = "A small strip on top of the bar: click it for the step-by-step guide to restock everything.",
        getValue = function() return SD.db.hud.showRestock ~= false end,
        setValue = function(v) HudSet("showRestock", v) end,
    }, {
        type = "toggle", text = "Show Blinding Powder",
        tooltip = "Shown even before you learn it. Click it at the Auction House to shop for Fadeleaf.",
        getValue = function() return SD.db.hud.showBlinding end,
        setValue = function(v) HudSet("showBlinding", v) end,
    }); y = y - h
    _, h = W:SectionHeader(parent, "Lockboxes", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Show the Pick Lock button",
        tooltip = "Next to the vendor button. Each click picks the next locked box in your bags; it never opens them.",
        getValue = function() return SD.db.hud.showPickLock ~= false end,
        setValue = function(v) HudSet("showPickLock", v) end,
    }, {
        type = "toggle", text = "Lockbox window at the mailbox",
        tooltip = "When someone has mailed you a locked box, a small window beside the mailbox takes it out, picks it and sends it back unopened: one click per step. The ShadyDealer button by the mailbox's X opens it any time.",
        getValue = function() return SD.db.lockboxMail ~= false end,
        setValue = function(v) Set("lockboxMail", v) end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Pick Lock icon when trading",
        tooltip = "When the other player puts a locked box in the \"Will not be traded\" slot, a Pick Lock icon shows beside the trade window. It glows when you can pick the box; otherwise hover over it to see the skill it needs.",
        getValue = function() return SD.db.lockboxTrade ~= false end,
        setValue = function(v) Set("lockboxTrade", v) end,
    }, {
        type = "toggle", text = "Sign the letters I send back",
        tooltip = "Lockboxes you mail back come with this line: \"Lockpicking brought to you by The ShadyDealer\".",
        getValue = function() return SD.db.lockboxNote ~= false end,
        setValue = function(v) Set("lockboxNote", v) end,
    }); y = y - h
    _, h = W:SectionHeader(parent, "Minimap Button", y); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "toggle", text = "Show the minimap button",
        tooltip = "EllesmereUI's minimap collects it into its buttons section like other addon buttons.",
        getValue = function() return not SD.db.minimap.hide end,
        setValue = function(v) SD.db.minimap.hide = not v; SD:Changed("settings") end,
    }, Blank()); y = y - h
    _, h = W:WideButton(parent, "Put the bar back in the middle", y, function()
        local hud = SD.db.hud
        hud.point, hud.relPoint, hud.x, hud.y = "CENTER", "CENTER", 0, -220
        SD:Changed("position")
    end); y = y - h
    _, h = W:WideButton(parent, "Reset all ShadyDealer settings", y, function()
        Style.Confirm("ShadyDealer", ("Put every setting of the %s profile back to its default?"):format(SD.profileName), "Reset", function() SD:ResetSettings() end)
    end); y = y - h
    return y
end

Build["Profiles:Profiles"] = function(W, parent, y)
    local current = SD.profileName
    local names = SD:ProfileNames()
    local function values(skip)
        local v, order = {}, {}
        for _, n in ipairs(names) do
            if n ~= skip then v[n] = n; order[#order + 1] = n end
        end
        return v, order
    end
    local _, h = W:SectionHeader(parent, "This Character", y); y = y - h
    _, h = W:Note(parent, ("%s uses the |cffffffff%s|r profile. Every character on the same profile has the same settings, and the tracker bar, arrow, guide and this window sit in the same places on screen. New characters start on Default."):format(SD:CharKey(), current), y); y = y - h
    local all, order = values()
    _, h = W:DualRow(parent, y, {
        type = "dropdown", text = "Profile", values = all, order = order,
        tooltip = "Switch this character to another profile. Your settings and positions change to that profile's at once.",
        getValue = function() return current end,
        setValue = function(v) if v ~= current then SD:SetProfile(v) end end,
    }, {
        type = "labeledButton", text = "Characters using it", buttonText = "New profile", width = 110,
        onClick = function()
            Style.Prompt("New profile", "Name the new profile. It starts as a copy of " .. current .. ", and this character switches to it.", "Create", function(name)
                if SD.global.profiles[name] then SD:Print("There's already a profile called " .. name .. ".") return end
                SD:SetProfile(name)
                SD:Print("Now using the profile " .. name .. ".")
            end)
        end,
    }); y = y - h
    _, h = W:DualRow(parent, y, {
        type = "label", text = ("Characters on %s: %d"):format(current, SD:ProfileUsers(current)),
    }, {
        type = "labeledButton", text = "Just this character", buttonText = "Own profile", width = 110,
        tooltip = "Give this character a profile of its own, named after it, starting as a copy of the one in use now.",
        disabled = function() return current == SD:CharKey() end,
        onClick = function()
            local name = SD:CharKey()
            if current == name then return end
            SD:SetProfile(name)
            SD:Print("This character now has its own profile, " .. name .. ".")
        end,
    }); y = y - h

    _, h = W:SectionHeader(parent, "Copy and Delete", y); y = y - h
    local others, otherOrder = values(current)
    if #otherOrder == 0 then
        _, h = W:Note(parent, "There is only one profile so far. Make another with New profile, or log in on a character that had its own settings before profiles.", y); y = y - h
    else
        _, h = W:DualRow(parent, y, {
            type = "dropdown", text = "Copy settings from", values = others, order = otherOrder,
            tooltip = "Replace every setting of " .. current .. " with another profile's.",
            getValue = function() return nil end,
            setValue = function(v)
                Style.Confirm("ShadyDealer", ("Replace every setting of %s with %s's? This can't be undone."):format(current, v), "Copy", function()
                    SD:CopyProfile(v)
                    SD:Print(("Copied %s's settings into %s."):format(v, current))
                end)
            end,
        }, {
            type = "dropdown", text = "Delete a profile", values = others, order = otherOrder,
            tooltip = "Characters that used it go back to Default. The profile you use now can't be deleted.",
            getValue = function() return nil end,
            setValue = function(v)
                local msg = v == SD.DEFAULT_PROFILE
                    and "Reset the Default profile to the starting settings? Characters on it keep using it."
                    or ("Delete the profile %s? Characters that used it go back to Default."):format(v)
                Style.Confirm("ShadyDealer", msg, "Delete", function() SD:DeleteProfile(v) end)
            end,
        }); y = y - h
    end
    _, h = W:WideButton(parent, "Reset the " .. current .. " profile", y, function()
        Style.Confirm("ShadyDealer", ("Put every setting of %s back to its default? Every character on it changes."):format(current), "Reset", function() SD:ResetSettings() end)
    end); y = y - h
    return y
end

local function BuildPage(moduleKey, pageName, W, parent, yOffset)
    local fn = Build[moduleKey .. ":" .. pageName]
    if not fn then return 0 end
    local y = fn(W, parent, yOffset)
    return math.abs(y)
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local win

local function CreateWindow()
    local W = Style.Widgets
    win = CreateFrame("Frame", "ShadyDealerOptions", UIParent)
    win:SetSize(760, 480)
    local pos = SD.db.window
    if pos then win:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y) else win:SetPoint("CENTER") end
    win:SetFrameStrata("DIALOG")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:SetClampedToScreen(true)
    Style.Panel(win, 0.97)
    Style.EscapeClose(win)

    -- Sidebar
    local side = CreateFrame("Frame", nil, win)
    side:SetPoint("TOPLEFT"); side:SetPoint("BOTTOMLEFT")
    side:SetWidth(150)
    local sbg = side:CreateTexture(nil, "BACKGROUND", nil, 1)
    sbg:SetAllPoints(); sbg:SetColorTexture(0, 0, 0, 0.25)
    local sline = side:CreateTexture(nil, "ARTWORK")
    sline:SetColorTexture(1, 1, 1, 0.05); sline:SetWidth(1)
    sline:SetPoint("TOPRIGHT"); sline:SetPoint("BOTTOMRIGHT")

    local brand = Style.Text(side, 16)
    brand:SetPoint("TOPLEFT", 16, -16)
    brand:SetText("ShadyDealer")
    Style.OnAccent(function(r, g, b) brand:SetTextColor(r, g, b) end)
    local ver = Style.Text(side, 10)
    ver:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 0, -3)
    ver:SetText("v" .. SD.version)
    ver:SetTextColor(1, 1, 1, Style.TEXT_DIM)

    -- Header
    local title = Style.Text(win, 17)
    title:SetPoint("TOPLEFT", side, "TOPRIGHT", Style.CONTENT_PAD, -14)
    local desc = Style.Text(win, 11)
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    desc:SetPoint("RIGHT", win, "RIGHT", -40, 0)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(false)
    desc:SetTextColor(1, 1, 1, Style.TEXT_DIM)

    local close = CreateFrame("Button", nil, win)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -8, -8)
    local x = Style.Text(close, 15)
    x:SetPoint("CENTER"); x:SetText("x"); x:SetTextColor(1, 1, 1, 0.6)
    close:SetScript("OnClick", function() win:Hide() end)
    close:SetScript("OnEnter", function() x:SetTextColor(1, 1, 1, 1) end)
    close:SetScript("OnLeave", function() x:SetTextColor(1, 1, 1, 0.6) end)

    -- drag by the header
    local drag = CreateFrame("Frame", nil, win)
    drag:SetPoint("TOPLEFT", side, "TOPRIGHT"); drag:SetPoint("TOPRIGHT", close, "TOPLEFT")
    drag:SetHeight(48)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() win:StartMoving() end)
    drag:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        local point, _, relPoint, px, py = win:GetPoint(1)
        SD.db.window = { point = point, relPoint = relPoint, x = px, y = py }
    end)

    local tabBar = CreateFrame("Frame", nil, win)
    tabBar:SetPoint("TOPLEFT", side, "TOPRIGHT", Style.CONTENT_PAD, -54)
    tabBar:SetPoint("RIGHT", win, "RIGHT", -Style.CONTENT_PAD, 0)
    tabBar:SetHeight(24)
    local tabLine = tabBar:CreateTexture(nil, "ARTWORK")
    tabLine:SetColorTexture(1, 1, 1, 0.06); tabLine:SetHeight(1)
    tabLine:SetPoint("BOTTOMLEFT"); tabLine:SetPoint("BOTTOMRIGHT")

    -- Content
    local scroll = CreateFrame("ScrollFrame", nil, win, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", side, "TOPRIGHT", 0, -80)
    scroll:SetPoint("BOTTOMRIGHT", -22, 8)
    if scroll.ScrollBar and scroll.ScrollBar.SetAlpha then scroll.ScrollBar:SetAlpha(0.5) end

    local rows, tabs = {}, {}
    win.module, win.page = MODULES[1], MODULES[1].pages[1]

    local function Paint()
        local r, g, b = Style.Accent()
        for _, row in ipairs(rows) do
            local on = row.module == win.module
            row.bar:SetColorTexture(r, g, b, on and 1 or 0)
            row.hl:SetColorTexture(1, 1, 1, on and 0.04 or 0)
            row.text:SetTextColor(1, 1, 1, on and 1 or Style.TEXT_DIM)
        end
        for _, t in ipairs(tabs) do
            local on = t.page == win.page
            t.text:SetTextColor(1, 1, 1, on and 1 or Style.TEXT_DIM)
            t.line:SetColorTexture(r, g, b, on and 1 or 0)
        end
    end

    local content
    function win:Render(keepScroll)
        local m = win.module
        local scrollAt = keepScroll and scroll:GetVerticalScroll() or 0
        title:SetText(m.title)
        desc:SetText(m.description)
        for _, t in ipairs(tabs) do t:Hide() end
        local prev
        for i, page in ipairs(m.pages) do
            local t = tabs[i]
            if not t then
                t = CreateFrame("Button", nil, tabBar)
                t:SetHeight(24)
                t.text = Style.Text(t, 12); t.text:SetPoint("CENTER", 0, 1)
                t.line = t:CreateTexture(nil, "OVERLAY"); t.line:SetHeight(2)
                t.line:SetPoint("BOTTOMLEFT"); t.line:SetPoint("BOTTOMRIGHT")
                t:SetScript("OnClick", function(self) win.page = self.page; win:Render() end)
                tabs[i] = t
            end
            t.page = page
            t.text:SetText(page)
            t:SetWidth(t.text:GetStringWidth() + 18)
            t:ClearAllPoints()
            if prev then t:SetPoint("LEFT", prev, "RIGHT", 2, 0) else t:SetPoint("LEFT", 0, 0) end
            t:Show()
            prev = t
        end
        if content then content:Hide(); content:SetParent(nil) end
        content = CreateFrame("Frame", nil, scroll)
        content:SetWidth(scroll:GetWidth() > 0 and scroll:GetWidth() or 588)
        content:SetHeight(10)
        scroll:SetScrollChild(content)
        local height = BuildPage(m.key, win.page, W, content, -2)
        content:SetHeight(height + 12)
        scroll:SetVerticalScroll(math.min(scrollAt, math.max(0, height + 12 - scroll:GetHeight())))
        Paint()
    end

    local y = -56
    for _, m in ipairs(MODULES) do
        local row = CreateFrame("Button", nil, side)
        row:SetPoint("TOPLEFT", 0, y); row:SetPoint("RIGHT", side, "RIGHT", -1, 0)
        row:SetHeight(26)
        row.module = m
        row.hl = row:CreateTexture(nil, "BACKGROUND", nil, 2); row.hl:SetAllPoints()
        row.bar = row:CreateTexture(nil, "ARTWORK"); row.bar:SetWidth(2)
        row.bar:SetPoint("TOPLEFT"); row.bar:SetPoint("BOTTOMLEFT")
        row.text = Style.Text(row, 12); row.text:SetPoint("LEFT", 16, 0); row.text:SetText(m.title)
        row:SetScript("OnClick", function(self)
            win.module, win.page = self.module, self.module.pages[1]
            win:Render()
        end)
        rows[#rows + 1] = row
        y = y - 26
    end
    Style.OnAccent(function() if win:IsShown() then Paint() end end)
    win:SetScript("OnShow", function() Style.RepaintAccent(); win:Render() end)
    win:Hide()
end

-- Redraw the open page when bags or settings change: a moment later, and
-- never while a mouse button is held (a slider being dragged would vanish).
local redrawQueued = false
local function Redraw()
    if not (win and win:IsShown()) then redrawQueued = false return end
    -- also wait while you're typing in a number box, so the redraw doesn't eat it
    if (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) or Style.typing then
        C_Timer.After(0.3, Redraw)
        return
    end
    redrawQueued = false
    win:Render(true)
end

local function RefreshWindow(why)
    if why == "position" and win then   -- another profile: the window moves to its place
        local pos = SD.db.window
        win:ClearAllPoints()
        if pos then win:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y) else win:SetPoint("CENTER") end
    end
    if why == "position" or not (win and win:IsShown()) then return end
    -- every 10 s only the vendor page changes (you moved)
    if why == "tick" and win.module.key ~= "Vendors" then return end
    if not redrawQueued then
        redrawQueued = true
        C_Timer.After(0.3, Redraw)
    end
end

-------------------------------------------------------------------------------
function SD:RegisterOptions()
    SD:OnChange(RefreshWindow)
    -- The game's Options > AddOns list gets an entry with a button to the window.
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local stub = CreateFrame("Frame")
        local open = Style.Text(stub, 14)
        open:SetPoint("TOPLEFT", 20, -20)
        open:SetText("ShadyDealer has its own window. Open it here, or type /shady or /sd.")
        local btn = CreateFrame("Button", nil, stub)
        btn:SetSize(220, 32)
        btn:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -14)
        Style.Button(btn, "Open ShadyDealer", 13, function()
            if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
            SD:OpenOptions()
        end)
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, stub, "ShadyDealer")
        if ok and cat then Settings.RegisterAddOnCategory(cat) end
    end
end

function SD:OpenOptions(moduleKey, pageName)
    if InCombatLockdown() then self:Print("The menu opens after combat.") return end
    if not win then CreateWindow() end
    -- /shady with the window open closes it
    if not moduleKey and win:IsShown() then win:Hide() return end
    if moduleKey then
        for _, m in ipairs(MODULES) do
            if m.key == moduleKey then win.module = m; win.page = pageName or m.pages[1] end
        end
    end
    if win:IsShown() then win:Render() else win:Show() end
end

-- Mark the nearest vendor for one item (Stock page and tracker bar).
function SD:WaypointForItem(itemID)
    local v = self:FindVendors({ itemID })[1]
    if v then self:SetWaypoint(v) else self:Print("No vendor of your faction sells " .. self:ItemName(itemID) .. ".") end
end
