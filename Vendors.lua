-- ShadyDealer: find the nearest vendor that sells what you need and mark it on the map.
local _, SD = ...

local worldCache = {}

-- World position of a map point (x, y in 0-100). Returns continentID, wx, wy.
local function WorldPos(mapID, x, y)
    local key = mapID * 1e6 + math.floor(x * 10) * 1e3 + math.floor(y * 10)
    local c = worldCache[key]
    if c == nil then
        local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x / 100, y / 100))
        c = (ok and cont and pos) and { cont, pos.x, pos.y } or false
        worldCache[key] = c
    end
    if c then return c[1], c[2], c[3] end
end

function SD:PlayerWorldPos()
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return end
    local p = C_Map.GetPlayerMapPosition(map, "player")
    if not p then return end
    local ok, cont, wp = pcall(C_Map.GetWorldPosFromMapPos, map, p)
    if ok and cont and wp then return cont, wp.x, wp.y, map end
end

local function MyFaction()
    local f = UnitFactionGroup("player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or "?"
end

function SD:ZoneName(mapID)
    local info = C_Map.GetMapInfo(mapID)
    return info and info.name or ("map " .. mapID)
end

local DIRS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }

-- World x points north and world y points west.
local function Direction(px, py, vx, vy)
    local north, east = vx - px, py - vy
    local angle = math.deg(math.atan2(east, north)) % 360
    return DIRS[math.floor((angle + 22.5) / 45) % 8 + 1]
end

-- An NPC of your faction with its nearest spawn point:
-- { npc, name, title, map, x, y, dist (yards or nil), dir }, or nil.
local function Locate(npc, mine, pc, px, py)
    local v = SD.VENDORS[npc]
    if not (v and (v[3] == "AH" or v[3] == mine)) then return nil end
    local best
    for i = 4, #v do
        local s = v[i]
        local cont, wx, wy = WorldPos(s[1], s[2], s[3])
        local d = (pc and cont == pc) and math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2) or nil
        if not best or (d and (not best.dist or d < best.dist)) then
            best = { map = s[1], x = s[2], y = s[3], dist = d, dir = d and Direction(px, py, wx, wy) or nil }
        end
    end
    if not best then return nil end
    best.npc, best.name, best.title = npc, v[1], v[2]
    return best
end

local function Nearer(a, b)
    if a.dist and b.dist then return a.dist < b.dist end
    if a.dist or b.dist then return a.dist ~= nil end
    return a.name < b.name
end

-- The nearest of a list of NPCs (e.g. SD.AUCTIONEERS), or nil.
function SD:NearestNPC(npcs)
    local mine = MyFaction()
    local pc, px, py = self:PlayerWorldPos()
    local best
    for _, npc in ipairs(npcs or {}) do
        local e = Locate(npc, mine, pc, px, py)
        if e and (not best or Nearer(e, best)) then best = e end
    end
    return best
end

-- Every vendor of your faction that sells at least one of itemIDs, nearest first.
-- Entry: { npc, name, title, map, x, y, dist (yards or nil), dir, sells = { [itemID] = true }, count }
function SD:FindVendors(itemIDs)
    local mine = MyFaction()
    local pc, px, py = self:PlayerWorldPos()
    local found = {}
    for _, itemID in ipairs(itemIDs) do
        for _, npc in ipairs(self.ITEM_VENDORS[itemID] or {}) do
            local e = found[npc]
            if e == nil then
                e = Locate(npc, mine, pc, px, py) or false
                if e then e.sells, e.count = {}, 0 end
                found[npc] = e
            end
            if e and not e.sells[itemID] then
                e.sells[itemID] = true
                e.count = e.count + 1
            end
        end
    end
    local list = {}
    for _, e in pairs(found) do if e then list[#list + 1] = e end end
    table.sort(list, Nearer)
    return list
end

-- The stop to make for a shopping list: the nearest vendor among those that
-- sell the most of what you need. Also returns the items no vendor sells.
function SD:BestStop(list)
    local items, unsold = {}, {}
    for itemID in pairs(list) do
        if self.ITEM_VENDORS[itemID] and #self.ITEM_VENDORS[itemID] > 0 then
            items[#items + 1] = itemID
        else
            unsold[#unsold + 1] = itemID
        end
    end
    if #items == 0 then return nil, items, unsold end
    local vendors = self:FindVendors(items)
    local best
    for _, v in ipairs(vendors) do
        if v.dist and (not best or v.count > best.count) then best = v end
        if best and best.count == #items then break end
    end
    return best or vendors[1], items, unsold
end

function SD:DescribeVendor(v)
    local where = ("%s %.0f, %.0f"):format(self:ZoneName(v.map), v.x, v.y)
    local away = v.dist and (" - %d yd %s"):format(v.dist, v.dir) or ""
    local title = v.title ~= "" and (" <" .. v.title .. ">") or ""
    return v.name .. title, where .. away
end

-- Mark v on the map (and TomTom). quiet: no arrow window and no chat line
-- (the step-by-step guide has its own arrow).
function SD:SetWaypoint(v, quiet)
    local name, where = self:DescribeVendor(v)
    -- Shortest Path Forever, when installed, works out the fastest way and marks it itself
    local placed = self.StartRoute and self:StartRoute(v)
    if placed then
        if quiet then return true end
        self:ShowArrow(v)
        self:Print(("Go to %s, %s (fastest way from Shortest Path Forever)"):format(name, where))
        return
    end
    if self.db.useTomTom and TomTom and TomTom.AddWaypoint then
        placed = pcall(TomTom.AddWaypoint, TomTom, v.map, v.x / 100, v.y / 100,
            { title = "ShadyDealer: " .. v.name, persistent = false, minimap = true, world = true })
    end
    if C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(v.map) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(v.map, v.x / 100, v.y / 100))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        placed = true
    end
    if quiet then return placed end
    self:ShowArrow(v)
    local link = C_Map.GetUserWaypointHyperlink and C_Map.GetUserWaypointHyperlink()
    self:Print(("Go to %s, %s %s"):format(name, where, link or ""))
    if not placed then self:Print("Open your map to find that spot.") end
end

-- /shady vendor and the tracker bar's cart button.
function SD:GoToBestVendor()
    local list = self:ShoppingList()
    if not next(list) then
        -- Nothing needed: still point at the nearest Flash Powder seller.
        list = { [5140] = 1 }
        self:Print("Your supplies are stocked. Here is the nearest Flash Powder seller.")
    end
    local best, items, unsold = self:BestStop(list)
    for _, itemID in ipairs(unsold) do
        self:Print(("No vendor sells %s: gather it or check the Auction House."):format(self:ItemName(itemID)))
    end
    if not best then return end
    local sells = {}
    for _, itemID in ipairs(items) do
        if best.sells[itemID] then sells[#sells + 1] = list[itemID] .. " " .. self:ItemName(itemID) end
    end
    self:Print("Buy there: " .. table.concat(sells, ", ") .. ".")
    if best.count < #items then self:Print("That vendor doesn't sell everything; open /shady to see the rest.") end
    self:SetWaypoint(best)
end
