-- ShadyDealer: the fastest way there, from Shortest Path Forever when it's installed.
-- ShadyDealer hands the vendor to Shortest Path Forever (its public API), hides
-- Shortest Path's own arrow, and points its own arrow at the next bend of that
-- route (flight master, zeppelin, portal...) with the step's words, e.g. "Fly to
-- Crossroads". Without Shortest Path Forever, the arrow points straight at the vendor.
local _, SD = ...

local OWNER = "ShadyDealer"
local routing   -- the vendor Shortest Path Forever is routing us to

-- Shortest Path Forever's API, when it's installed and the setting is on.
function SD:RouteAPI()
    if self.db.useShortestPath == false then return nil end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ShortestPathForever")
    local api = loaded and type(ShortestPathForever) == "table" and ShortestPathForever.API
    if type(api) == "table" and type(api.Navigate) == "function" then return api end
end

function SD:HasShortestPath()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ShortestPathForever") or false
end

-- Ask Shortest Path Forever for the way to vendor v. True when it took it.
-- (It refuses during combat: the arrow then points straight at the vendor.)
function SD:StartRoute(v)
    local api = self:RouteAPI()
    if not (api and v and v.map and v.x) then return false end
    local ok, accepted = pcall(api.Navigate, OWNER, v.map, v.x / 100, v.y / 100, v.name, "vendor")
    if ok and accepted then
        routing = v
        if api.SetArrowShown then pcall(api.SetArrowShown, OWNER, false) end -- we draw the arrow
        self:WarnFlightSync(v)
        return true
    end
    return false
end

function SD:StopRoute()
    if not routing then return end
    routing = nil
    local api = type(ShortestPathForever) == "table" and ShortestPathForever.API
    if type(api) == "table" then
        if api.Cancel then pcall(api.Cancel, OWNER) end
        if api.SetArrowShown then pcall(api.SetArrowShown, OWNER, true) end
    end
end

function SD:Routing() return routing end

-- Where the arrow should point now, while Shortest Path Forever routes us:
-- the next bend (a target from MakeTarget), the step's words, and the seconds left.
-- nil when it isn't routing us (not installed, refused, ended or replaced by another route).
function SD:RouteGuide()
    if not routing then return nil end
    local api = self:RouteAPI()
    if not api then routing = nil return nil end
    local okStop, stop = pcall(api.CurrentStop, OWNER)
    if not okStop or not stop then
        -- it finished, or another addon or the player picked a new destination
        routing = nil
        if api.SetArrowShown then pcall(api.SetArrowShown, OWNER, true) end
        return nil
    end
    local step, seconds
    local okJ, journey = pcall(api.Journey)
    if okJ and type(journey) == "table" and journey.owner == OWNER then
        local leg = journey.legs and journey.legs[1]
        step = leg and leg.text
        seconds = journey.secondsLeft
    end
    local okG, guide = pcall(api.Guidance)
    local bend
    if okG and type(guide) == "table" and guide.owner == OWNER and type(guide.point) == "table" then
        local p = guide.point
        bend = self:MakeTarget({ name = routing.name, title = routing.title, map = p.map, x = p.x * 100, y = p.y * 100 })
    end
    return bend, step, seconds
end

function SD:TimeText(seconds)
    if not seconds or seconds <= 0 then return nil end
    if seconds < 60 then return ("%ds"):format(seconds) end
    return ("~%d min"):format(math.floor(seconds / 60 + 0.5))
end

-- How an arrow points at `final` (a MakeTarget place), following the route when there
-- is one. Returns state ("ok"|"here"|"other"|"nopos"), the distance text, the rotation,
-- and the step's words (nil without a route).
function SD:Aim(final)
    local state, dist, rotation = self:ReadWay(final)
    if state == "here" then return "here", "You're here", 0 end
    -- only the place the route goes to follows the route (the guide can look ahead at other steps)
    local bend, step, seconds
    if routing and routing.name == final.name and routing.map == final.map then
        bend, step, seconds = self:RouteGuide()
    end
    if bend then
        local s, d, r = self:ReadWay(bend)
        if s == "ok" or s == "here" then
            -- at a bend: Shortest Path moves on to the next one in a moment
            return "ok", self:TimeText(seconds) or self:DistanceText(d or 0), s == "ok" and r or 0, step
        end
    end
    if state == "ok" then return "ok", self:DistanceText(dist), rotation, step end
    return state, state == "other" and "Other continent" or "No position", 0, step
end

-- The route's legs ("Walk to ...", "Fly to ...") while it takes us to place v, from the leg under way on.
function SD:RouteLegs(v)
    if not (routing and v and routing.name == v.name and routing.map == v.map) then return nil end
    local api = self:RouteAPI()
    if not (api and api.Journey) then return nil end
    local ok, journey = pcall(api.Journey)
    if ok and type(journey) == "table" and journey.owner == OWNER and type(journey.legs) == "table" and #journey.legs > 0 then
        return journey.legs
    end
end

-------------------------------------------------------------------------------
-- Flight points Shortest Path Forever hasn't learned: it can't plan flights there
-- until you open a flight master's map on that continent once.
-------------------------------------------------------------------------------
local CONTINENT_NAMES = { [0] = "Eastern Kingdoms", [1] = "Kalimdor" }
local CONTINENT_UIMAPS = { [0] = 1415, [1] = 1414 }
local warned = {}

local function ContinentName(c)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(CONTINENT_UIMAPS[c])
    return info and info.name and info.name ~= "" and info.name or CONTINENT_NAMES[c]
end

-- Continents (0 or 1) among `conts` with no flight point synced in Shortest Path Forever.
function SD:UnsyncedFlightContinents(conts)
    local out = {}
    if not self:RouteAPI() then return out end
    local db = ShortestPathForeverCharDB
    local known = type(db) == "table" and type(db.taxi) == "table" and db.taxi or {}
    local count = {}
    for id in pairs(known) do
        local c = self.TAXI_CONTINENT and self.TAXI_CONTINENT[id]
        if c then count[c] = (count[c] or 0) + 1 end
    end
    local seen = {}
    for _, c in ipairs(conts) do
        if CONTINENT_NAMES[c] and not seen[c] and not count[c] then
            seen[c] = true
            out[#out + 1] = c
        end
    end
    return out
end

-- A warning line for a trip to place v, or nil: names the continents to sync.
-- Second value: a short form for the step list.
function SD:FlightSyncWarning(v)
    if not v then return nil end
    local t = self:MakeTarget(v)
    local pc = self:PlayerWorldPos()
    local missing = self:UnsyncedFlightContinents({ pc, t.cont })
    if #missing == 0 then return nil end
    local names = {}
    for i, c in ipairs(missing) do names[i] = ContinentName(c) end
    local where = table.concat(names, " or ")
    return ("No flight points synced in %s: open any flight master's map there once so the route can use flights.")
        :format(where), ("Sync flights: open a flight master's map in %s"):format(where)
end

-- Said once per continent each session, when a route starts.
function SD:WarnFlightSync(v)
    local line = self:FlightSyncWarning(v)
    if not line or warned[line] then return end
    warned[line] = true
    self:Print(line)
end
