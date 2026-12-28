-------------------------------------------------------------------------------
-- F-117A NightHawk - RWR export bridge
--
-- The F-117A flies with the Su-25T avionics, whose warning receiver is only
-- readable from DCS's Export environment (LoGetTWSInfo). This script forwards
-- the threats it hears into the cockpit as commands, where
-- Cockpit/Scripts/RWR/rwr.lua draws them on the TEWS screen.
-- It only sends anything while you are flying the F-117A.
--
-- INSTALL: add this line at the end of  Saved Games\DCS\Scripts\Export.lua
--   pcall(function() local lfs=require('lfs'); dofile(lfs.writedir()..'Mods/aircraft/F-117A NightHawk/Scripts/F-117A_RWR_Export.lua'); end)
-------------------------------------------------------------------------------
local lfs = require('lfs')
local MOD = lfs.writedir() .. "Mods/aircraft/F-117A NightHawk/"

-- same numbers as Cockpit/Scripts/RWR/rwr_defs.lua
local BASE   = 11000
local SLOTS  = 8
local PERIOD = 0.1		-- seconds between updates

pcall(dofile, MOD .. "Cockpit/Scripts/RWR/rwr_labels.lua")	-- rwr_label_index()
pcall(dofile, MOD .. "Cockpit/Scripts/STORES/stores_defs.lua")	-- STORES page (loaded weapons)

-- loaded weapons for the STORES page (LoGetPayloadInfo)

-- The weapon labels use a private copy of stores_defs.lua (2026-11-22: a GBU-38 showed as BOMB).
-- The B-1B export script, loaded after this one by Export.lua, defines the same globals
-- (stores_label_number, STORES_LABELS) from its own list, which has no F117_GBU38, and replaced ours.
local SD = setmetatable({}, {__index = _G})
do
	local f = loadfile(MOD .. "Cockpit/Scripts/STORES/stores_defs.lua")
	if f then setfenv(f, SD); pcall(f) end
end

local function send_stores()
	local stores_label_number, STORES_EXP_BASE, STORES_MAX = SD.stores_label_number, SD.STORES_EXP_BASE, SD.STORES_MAX
	if not (LoGetPayloadInfo and stores_label_number and STORES_EXP_BASE) then return end
	local ok, info = pcall(LoGetPayloadInfo)
	if not ok or type(info) ~= "table" or type(info.Stations) ~= "table" then return end
	local n = 0
	for i = 1, STORES_MAX do
		local st = info.Stations[i]
		if type(st) == "table" then
			n = i
			local level2 = type(st.weapon) == "table" and st.weapon.level2 or nil
			local label = stores_label_number(st.CLSID, level2)
			LoSetCommand(STORES_EXP_BASE + 10 * i + 1, label)
			LoSetCommand(STORES_EXP_BASE + 10 * i + 2, tonumber(st.count) or 0)
		end
	end
	LoSetCommand(STORES_EXP_BASE + 1, tonumber(info.CurrentStation) or 0)
	LoSetCommand(STORES_EXP_BASE, n)     -- last: "this update is complete"
end

local NAVSTATE = {sub = 0}      -- the navigation submode the avionics are in (send_nav), for send_navname

-- route for the MFD NAV page (LoGetRoute): bearing and distance to each waypoint
local function send_nav(me)
	if not (LoGetRoute and NAV_EXP_BASE) then return end
	local pos = me and me.Position
	if type(pos) ~= "table" then return end
	local ok, r = pcall(LoGetRoute)
	if not ok or type(r) ~= "table" then return end
	local n = 0
	if type(r.route) == "table" then
		for _, wp in ipairs(r.route) do
			if n >= NAV_MAX then break end
			local p = type(wp) == "table" and wp.world_point
			if type(p) == "table" then
				n = n + 1
				local dx, dz = (p.x or 0) - (pos.x or 0), (p.z or 0) - (pos.z or 0)
				local brg = math.deg(math.atan2(dz, dx)) % 360
				local nm  = math.sqrt(dx * dx + dz * dz) / 1852
				LoSetCommand(NAV_EXP_BASE + 10 * n + 1, tonumber(wp.this_point_num) or n)
				LoSetCommand(NAV_EXP_BASE + 10 * n + 2, brg)
				LoSetCommand(NAV_EXP_BASE + 10 * n + 3, nm * 10)
				local h = tonumber(me.Heading) or 0
				LoSetCommand(NAV_EXP_BASE + 10 * n + 4, -dx * math.sin(h) + dz * math.cos(h))
				LoSetCommand(NAV_EXP_BASE + 10 * n + 5, dx * math.cos(h) + dz * math.sin(h))
			end
		end
	end
	-- the avionics' navigation mode (LoGetNavigationInfo): master NAV / BVR / CAC / LNG / A2G and, in NAV, the
	-- submode ROUTE (waypoints), ARRIVAL (enroute to a runway), LANDING (the runway). NAV_EXP_BASE + 2 / + 3.
	if LoGetNavigationInfo then
		local okn, ni = pcall(LoGetNavigationInfo)
		if okn and type(ni) == "table" and type(ni.SystemMode) == "table" then
			local M  = {NAV = 1, BVR = 2, CAC = 3, LNG = 4, A2G = 5, OFF = 0}
			local SB = {ROUTE = 1, ARRIVAL = 2, LANDING = 3, OFF = 0}
			LoSetCommand(NAV_EXP_BASE + 2, M[tostring(ni.SystemMode.master)] or 9)
			LoSetCommand(NAV_EXP_BASE + 3, SB[tostring(ni.SystemMode.submode)] or 9)
			NAVSTATE.sub = (ni.SystemMode.master == "NAV") and (SB[tostring(ni.SystemMode.submode)] or 0) or 0
		end
	end
	local cur = type(r.goto_point) == "table" and tonumber(r.goto_point.this_point_num) or 0
	LoSetCommand(NAV_EXP_BASE + 1, cur)
	LoSetCommand(NAV_EXP_BASE, n)
end

-- MAP page: runways (centre and direction) of the current map, collected once.
-- Sources, in order: the terrain's runway list; the airfield reference point (no
-- direction); the sim's airdrome objects.
local map_rwys, map_retry_t, map_next_t = nil, 0, 0
local function build_runways()
	local list = {}
	local ok, terrain = pcall(require, 'terrain')
	if ok and type(terrain) == "table" and terrain.GetTerrainConfig then
		local ok2, ads = pcall(terrain.GetTerrainConfig, "Airdromes")
		if ok2 and type(ads) == "table" then
			for id, ad in pairs(ads) do
				if type(ad) == "table" then
					local got = false
					local first = #list + 1
					local label = ""
					local fullname = (type(ad.names) == "table" and ad.names.en) or ad.display_name or ad.id
					if map_airfield_label then
						local nm = (type(ad.names) == "table" and ad.names.en) or ad.display_name or ad.id
						local okl, l = pcall(map_airfield_label, ad.code, nm)
						if okl and type(l) == "string" then label = l end
					end
					if ad.roadnet and terrain.getRunwayList then
						local ok3, rw = pcall(terrain.getRunwayList, ad.roadnet)
						if ok3 and type(rw) == "table" then
							for _, r in pairs(rw) do
								if type(r) == "table" and r.edge1x and r.edge1y and r.edge2x and r.edge2y then
									list[#list + 1] = {x = (r.edge1x + r.edge2x) / 2, z = (r.edge1y + r.edge2y) / 2,
									                   brg = math.atan2(r.edge2y - r.edge1y, r.edge2x - r.edge1x)}
									got = true
								end
							end
						end
					end
					if not got and type(ad.reference_point) == "table" and ad.reference_point.x then
						list[#list + 1] = {x = ad.reference_point.x, z = ad.reference_point.y or 0}
					end
					-- label and airfield of every entry just added (the label is drawn once per airfield)
					for k = first, #list do list[k].name, list[k].af, list[k].full = label, id, fullname end
				end
			end
		end
	end
	if #list == 0 and LoGetWorldObjects then
		local ok3, objs = pcall(LoGetWorldObjects, "airdromes")
		if ok3 and type(objs) == "table" then
			for _, o in pairs(objs) do
				local p = type(o) == "table" and o.Position
				if type(p) ~= "table" and type(o) == "table" and type(o.LatLongAlt) == "table"
				   and LoGeoCoordinatesToLoCoordinates then
					local ok4, q = pcall(LoGeoCoordinatesToLoCoordinates, o.LatLongAlt.Long, o.LatLongAlt.Lat)
					if ok4 then p = q end
				end
				if type(p) == "table" and p.x and p.z then
					local label = ""
					if map_airfield_label and type(o.Name) == "string" then
						local okl, l = pcall(map_airfield_label, nil, o.Name)
						if okl and type(l) == "string" then label = l end
					end
					list[#list + 1] = {x = p.x, z = p.z, brg = tonumber(o.Heading), name = label, full = o.Name}
				end
			end
		end
	end
	return list
end

-- metres to the right of / ahead of the nose for a world point
local function nose_frame(me, x, z)
	local h = tonumber(me.Heading) or 0
	local dx, dz = x - (me.Position.x or 0), z - (me.Position.z or 0)
	return -dx * math.sin(h) + dz * math.cos(h), dx * math.cos(h) + dz * math.sin(h)
end

local function send_map(me, t)
	if not MAP_EXP_BASE or type(me.Position) ~= "table" or t < map_next_t then return end
	map_next_t = t + 0.3
	if (map_rwys == nil or #map_rwys == 0) and t >= map_retry_t then
		map_retry_t = t + 10
		local ok, list = pcall(build_runways)
		map_rwys = ok and list or {}
	end
	local near = {}
	for _, r in ipairs(map_rwys or {}) do
		local right, ahead = nose_frame(me, r.x, r.z)
		near[#near + 1] = {d = right * right + ahead * ahead, right = right, ahead = ahead, brg = r.brg,
		                   name = r.name, af = r.af}
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	local n = math.min(#near, MAP_RWY_MAX)
	local labelled = {}
	for i = 1, n do
		local r = near[i]
		-- airfield label: only on the nearest runway of each airfield
		local label = r.name or ""
		if r.af ~= nil then
			if labelled[r.af] then label = "" end
			labelled[r.af] = true
		end
		for k = 1, (MAP_NAME_LEN or 0) do
			local ch = label:sub(k, k)
			LoSetCommand(MAP_EXP_BASE + 10 * i + 3 + k, ch ~= "" and MAP_NAME_CHARS:find(ch, 1, true) or 0)
		end
		LoSetCommand(MAP_EXP_BASE + 10 * i + 1, r.right)
		LoSetCommand(MAP_EXP_BASE + 10 * i + 2, r.ahead)
		LoSetCommand(MAP_EXP_BASE + 10 * i + 3, r.brg and (r.brg - (tonumber(me.Heading) or 0)) or MAP_NO_DIRECTION)
	end
	LoSetCommand(MAP_EXP_BASE, n)
end

-- NAV page: the runway / airfield the navigation heads for in ARRIVAL and LANDING (NAV_EXP_BASE + 4..9: up to 6
-- letters of its name, positions in MAP_NAME_CHARS, 0 = blank): the airfield nearest to the point being flown to
local function send_navname(me)
	if not NAV_EXP_BASE or not MAP_NAME_CHARS then return end
	local name = ""
	if (NAVSTATE.sub == 2 or NAVSTATE.sub == 3) and LoGetRoute then
		if not map_rwys or #map_rwys == 0 then
		else
			local ok, r = pcall(LoGetRoute)
			if ok and type(r) == "table" then
				-- candidate points: the point flown to when it is a landing point (or in LANDING), the landing point of
				-- the route, the last point of the route, then the point flown to
				local cands = {}
				local g = type(r.goto_point) == "table" and r.goto_point or nil
				local lastp, landp = nil, nil
				if type(r.route) == "table" then
					for _, wp in ipairs(r.route) do
						if type(wp) == "table" and type(wp.world_point) == "table" then
							lastp = wp
							if tostring(wp.point_action) == "LANDING" then landp = wp end
						end
					end
				end
				if g and type(g.world_point) == "table" and (NAVSTATE.sub == 3 or tostring(g.point_action) == "LANDING") then cands[#cands + 1] = {"goto", g} end
				if landp then cands[#cands + 1] = {"landing point", landp} end
				if lastp then cands[#cands + 1] = {"last point", lastp} end
				if g and type(g.world_point) == "table" then cands[#cands + 1] = {"goto point", g} end
				for _, c in ipairs(cands) do
					local p = c[2].world_point
					if p.x and p.z then
						local best, bd = nil, 1e12
						for _, e in ipairs(map_rwys) do
							local d = (e.x - p.x) ^ 2 + (e.z - p.z) ^ 2
							if d < bd then best, bd = e, d end
						end
						if best and bd < 15000 * 15000 then
							name = ((tostring(best.full or best.name or "")):upper():gsub("[^A-Z0-9]", ""))
							break
						end
					end
				end
			end
		end
	end
	-- 12 letters, two in each number (first * 40 + second) in NAV_EXP_BASE + 4..9
	local function idx(k) local ch = name:sub(k, k) return ch ~= "" and MAP_NAME_CHARS:find(ch, 1, true) or 0 end
	for k = 1, 6 do
		LoSetCommand(NAV_EXP_BASE + 3 + k, idx(2 * k - 1) * 40 + idx(2 * k))
	end
end
-- ELINT pod direction for the autopilot's POD TRACK mode: bearing of the pod's target,
-- relative to the nose. The Su-25T avionics report the pod's target in the target list
-- (LoGetTargetInformation); the locked list is checked first in case another sensor
-- fills it. (Tested 2026-11-18: LoGetLockedTargetInformation stays empty with the pod
-- locked, and LoGetSightingSystemInfo's ScanZone angle never moves, so neither is used
-- alone.) Nothing -> 0, and the autopilot keeps the last bearing it had.
local function wrap_pi(a) return (a + math.pi) % (2 * math.pi) - math.pi end

-- bearing (rad, clockwise from the nose), distance (m) and elevation above the horizon (rad,
-- for the HUD pod reticle) of the first entry in a target list that has a position
local function first_target(me, list)
	if type(list) ~= "table" then return nil end
	for _, tg in pairs(list) do
		local p = type(tg) == "table" and type(tg.position) == "table" and tg.position.p
		if type(p) == "table" and p.x and p.z then
			local dx, dz = p.x - (me.Position.x or 0), p.z - (me.Position.z or 0)
			local dy = (p.y or 0) - (me.Position.y or 0)
			local d = math.sqrt(dx * dx + dz * dz)
			return wrap_pi(math.atan2(dz, dx) - (tonumber(me.Heading) or 0)), d, math.atan2(dy, math.max(d, 1))
		end
	end
	return nil
end

local function send_pod(me)
	if not POD_EXP_BASE or type(me and me.Position) ~= "table" then return end
	local rel, dist, el = nil, 0, 0
	if LoGetLockedTargetInformation then
		local ok, list = pcall(LoGetLockedTargetInformation)
		if ok then rel, dist, el = first_target(me, list) end
	end
	if not rel and LoGetTargetInformation then
		local ok, list = pcall(LoGetTargetInformation)
		if ok then rel, dist, el = first_target(me, list) end
	end
	if not rel then
		LoSetCommand(POD_EXP_BASE, 0)
		return
	end
	LoSetCommand(POD_EXP_BASE + 1, rel)
	LoSetCommand(POD_EXP_BASE + 2, dist or 0)
	LoSetCommand(POD_EXP_BASE + 3, el or 0)        -- elevation (HUD/hud.lua pod reticle)
	LoSetCommand(POD_EXP_BASE, 1)   -- last: "this update is complete"
end

-- Fantasmagoria pod on the HUD (ETS_EXP_BASE, stores_defs.lua): the radars the warning receiver
-- hears, located by their unit's position (LoGetObjectById), inside the pod's +-30 deg scan zone
local function send_ets(me, emitters)
	if not (ETS_EXP_BASE and LoGetObjectById) or type(me and me.Position) ~= "table" then return end
	local n, seen = 0, {}
	local lim = math.rad(ETS_SCAN_DEG or 30)
	for _, e in ipairs(emitters) do
		if n >= (ETS_MAX or 6) then break end
		if e.ID and not seen[e.ID] then
			seen[e.ID] = true
			local ok, o = pcall(LoGetObjectById, e.ID)
			local p = ok and type(o) == "table" and o.Position
			if type(p) == "table" and p.x and p.z then
				local dx, dz = p.x - me.Position.x, p.z - me.Position.z
				local dy = (p.y or 0) - (me.Position.y or 0)
				local d = math.sqrt(dx * dx + dz * dz)
				local brg = wrap_pi(math.atan2(dz, dx) - (tonumber(me.Heading) or 0))
				local el = math.atan2(dy, math.max(d, 1))
				if math.abs(brg) <= lim and math.abs(el - (tonumber(me.Pitch) or 0)) <= lim then
					n = n + 1
					local b = ETS_EXP_BASE + 10 * n
					LoSetCommand(b + 1, brg)
					LoSetCommand(b + 2, el)
					LoSetCommand(b + 3, ets_code_number and ets_code_number(o.Name) or 0)
					LoSetCommand(b + 4, d / 1000)
					LoSetCommand(b + 5, tonumber(e.ID) or 0)
				end
			end
		end
	end
	LoSetCommand(ETS_EXP_BASE, n)      -- last: "this update is complete"
end


-- terrain ahead for the radar altitude hold (RALT_EXP_BASE, stores_defs.lua)
local function send_terrain(me)
	if not (RALT_EXP_BASE and RALT_AHEAD_T and LoGetAltitude and LoGetVectorVelocity) then return end
	local p, v = me and me.Position, LoGetVectorVelocity()
	if type(p) ~= "table" or type(v) ~= "table" or not (p.x and p.y and p.z) then return end
	local n = 0
	for k, t in ipairs(RALT_AHEAD_T) do
		local ok, g = pcall(LoGetAltitude, p.x + (v.x or 0) * t, p.z + (v.z or 0) * t)
		if not (ok and type(g) == "number") then break end
		LoSetCommand(RALT_EXP_BASE + k, p.y - g)   -- at the present height (the autopilot adds its climb)
		n = k
	end
	LoSetCommand(RALT_EXP_BASE, n)
end

-- the jet's own Fantasmagoria cursor and lock (ETS_TDC_BASE, stores_defs.lua)
local function send_tdc()
	if not (ETS_TDC_BASE and LoGetSightingSystemInfo) then return end
	local B = ETS_TDC_BASE
	local s = LoGetSightingSystemInfo()
	if type(s) ~= "table" or type(s.TDC) ~= "table" then LoSetCommand(B, 0) return end
	local sc = type(s.scale) == "table" and s.scale or {}
	local sz = (type(s.ScanZone) == "table" and type(s.ScanZone.size) == "table") and s.ScanZone.size or {}
	LoSetCommand(B + 1, tonumber(s.TDC.x) or 0)
	LoSetCommand(B + 2, tonumber(s.TDC.y) or 0)
	LoSetCommand(B + 3, tonumber(sc.azimuth) or 0.5236)
	local half = (tonumber(sz.elevation) or 0.1745) / 2
	local pos = type(s.ScanZone) == "table" and type(s.ScanZone.position) == "table" and s.ScanZone.position or {}
	LoSetCommand(B + 4, half)
	-- cursor y = 0 is the top edge of the scan zone (2026-11-21: locked at y -0.023 on a radar
	-- 75 mrad below the nose; scan zone centre -157 mrad, half height 87 mrad)
	LoSetCommand(B + 8, (tonumber(pos.elevation) or -0.1571) + half)
	LoSetCommand(B + 7, s.LaunchAuthorized and 1 or 0)
	local lk = LoGetLockedTargetInformation and LoGetLockedTargetInformation()
	local t = type(lk) == "table" and lk[1]
	if type(t) == "table" and type(t.target) == "table" then t = t.target end   -- {DLZ=..., target={ID, distance, ...}}
	if type(t) ~= "table" and LoGetTargetInformation then
		-- (the locked list stayed empty with the TV pod locked: also take a pod contact marked locked)
		local tl = LoGetTargetInformation()
		for _, c in ipairs(type(tl) == "table" and tl or {}) do
			if type(c) == "table" and ((tonumber(c.flags) or 0) ~= 0 or (tonumber(c.start_of_lock) or 0) > 0) then t = c break end
		end
	end
	if type(t) == "table" then
		LoSetCommand(B + 5, tonumber(t.ID) or 0)
		LoSetCommand(B + 6, (tonumber(t.distance) or 0) / 1000)
		LoSetCommand(B, 2)
	else
		LoSetCommand(B, 1)
	end
end

-- TACAN homing (TCN_EXP_BASE, stores_defs.lua; 2026-11-23). The panel state comes from cockpit
-- parameters set by Cockpit/Scripts/SYSTEM/ext_sys.lua (get_param_handle works in this environment,
-- see Export.lua); stations from Scripts/F-117A_tacan_db.lua. Bearing = great circle from the jet's
-- latitude / longitude, relative to its true heading. Reception follows line of sight:
-- 1.23 * (sqrt(own height ft) + sqrt(station height ft)) nm, at most TCN.MAX_NM.
local TCN = {db = nil, h = {}, MAX_NM = 390, last_state = nil}
local function tcn_param(name)
	if not get_param_handle then return 0 end
	local h = TCN.h[name]
	if not h then
		local ok, v = pcall(get_param_handle, name)
		if not (ok and v) then return 0 end
		h = v; TCN.h[name] = h
	end
	local ok, v = pcall(h.get, h)
	return (ok and tonumber(v)) or 0
end
local function tcn_geo(lat1, lon1, lat2, lon2)      -- degrees -> distance (nm), initial bearing (rad, from north)
	local r1, r2 = math.rad(lat1), math.rad(lat2)
	local dl = math.rad(lon2 - lon1)
	local a = math.sin((r2 - r1) / 2) ^ 2 + math.cos(r1) * math.cos(r2) * math.sin(dl / 2) ^ 2
	local d = 2 * 3440.065 * math.asin(math.min(1, math.sqrt(a)))
	local brg = math.atan2(math.sin(dl) * math.cos(r2), math.cos(r1) * math.sin(r2) - math.sin(r1) * math.cos(r2) * math.cos(dl))
	return d, brg
end
local function send_tacan(me)
	local B = TCN_EXP_BASE or SD.TCN_EXP_BASE
	if not B then return end
	local ll = type(me) == "table" and me.LatLongAlt
	local f = math.floor(tcn_param("F117_TCN_FUNC") + 0.5)
	if type(ll) ~= "table" or not ll.Lat then
		LoSetCommand(B, 0)
		return
	end
	if not TCN.db then
		local ok, db = pcall(dofile, MOD .. "Scripts/F-117A_tacan_db.lua")
		TCN.db = (ok and type(db) == "table") and db or {}
	end
	-- the map the jet is on = the terrain of the nearest station of any map; that nearest station
	-- (the closest airfield that has a TACAN) is also sent as the channel to start with (B + 4):
	-- ext_sys.lua sets the panel to it once, when the pilot spawns
	local terrain, best, near = nil, 1e9, nil
	for i, s in ipairs(TCN.db) do
		local d = tcn_geo(ll.Lat, ll.Long, s[5], s[6])
		if d < best then best, terrain, near = d, s[1], i end
	end
	if near then
		LoSetCommand(B + 4, TCN.db[near][4])
	end
	if not (f == 1 or f == 2) or tcn_param("F117_MAIN_BUS") < 0.5 then
		LoSetCommand(B, 0)
		return
	end
	local ch = math.floor(tcn_param("F117_TCN_CH") + 0.5)
	local pick, pd, pb = nil, 1e9, 0
	if terrain and tcn_param("F117_TCN_Y") < 0.5 then          -- the airfield / VORTAC stations are all X
		for i, s in ipairs(TCN.db) do
			if s[1] == terrain and s[4] == ch then
				local d, b = tcn_geo(ll.Lat, ll.Long, s[5], s[6])
				if d < pd then pick, pd, pb = i, d, b end
			end
		end
	end
	if pick then
		local s = TCN.db[pick]
		local los = 1.23 * (math.sqrt(math.max(0, (ll.Alt or 0) * 3.28084)) + math.sqrt(math.max(0, (s[7] or 0) * 3.28084)))
		if pd > math.min(los, TCN.MAX_NM) then pick = nil end
	end
	if not pick then
		LoSetCommand(B, 0)
		return
	end
	local s = TCN.db[pick]
	local dh = ((ll.Alt or 0) - (s[7] or 0)) / 1852
	LoSetCommand(B + 1, wrap_pi(pb - (tonumber(me.Heading) or 0)))
	LoSetCommand(B + 2, math.sqrt(pd * pd + dh * dh))
	LoSetCommand(B + 3, pick)
	LoSetCommand(B, f == 2 and 2 or 1)                          -- last: "this update is complete"
end

-- ILS (ILS_EXP_BASE, stores_defs.lua; 2026-11-23). Panel state from F117_ILS_PWR / F117_ILS_FREQ (kHz), stations
-- from Scripts/F-117A_ils_db.lua. The localizer's "course" is the bearing from the antenna to the approach side;
-- the jet's position is taken in a flat east / north frame around the antenna (fine within 50 nm).
local ILS = {db = nil, SHOW_NM = 40, LOC_NM = 25, LOC_CONE = 35, GS_CONE = 10, GS_DEG = 3.0}
local function ils_xy(lat0, lon0, lat, lon)             -- metres east, north of (lat0, lon0)
	return math.rad(lon - lon0) * math.cos(math.rad(lat0)) * 6371000, math.rad(lat - lat0) * 6371000
end
local function send_ils(me)
	local B = ILS_EXP_BASE or SD.ILS_EXP_BASE
	if not B then return end
	local ll = type(me) == "table" and me.LatLongAlt
	if type(ll) ~= "table" or not ll.Lat then LoSetCommand(B, 0) return end
	if not ILS.db then
		local ok, db = pcall(dofile, MOD .. "Scripts/F-117A_ils_db.lua")
		ILS.db = (ok and type(db) == "table") and db or {}
	end
	-- map = terrain of the nearest ILS; its frequency is also the one the panel starts on
	local terrain, best, near = nil, 1e9, nil
	for i, s in ipairs(ILS.db) do
		local d = tcn_geo(ll.Lat, ll.Long, s[5], s[6])
		if d < best then best, terrain, near = d, s[1], i end
	end
	if near then
		LoSetCommand(B + 6, ILS.db[near][4])
	end
	if tcn_param("F117_ILS_PWR") < 0.5 or tcn_param("F117_MAIN_BUS") < 0.5 or not terrain then
		LoSetCommand(B, 0)
		return
	end
	local khz = math.floor(tcn_param("F117_ILS_FREQ") + 0.5)
	local pick, pd = nil, 1e9
	for i, s in ipairs(ILS.db) do
		if s[1] == terrain and s[4] == khz then
			local d = tcn_geo(ll.Lat, ll.Long, s[5], s[6])
			if d < pd then pick, pd = i, d end
		end
	end
	if not pick or pd > ILS.SHOW_NM then LoSetCommand(B, 0) return end
	local s = ILS.db[pick]
	local hdg = tonumber(me.Heading) or 0
	-- the ILS point shown: the glideslope antenna (touchdown zone), else the localizer
	local plat, plon = s[9] or s[5], s[10] or s[6]
	local dpt, bpt = tcn_geo(ll.Lat, ll.Long, plat, plon)
	local state, loc_dev, gs_err = 1, 0, 0
	-- localizer: the jet's offset from the localizer antenna, along / across the course
	local ex, ny = ils_xy(s[5], s[6], ll.Lat, ll.Long)
	local crs = math.rad(s[8])
	local along = ex * math.sin(crs) + ny * math.cos(crs)
	local right = -ex * math.cos(crs) + ny * math.sin(crs)       -- right of the centreline, flying inbound
	if along > 0 then
		local dev = math.deg(math.atan2(right, along))
		if math.abs(dev) <= ILS.LOC_CONE and along / 1852 <= ILS.LOC_NM then
			state, loc_dev = 2, dev
			if s[9] then
				local gx, gy = ils_xy(s[9], s[10], ll.Lat, ll.Long)
				local galong = gx * math.sin(crs) + gy * math.cos(crs)
				if galong > 0 and math.abs(dev) <= ILS.GS_CONE then
					local elev = math.deg(math.atan2((ll.Alt or 0) - (s[11] or 0), galong))
					if elev > -2 and elev < 10 then state, gs_err = 3, elev - ILS.GS_DEG end
				end
			end
		end
	end
	LoSetCommand(B + 1, wrap_pi(bpt - hdg))
	LoSetCommand(B + 2, dpt)
	LoSetCommand(B + 3, loc_dev)
	LoSetCommand(B + 4, gs_err)
	LoSetCommand(B, state)                                        -- last: "this update is complete"
end

-- Steerpoints keyed in on the CDU (2026-11-23; Cockpit/Scripts/SYSTEM/ext_sys.lua BX.CDU). Read from the cockpit
-- params F117_SP_SEL and F117_SPD<i>_OK / _LAT / _LON / _ALT. Sent to the autopilot's STR mode:
-- 11974 number, 11976 bearing off the nose (rad), 11977 distance (nm), 11978 altitude (m, -1 none), 11975 state (last).
-- Also the present position for MODE MARK: 12040 / 12041 = lat / lon in 1/60000 degree, 12042 = altitude (m).
local function send_str(me)
	local ll = type(me) == "table" and me.LatLongAlt
	if type(ll) ~= "table" or not ll.Lat then LoSetCommand(11975, 0) return end
	LoSetCommand(12040, math.floor(ll.Lat * 60000 + 0.5))
	LoSetCommand(12041, math.floor(ll.Long * 60000 + 0.5))
	LoSetCommand(12042, ll.Alt or 0)
	local sel = math.floor(tcn_param("F117_SP_SEL") + 0.5)
	if sel < 1 or sel > 20 or tcn_param("F117_SPD" .. sel .. "_OK") < 0.5 then
		LoSetCommand(11975, 0) return
	end
	local lat, lon = tcn_param("F117_SPD" .. sel .. "_LAT"), tcn_param("F117_SPD" .. sel .. "_LON")
	local d, b = tcn_geo(ll.Lat, ll.Long, lat, lon)
	-- elevation of the steerpoint above the horizon: its altitude if it has one, else the terrain there
	local salt = tcn_param("F117_SPD" .. sel .. "_ALT")
	if salt < 0 and LoGeoCoordinatesToLoCoordinates and LoGetAltitude then
		local ok, p = pcall(LoGeoCoordinatesToLoCoordinates, lon, lat)
		if ok and type(p) == "table" and p.x then
			local ok2, h = pcall(LoGetAltitude, p.x, p.z or p.y)
			if ok2 and tonumber(h) then salt = tonumber(h) end
		end
	end
	if salt < 0 then salt = ll.Alt or 0 end
	LoSetCommand(11973, math.atan2(salt - (ll.Alt or 0), math.max(d * 1852, 1)))
	LoSetCommand(11974, sel)
	LoSetCommand(11976, wrap_pi(b - (tonumber(me.Heading) or 0)))
	LoSetCommand(11977, d)
	LoSetCommand(11978, tcn_param("F117_SPD" .. sel .. "_ALT"))
	LoSetCommand(11975, 1)
end

local next_t = 0
local active = false

local function signal_code(s)
	s = string.lower(tostring(s or ""))
	if s:find("missile") or s:find("launch") then return 3 end
	if s:find("lock") then return 2 end
	return 1
end

local function type_name(id)
	if not LoGetObjectById or not id then return nil end
	local ok, o = pcall(LoGetObjectById, id)
	if ok and type(o) == "table" then return o.Name end
	return nil
end

local function send()
	local me = LoGetSelfData and LoGetSelfData()
	if not (me and me.Name == "F-117A") then
		if active then LoSetCommand(BASE, 0) end
		active = false
		return
	end
	active = true

	local tws = LoGetTWSInfo and LoGetTWSInfo()
	local emitters = (type(tws) == "table" and type(tws.Emitters) == "table") and tws.Emitters or {}

	local n = 0
	for _, e in ipairs(emitters) do
		if n >= SLOTS then break end
		n = n + 1
		local b = BASE + 10 * n
		local kind = (type(e.Type) == "table" and e.Type.level1) or 0
		local label = 0
		if rwr_label_index then
			local name = type_name(e.ID)
			if name then label = rwr_label_index(name) end
		end
		LoSetCommand(b + 1, e.Azimuth or 0)
		LoSetCommand(b + 2, kind)
		LoSetCommand(b + 3, signal_code(e.SignalType))
		LoSetCommand(b + 4, e.Power or 0)
		LoSetCommand(b + 5, label)
	end
	-- count last: the cockpit takes it as "this update is complete"
	LoSetCommand(BASE, n)

	pcall(send_stores)
	pcall(send_nav, me)
	pcall(send_map, me, LoGetModelTime and LoGetModelTime() or 0)
	pcall(send_navname, me)
	pcall(send_pod, me)
	pcall(send_ets, me, emitters)
	pcall(send_tdc)
	pcall(send_terrain, me)
	pcall(send_tacan, me)
	pcall(send_ils, me)
	pcall(send_str, me)
end

-- chain onto whatever other export scripts (Tacview, SRS, ...) defined
local prev_after = LuaExportAfterNextFrame
local prev_stop  = LuaExportStop

function LuaExportAfterNextFrame()
	if prev_after then prev_after() end
	local t = LoGetModelTime and LoGetModelTime() or 0
	if t >= next_t then
		next_t = t + PERIOD
		pcall(send)
	end
end

function LuaExportStop()
	if prev_stop then prev_stop() end
	next_t = 0
	active = false
	map_rwys, map_retry_t, map_next_t = nil, 0, 0   -- the next mission may be on another map
end
