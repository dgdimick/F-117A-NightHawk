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

-- Everything below runs in a private environment, with the definition files loaded into it. Export.lua
-- loads the B-1B export script after this one, and it defines the same global names with its own numbers:
-- its MAP_EXP_BASE = 12000 replaced ours, so the MAP data pressed the F-117A's CDU keys over and over
-- (2026-11-30; 2026-11-22 the same thing labelled a GBU-38 as BOMB). Do not read definitions from _G.
local SD = setmetatable({}, {__index = _G})
for _, name in ipairs({"RWR/rwr_labels.lua",           -- rwr_label_index()
                       "STORES/stores_defs.lua"}) do   -- command numbers, weapon labels
	local f = loadfile(MOD .. "Cockpit/Scripts/" .. name)
	if f then setfenv(f, SD); pcall(f) end
end
setfenv(1, SD)    -- the functions defined from here on see these definitions

-- loaded weapons for the STORES page (LoGetPayloadInfo)
-- Writes Saved Games\DCS\Logs\F-117A_stores.log whenever a station's CLSID changes: what DCS reports
-- for each station and the label chosen (STORES_LABELS number; 10 = BOMB, 11 = STORE = not recognised)
local STLOG = {last = {}, n = 0}
local function log_station(i, st, label)
	local key = tostring(st.CLSID) .. "|" .. tostring(label)
	if STLOG.last[i] == key or STLOG.n > 200 then return end
	STLOG.last[i] = key
	STLOG.n = STLOG.n + 1
	local w = type(st.weapon) == "table" and st.weapon or {}
	local f = io.open(lfs.writedir() .. "Logs/F-117A_stores.log", "a")
	if f then
		f:write(string.format("station %d CLSID=%s count=%s weapon=%s/%s/%s/%s label=%d\n", i, tostring(st.CLSID),
			tostring(st.count), tostring(w.level1), tostring(w.level2), tostring(w.level3), tostring(w.level4), label))
		f:close()
	end
end

local function send_stores()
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
			pcall(log_station, i, st, label)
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
									                   brg = math.atan2(r.edge2y - r.edge1y, r.edge2x - r.edge1x),
										                   len = math.sqrt((r.edge2x - r.edge1x) ^ 2 + (r.edge2y - r.edge1y) ^ 2)}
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
	-- heading these positions belong to, ground speed and wind (MAP_EXP_BASE + 1..4)
	LoSetCommand(MAP_EXP_BASE + 1, tonumber(me.Heading) or 0)
	local v = LoGetVectorVelocity and LoGetVectorVelocity()
	if type(v) == "table" and v.x and v.z then
		LoSetCommand(MAP_EXP_BASE + 2, math.sqrt(v.x * v.x + v.z * v.z) * 1.943844)
	end
	local w = LoGetVectorWindVelocity and LoGetVectorWindVelocity()
	if type(w) == "table" and w.x and w.z then
		-- the vector is where the air goes (x north, z east); a wind is named by where it comes from
		local kt = math.sqrt(w.x * w.x + w.z * w.z) * 1.943844
		LoSetCommand(MAP_EXP_BASE + 3, (kt >= 0.5) and (math.deg(math.atan2(w.z, w.x)) + 180) % 360 or 0)
		LoSetCommand(MAP_EXP_BASE + 4, kt)
	end
	LoSetCommand(MAP_EXP_BASE, n)end

-- an airfield runway within 3 km of a point: the point the avionics fly to is then an airfield
local function near_field(p)
	for _, e in ipairs(map_rwys or {}) do
		if (e.x - p.x) ^ 2 + (e.z - p.z) ^ 2 < 3000 * 3000 then return true end
	end
	return false
end

-- NAV page, INFO / ILS / TCN: details of the destination airfield (NAV_INFO_BASE, stores_defs.lua): runway
-- length and elevation from the terrain, tower frequencies from the terrain's radio.lua (radioId airfield<id>_0),
-- TACAN and ILS stations of the mod's databases within 5 km of the runway.
local NAVINFO = {radio = nil, tcn = nil, ils = nil, key = nil, vals = nil, logged = {}}
local function info_log(text)
	if NAVINFO.logged[text] then return end
	NAVINFO.logged[text] = true
	pcall(function() log.write("NAVINFO", log.INFO, text) end)
end
local function load_radio()
	local out = {}
	local ok, terrain = pcall(require, 'terrain')
	if not (ok and type(terrain) == "table" and terrain.GetTerrainConfig) then return out end
	local ok2, id = pcall(terrain.GetTerrainConfig, "id")
	if not ok2 or type(id) ~= "string" then return out end
	local root = tostring(lfs.currentdir()):gsub("[\\/]+$", "")
	local f
	for _, path in ipairs({root .. "/Mods/terrains/" .. id .. "/radio.lua", "./Mods/terrains/" .. id .. "/radio.lua"}) do
		f = io.open(path, "r")
		if f then break end
	end
	if not f then info_log("no radio.lua for terrain " .. id) return out end
	local text = f:read("*a")
	f:close()
	local at = text:find("radioId", 1, true)
	while at do
		local nxt = text:find("radioId", at + 7, true)
		local block = text:sub(at, (nxt or 0) - 1)
		local af = tonumber(block:match("^radioId%s*=%s*['\"]airfield(%d+)_"))
		if af and not out[af] then
			local function khz(band)
				local hz = tonumber(block:match("%[" .. band .. "%]%s*=%s*{%s*[%w_]+%s*,%s*([%d%.]+)"))
				return hz and math.floor(hz / 1000 + 0.5) or 0
			end
			out[af] = {vhf = khz("VHF_HI"), uhf = khz("UHF")}
		end
		at = nxt
	end
	return out
end
-- database rows with their world position, once per mission
local function load_stations(file, lat_i, lon_i)
	local ok, db = pcall(dofile, MOD .. "Scripts/" .. file)
	local out = {}
	if ok and type(db) == "table" and LoGeoCoordinatesToLoCoordinates then
		for _, s in ipairs(db) do
			local okp, p = pcall(LoGeoCoordinatesToLoCoordinates, s[lon_i], s[lat_i])
			if okp and type(p) == "table" and p.x and p.z then out[#out + 1] = {x = p.x, z = p.z, row = s} end
		end
	end
	return out
end
local function airfield_values(e)
	NAVINFO.radio = NAVINFO.radio or load_radio()
	NAVINFO.tcn = NAVINFO.tcn or load_stations("F-117A_tacan_db.lua", 5, 6)
	NAVINFO.ils = NAVINFO.ils or load_stations("F-117A_ils_db.lua", 5, 6)
	local elev = -99999
	if LoGetAltitude then
		local ok, h = pcall(LoGetAltitude, e.x, e.z)
		if ok and tonumber(h) then elev = tonumber(h) * 3.28084 end
	end
	local r = NAVINFO.radio[tonumber(e.af) or -1] or {vhf = 0, uhf = 0}
	local function d2(s) return (s.x - e.x) ^ 2 + (s.z - e.z) ^ 2 end
	local tcn, bd = 0, 5000 * 5000
	for _, s in ipairs(NAVINFO.tcn) do
		if d2(s) < bd then tcn, bd = s.row[4], d2(s) end
	end
	local ils, seen = {}, {}
	for _, s in ipairs(NAVINFO.ils) do
		-- the database course is the bearing from the antenna to the approach side: the pilot flies the opposite
		local course = (s.row[8] + 180) % 360
		local key = s.row[4] .. "/" .. math.floor(course / 10 + 0.5)
		if #ils < 2 and d2(s) < 5000 * 5000 and not seen[key] then
			seen[key] = true
			ils[#ils + 1] = {s.row[4], course}
		end
	end
	info_log(string.format("airfield id %s (%s): tower %d / %d kHz, TACAN %d, %d ILS", tostring(e.af), tostring(e.name),
		r.vhf, r.uhf, tcn, #ils))
	return {(e.len or 0) * 3.28084, elev, r.vhf, r.uhf, tcn,
	        ils[1] and ils[1][1] or 0, ils[1] and ils[1][2] or 0, ils[2] and ils[2][1] or 0, ils[2] and ils[2][2] or 0}
end
local function send_navinfo(e)
	if not NAV_INFO_BASE then return end
	if not e then LoSetCommand(NAV_INFO_BASE, 0) return end
	local key = string.format("%.0f/%.0f", e.x, e.z)
	if NAVINFO.key ~= key then
		local ok, v = pcall(airfield_values, e)
		if not ok then info_log("error: " .. tostring(v)) LoSetCommand(NAV_INFO_BASE, 0) return end
		NAVINFO.key, NAVINFO.vals = key, v
	end
	for k, v in ipairs(NAVINFO.vals) do LoSetCommand(NAV_INFO_BASE + k, v) end
	LoSetCommand(NAV_INFO_BASE, 1)
end
-- NAV page: where the navigation is heading (STORES/nav.lua): the destination point and the nearest runway to it.
-- NAV_DEST_BASE + 1 / 2 = destination right / ahead of the nose (m), + 3 / 4 = that runway's centre, + 5 = its true
-- direction (deg, -1 unknown), + 6 / 7 = its airfield label (two characters each, first * 40 + second),
-- NAV_DEST_BASE = 1 valid, 0 none (last). In ARRIVAL a destination that is not a landing point is replaced by the
-- route's landing point (or its last point).
local function send_navdest(me)
	if not (NAV_DEST_BASE and LoGetRoute) or type(me) ~= "table" or type(me.Position) ~= "table" then return end
	local ok, r = pcall(LoGetRoute)
	if not ok or type(r) ~= "table" then return end
	local sub = ""
	if LoGetNavigationInfo then
		local okn, ni = pcall(LoGetNavigationInfo)
		if okn and type(ni) == "table" and type(ni.SystemMode) == "table" then sub = tostring(ni.SystemMode.submode) end
	end
	local function usable(w) return type(w) == "table" and type(w.world_point) == "table" and w.world_point.x and w.world_point.z end
	local target = usable(r.goto_point) and r.goto_point or nil
	if sub == "ARRIVAL" and not (target and (tostring(target.point_action) == "LANDING" or near_field(target.world_point)))
	   and type(r.route) == "table" then
		local last, land
		for _, w in ipairs(r.route) do
			if usable(w) then
				last = w
				if tostring(w.point_action) == "LANDING" then land = w end
			end
		end
		target = land or last or target
	end
	if not target then LoSetCommand(NAV_DEST_BASE, 0) send_navinfo(nil) return end
	local p = target.world_point
	local right, ahead = nose_frame(me, p.x, p.z)
	local best, bd = nil, 15000 * 15000
	for _, e in ipairs(map_rwys or {}) do
		local d = (e.x - p.x) ^ 2 + (e.z - p.z) ^ 2
		if d < bd then best, bd = e, d end
	end
	local rright, rahead, axis, label = right, ahead, -1, ""
	if best then
		rright, rahead = nose_frame(me, best.x, best.z)
		if best.brg then axis = math.deg(best.brg) % 180 end
		label = best.name or ""
		if label == "" and best.af then
			for _, e in ipairs(map_rwys) do
				if e.af == best.af and (e.name or "") ~= "" then label = e.name break end
			end
		end
	end
	local function idx(k) local ch = label:sub(k, k) return (ch ~= "" and MAP_NAME_CHARS:find(ch, 1, true)) or 0 end
	local values = {right, ahead, rright, rahead, axis, idx(1) * 40 + idx(2), idx(3) * 40 + idx(4)}
	send_navinfo(best)
	for k, v in ipairs(values) do LoSetCommand(NAV_DEST_BASE + k, v) end
	LoSetCommand(NAV_DEST_BASE, 1)
end


-- NAV page: the runway / airfield the navigation heads for in ARRIVAL and LANDING (NAV_EXP_BASE + 4..9: up to 6
-- letters of its name, positions in MAP_NAME_CHARS, 0 = blank): the airfield nearest to the point being flown to
local NAVLOG = {last = nil, n = 0}
local function navlog(text)
	if NAVLOG.last == text or NAVLOG.n > 60 then return end
	NAVLOG.last, NAVLOG.n = text, NAVLOG.n + 1
	local f = io.open(lfs.writedir() .. "Logs/F-117A_tacan.log", "a")
	if f then f:write(os.date("%H:%M:%S "), "NAV name: ", text, "\n"); f:close() end
end
local function send_navname(me)
	if not NAV_EXP_BASE or not MAP_NAME_CHARS then return end
	local name = ""
	if (NAVSTATE.sub == 2 or NAVSTATE.sub == 3) and LoGetRoute then
		if not map_rwys or #map_rwys == 0 then
			navlog(string.format("sub %d but no airfield list yet", NAVSTATE.sub))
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
				if g and type(g.world_point) == "table" and (NAVSTATE.sub == 3 or tostring(g.point_action) == "LANDING" or near_field(g.world_point)) then cands[#cands + 1] = {"goto", g} end
				if landp then cands[#cands + 1] = {"landing point", landp} end
				if lastp then cands[#cands + 1] = {"last point", lastp} end
				if g and type(g.world_point) == "table" then cands[#cands + 1] = {"goto point", g} end
				local info = {}
				for _, c in ipairs(cands) do
					local p = c[2].world_point
					if p.x and p.z then
						local best, bd = nil, 1e12
						for _, e in ipairs(map_rwys) do
							local d = (e.x - p.x) ^ 2 + (e.z - p.z) ^ 2
							if d < bd then best, bd = e, d end
						end
						info[#info + 1] = string.format("%s %s -> %s %.1f km", c[1], tostring(c[2].point_action), best and tostring(best.full or best.name) or "?", math.sqrt(bd) / 1000)
						if best and bd < 15000 * 15000 then
							name = ((tostring(best.full or best.name or "")):upper():gsub("[^A-Z0-9]", ""))
							break
						end
					end
				end
				navlog(string.format("sub %d, %d airfield entries; %s => '%s'", NAVSTATE.sub, #map_rwys, table.concat(info, "; "), name))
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

-- DIAGNOSTIC (2026-11-21, temporary - remove after calibrating): TV pod cursor (TDC) against where the
-- pod looks when locked, to make the HUD reticle follow the pod while unlocked.
-- Writes Saved Games\DCS\Logs\F-117A_tvpod.log, 4 lines a second while the TV pod is on, max 4000 lines.
local TVLOG = {on = true, t = -1, n = 0, f = nil}
local function log_tvpod(me)
	if not TVLOG.on or TVLOG.n > 4000 or not LoGetSightingSystemInfo then return end
	local now = LoGetModelTime and LoGetModelTime() or 0
	if now - TVLOG.t < 0.25 then return end
	local s = LoGetSightingSystemInfo()
	if type(s) ~= "table" or not s.optical_system_on then return end
	TVLOG.t = now
	local function n(v) return tonumber(v) or 0 end
	local tdc = type(s.TDC) == "table" and s.TDC or {}
	local zp = type(s.ScanZone) == "table" and type(s.ScanZone.position) == "table" and s.ScanZone.position or {}
	local sc = type(s.scale) == "table" and s.scale or {}
	local rel, dist, el
	if LoGetTargetInformation then
		local ok, list = pcall(LoGetTargetInformation)
		if ok then rel, dist, el = first_target(me, list) end
	end
	local lk = LoGetLockedTargetInformation and LoGetLockedTargetInformation()
	local line = string.format("%.2f tdc %.4f %.4f | zone az %.4f el %.4f | scale az %.4f d %.0f | laser %s | jet pitch %.4f roll %.4f hdg %.4f | tgt %s",
		now, n(tdc.x), n(tdc.y), n(zp.azimuth), n(zp.elevation), n(sc.azimuth), n(sc.distance), tostring(s.laser_on),
		n(me.Pitch), n(me.Bank), n(me.Heading),
		rel and string.format("brg %.4f el %.4f dist %.0f%s", rel, el or 0, dist or 0,
			(type(lk) == "table" and next(lk)) and " LOCKED" or "") or "none")
	if not TVLOG.f then TVLOG.f = io.open(lfs.writedir() .. "Logs/F-117A_tvpod.log", "w") end
	if TVLOG.f then TVLOG.f:write(line, "\n"); TVLOG.f:flush(); TVLOG.n = TVLOG.n + 1 end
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
local TCN = {db = nil, h = {}, MAX_NM = 390, logged = {}, last_state = nil}
local function tcn_log(key, text)
	if TCN.logged[key] then return end
	TCN.logged[key] = true
	local f = io.open(lfs.writedir() .. "Logs/F-117A_tacan.log", "a")
	if f then f:write(os.date("%H:%M:%S "), text, "\n"); f:close() end
end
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
	local B = TCN_EXP_BASE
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
		tcn_log("db", "station database: " .. #TCN.db .. " stations" .. (ok and "" or (" (" .. tostring(db) .. ")")))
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
		tcn_log("start", string.format("closest TACAN: %s %s channel %dX, %.0f nm", TCN.db[near][2], TCN.db[near][3], TCN.db[near][4], best))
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
	tcn_log("st" .. pick, string.format("receiving %s %s (%d%s) %.0f nm", s[2], s[3], ch, "X", pd))
end

-- TACAN stations for the MAP page (MAP_TCN_BASE, stores_defs.lua): the nearest ones of the current map, from
-- the same database, as metres right of / ahead of the nose with their channel.
local TCNMAP = {list = nil, next_t = 0, retry_t = 0}
local function build_tcn_map(me)
	if not TCN.db then
		local ok, db = pcall(dofile, MOD .. "Scripts/F-117A_tacan_db.lua")
		TCN.db = (ok and type(db) == "table") and db or {}
	end
	local ll = me.LatLongAlt
	local terrain, best = nil, 1e9
	for _, s in ipairs(TCN.db) do
		local d = tcn_geo(ll.Lat, ll.Long, s[5], s[6])
		if d < best then best, terrain = d, s[1] end
	end
	local list = {}
	for _, s in ipairs(TCN.db) do
		if s[1] == terrain then
			local ok, p = pcall(LoGeoCoordinatesToLoCoordinates, s[6], s[5])
			if ok and type(p) == "table" and p.x and p.z then list[#list + 1] = {x = p.x, z = p.z, ch = s[4]} end
		end
	end
	return list
end
local function send_tcn_map(me, t)
	local B = MAP_TCN_BASE
	if not (B and LoGeoCoordinatesToLoCoordinates) or t < TCNMAP.next_t then return end
	if type(me.Position) ~= "table" or type(me.LatLongAlt) ~= "table" or not me.LatLongAlt.Lat then return end
	TCNMAP.next_t = t + 0.3
	if (TCNMAP.list == nil or #TCNMAP.list == 0) and t >= TCNMAP.retry_t then
		TCNMAP.retry_t = t + 10
		local ok, list = pcall(build_tcn_map, me)
		TCNMAP.list = ok and list or {}
	end
	local near = {}
	for _, s in ipairs(TCNMAP.list or {}) do
		local right, ahead = nose_frame(me, s.x, s.z)
		near[#near + 1] = {d = right * right + ahead * ahead, right = right, ahead = ahead, ch = s.ch}
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	local n = math.min(#near, MAP_TCN_MAX)
	for i = 1, n do
		LoSetCommand(B + 3 * i - 2, near[i].right)
		LoSetCommand(B + 3 * i - 1, near[i].ahead)
		LoSetCommand(B + 3 * i, near[i].ch)
	end
	LoSetCommand(B, n)
end

-- ILS (ILS_EXP_BASE, stores_defs.lua; 2026-11-23). Panel state from F117_ILS_PWR / F117_ILS_FREQ (kHz), stations
-- from Scripts/F-117A_ils_db.lua. The localizer's "course" is the bearing from the antenna to the approach side;
-- the jet's position is taken in a flat east / north frame around the antenna (fine within 50 nm).
local ILS = {db = nil, SHOW_NM = 40, LOC_NM = 25, LOC_CONE = 35, GS_CONE = 10, GS_DEG = 3.0}
local function ils_xy(lat0, lon0, lat, lon)             -- metres east, north of (lat0, lon0)
	return math.rad(lon - lon0) * math.cos(math.rad(lat0)) * 6371000, math.rad(lat - lat0) * 6371000
end
local function send_ils(me)
	local B = ILS_EXP_BASE
	if not B then return end
	local ll = type(me) == "table" and me.LatLongAlt
	if type(ll) ~= "table" or not ll.Lat then LoSetCommand(B, 0) return end
	if not ILS.db then
		local ok, db = pcall(dofile, MOD .. "Scripts/F-117A_ils_db.lua")
		ILS.db = (ok and type(db) == "table") and db or {}
		tcn_log("ilsdb", "ILS database: " .. #ILS.db .. " stations" .. (ok and "" or (" (" .. tostring(db) .. ")")))
	end
	-- map = terrain of the nearest ILS; its frequency is also the one the panel starts on
	local terrain, best, near = nil, 1e9, nil
	for i, s in ipairs(ILS.db) do
		local d = tcn_geo(ll.Lat, ll.Long, s[5], s[6])
		if d < best then best, terrain, near = d, s[1], i end
	end
	if near then
		LoSetCommand(B + 6, ILS.db[near][4])
		tcn_log("ilsstart", string.format("closest ILS: %s %s %.2f MHz, %.0f nm", ILS.db[near][2], ILS.db[near][3], ILS.db[near][4] / 1000, best))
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
	tcn_log("ils" .. pick, string.format("tuned %s %s %.2f MHz, %.0f nm", s[2], s[3], khz / 1000, dpt))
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
		tcn_log("str_none" .. sel, string.format("STR: selected steerpoint %d not set (SP_SEL=%s OK=%s)", sel, tostring(tcn_param("F117_SP_SEL")), tostring(tcn_param("F117_SPD" .. sel .. "_OK"))))
		LoSetCommand(11975, 0) return
	end
	tcn_log("str_ok" .. sel, string.format("STR: sending steerpoint %d lat %.4f lon %.4f knob=%s", sel, tcn_param("F117_SPD" .. sel .. "_LAT"), tcn_param("F117_SPD" .. sel .. "_LON"), tostring(tcn_param("F117_SP_MAN"))))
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

-- CDU steerpoints for the MAP page (2026-11-30; STORES/stores.lua): each set one as metres right of / ahead of
-- the nose (same frame as the runways), then which ones are set, bit i-1 = steerpoint i (SP_MAP_EXP_BASE).
local function send_sp_map(me)
	local B = SP_MAP_EXP_BASE
	local ll = type(me) == "table" and me.LatLongAlt
	if not B or type(ll) ~= "table" or not ll.Lat or type(me.Position) ~= "table" then return end
	local mask = 0
	for i = 1, SP_MAP_N do
		if tcn_param("F117_SPD" .. i .. "_OK") > 0.5 then
			local lat, lon = tcn_param("F117_SPD" .. i .. "_LAT"), tcn_param("F117_SPD" .. i .. "_LON")
			local right, ahead
			if LoGeoCoordinatesToLoCoordinates then
				local ok, p = pcall(LoGeoCoordinatesToLoCoordinates, lon, lat)
				if ok and type(p) == "table" and p.x and p.z then right, ahead = nose_frame(me, p.x, p.z) end
			end
			if not right then                                        -- no map conversion: great circle
				local d, b = tcn_geo(ll.Lat, ll.Long, lat, lon)
				local rel = b - (tonumber(me.Heading) or 0)
				right, ahead = d * 1852 * math.sin(rel), d * 1852 * math.cos(rel)
			end
			LoSetCommand(B + 2 * i - 1, right)
			LoSetCommand(B + 2 * i, ahead)
			mask = mask + 2 ^ (i - 1)
		end
	end
	LoSetCommand(B, mask)
end

-- TV pod slew to the selected steerpoint (2026-11-30). CDU key SNSR UPDT (Cockpit/Scripts/SYSTEM/ext_sys.lua
-- BX.CDU) counts F117_POD_SLEW up: one press starts, the next one cancels. The sim has no "look at this point"
-- command, so the pod is steered with the Target Designator commands until the point it reports
-- (LoGetTargetInformation) is on the steerpoint: short pulses on one axis at a time, each pulse's effect
-- measured to set the length of the next (the slew speed changes with the pod's zoom).
-- Log: Saved Games\DCS\Logs\F-117A_podslew.log
local SLEW = {
	UP = 90, DOWN = 91, LEFT = 88, RIGHT = 89, STOP = 235, LOCK = 100,
	AZ_MAX = math.rad(33), EL_MIN = math.rad(-75), EL_MAX = math.rad(10),   -- pod view limits
	DONE_M = 20, DONE_AZ = 0.0007, DONE_EL = 0.0003,       -- close enough: metres, or both angles (rad)
	SETTLE = 0.35, TIMEOUT = 60,
	PULSE_MIN = 0.02, PULSE_MAX = 2.0, PULSE_FIRST = 0.5,  -- (first pulse of an axis: speed still a guess)
	RATE0 = {az = 0.12, el = 0.06},                        -- first guess of the slew speed (rad/s)
	seen = 0, run = nil, lines = 0,
}
local function slew_log(text)
	if SLEW.lines > 600 then return end
	SLEW.lines = SLEW.lines + 1
	local f = io.open(lfs.writedir() .. "Logs/F-117A_podslew.log", "a")
	if f then f:write(os.date("%H:%M:%S "), text, "\n"); f:close() end
end
local function slew_stop(why)
	if not SLEW.run then return end
	SLEW.run = nil
	LoSetCommand(SLEW.STOP)
	slew_log(why)
end
-- bearing (rad, from north) and elevation (rad) of a world point seen from the jet
local function slew_angles(me, p)
	local dx, dz = p.x - me.Position.x, p.z - me.Position.z
	local d = math.sqrt(dx * dx + dz * dz)
	return math.atan2(dz, dx), math.atan2(p.y - (me.Position.y or 0), math.max(d, 1))
end
-- the ground point (or unit) the pod reports, nil while it has none
local function slew_pod_point()
	for _, fn in ipairs({LoGetLockedTargetInformation or false, LoGetTargetInformation or false}) do
		if fn then
			local ok, list = pcall(fn)
			if ok and type(list) == "table" then
				for _, tg in pairs(list) do
					local p = type(tg) == "table" and type(tg.position) == "table" and tg.position.p
					if type(p) == "table" and p.x and p.y and p.z then return {x = p.x, y = p.y, z = p.z} end
				end
			end
		end
	end
	return nil
end
local function slew_start(now)
	local sel = math.floor(tcn_param("F117_SP_SEL") + 0.5)
	if sel < 1 or sel > 20 or tcn_param("F117_SPD" .. sel .. "_OK") < 0.5 then slew_log("no steerpoint selected / set") return end
	if not (LoGeoCoordinatesToLoCoordinates and LoGetAltitude) then slew_log("map functions not available") return end
	local lat, lon = tcn_param("F117_SPD" .. sel .. "_LAT"), tcn_param("F117_SPD" .. sel .. "_LON")
	local ok, q = pcall(LoGeoCoordinatesToLoCoordinates, lon, lat)
	if not (ok and type(q) == "table" and q.x and q.z) then slew_log("coordinate conversion failed") return end
	local ok2, h = pcall(LoGetAltitude, q.x, q.z)
	-- aim at the ground there (the pod's line of sight stops on the terrain, whatever the steerpoint's ALT says)
	SLEW.run = {goal = {x = q.x, y = (ok2 and tonumber(h)) or 0, z = q.z}, t0 = now, next = now, tries = 0,
	            rate = {az = SLEW.RATE0.az, el = SLEW.RATE0.el}, sign = {az = 1, el = 1}, wrong = {az = 0, el = 0}, tried = {}, n = 0}
	slew_log(string.format("start: steerpoint %d lat %.5f lon %.5f ground %.0f m", sel, lat, lon, SLEW.run.goal.y))
end
-- every frame
local function slew_frame(now)
	local R = SLEW.run
	if not R then return end
	local me = LoGetSelfData and LoGetSelfData()
	if not (me and me.Name == "F-117A" and type(me.Position) == "table") then slew_stop("left the aircraft") return end
	if tcn_param("F117_PODS_SW") < 0.5 or tcn_param("F117_ICS_SW") > 0.5 then slew_stop("TV pod off") return end
	if now - R.t0 > SLEW.TIMEOUT then slew_stop(string.format("gave up after %d s (%d pulses)", SLEW.TIMEOUT, R.n)) return end
	if R.pulse then                                       -- a designator command is being held
		if now < R.pulse.stop then LoSetCommand(R.pulse.cmd) return end
		LoSetCommand(SLEW.STOP)
		R.pulse.len = now - R.pulse.start                 -- as long as it really was (whole frames)
		R.last, R.pulse = R.pulse, nil
		R.next = now + SLEW.SETTLE
		return
	end
	if now < R.next then return end

	local gb, ge = slew_angles(me, R.goal)
	local rel = wrap_pi(gb - (tonumber(me.Heading) or 0))
	if math.abs(rel) > SLEW.AZ_MAX or ge < SLEW.EL_MIN or ge > SLEW.EL_MAX then
		slew_stop(string.format("steerpoint outside the pod's view (bearing %.0f deg off the nose, %.0f deg down)", math.deg(rel), -math.deg(ge)))
		return
	end
	local p = slew_pod_point()
	if not p then                                         -- no ground point yet: lock, then nudge down
		R.last = nil
		R.lost = R.lost or now
		if now - R.lost < 0.6 then R.next = now + 0.1 return end
		R.lost = nil
		R.tries = R.tries + 1
		if R.tries == 1 then
			slew_log("no pod point: Target Lock")
			LoSetCommand(SLEW.LOCK)
			R.next = now + SLEW.SETTLE
		elseif R.tries <= 5 then
			slew_log("no pod point: nudge down")
			R.pulse = {cmd = SLEW.DOWN, start = now, stop = now + 0.2}
			LoSetCommand(SLEW.DOWN)
		else
			slew_stop("the pod reports no ground point (lock the pod on the ground, then press again)")
		end
		return
	end
	R.lost, R.tries = nil, 0

	local pb, pe = slew_angles(me, p)
	local last = R.last
	if last and last.axis then                            -- what did the last pulse do?
		local ob, oe = slew_angles(me, last.from)         -- (both seen from here: the jet's own motion drops out)
		local moved = (last.axis == "az") and wrap_pi(pb - ob) or (pe - oe)
		local r = moved * last.dir / math.max(last.len, 0.01)
		local a = last.axis
		if r > 0.002 then
			R.rate[a], R.wrong[a] = math.min(1.0, 0.4 * R.rate[a] + 0.6 * r), 0
		elseif r < -0.002 then                            -- went the other way
			R.wrong[a] = R.wrong[a] + 1
			if R.wrong[a] >= 3 then R.sign[a], R.wrong[a] = -R.sign[a], 0; slew_log(a .. " direction reversed") end
		else                                              -- did not move: longer pulses
			R.rate[a] = math.max(0.003, R.rate[a] * 0.5)
		end
	end
	R.last = nil

	local eaz, eel = wrap_pi(gb - pb), ge - pe
	local miss = math.sqrt((R.goal.x - p.x) ^ 2 + (R.goal.z - p.z) ^ 2)
	if miss < SLEW.DONE_M or (math.abs(eaz) < SLEW.DONE_AZ and math.abs(eel) < SLEW.DONE_EL) then
		slew_stop(string.format("on the steerpoint: %.0f m off, %d pulses, %.1f s", miss, R.n, now - R.t0))
		return
	end
	local axis = (math.abs(eaz) / SLEW.DONE_AZ >= math.abs(eel) / SLEW.DONE_EL) and "az" or "el"
	local err = (axis == "az") and eaz or eel
	local dir = (err > 0) and 1 or -1                     -- +1: bearing / elevation has to grow
	local key = dir * R.sign[axis]
	local cmd
	if axis == "az" then cmd = (key > 0) and SLEW.RIGHT or SLEW.LEFT
	else cmd = (key > 0) and SLEW.UP or SLEW.DOWN end
	local len = math.max(SLEW.PULSE_MIN, math.min(SLEW.PULSE_MAX, 0.8 * math.abs(err) / R.rate[axis]))
	if not R.tried[axis] then len, R.tried[axis] = math.min(len, SLEW.PULSE_FIRST), true end
	R.n = R.n + 1
	R.pulse = {cmd = cmd, axis = axis, dir = dir, from = p, start = now, stop = now + len}
	slew_log(string.format("%d: miss %.0f m, err az %.4f el %.4f -> cmd %d for %.2f s (rate az %.4f el %.4f)",
		R.n, miss, eaz, eel, cmd, len, R.rate.az, R.rate.el))
	LoSetCommand(cmd)
end
-- the CDU key (10 times a second, from send)
local function slew_poll()
	local v = math.floor(tcn_param("F117_POD_SLEW") + 0.5)
	if v == SLEW.seen then return end
	local pressed = v > SLEW.seen
	SLEW.seen = v
	if not pressed then return end                        -- the counter starts again with a new cockpit
	if SLEW.run then slew_stop("cancelled") else slew_start(LoGetModelTime and LoGetModelTime() or 0) end
end

-- Ground radar for the MFD GRDR page (GR_* in stores_defs.lua; 2026-11-30). DCS has no ground radar to read, so
-- this one is simulated from the unit list: a beam sweeps the sector ahead; a ground unit or ship it passes
-- is detected when in range, not behind terrain and (MTI) moving; the position gets a little noise and stays
-- where it was seen until the next sweep, fading. Only runs while an MFD shows the page.
-- Log: Saved Games\DCS\Logs\F-117A_radar.log
local RDR = {
	SWEEP_S = 3.0,                       -- seconds for the beam to cross the sector
	REFRESH = 1.0,                       -- seconds between readings of the unit list
	MTI_MS = 2.0,                        -- moving: faster than this (m/s)
	RANGE_ERR = 25, AZ_ERR = math.rad(0.25),    -- position noise (standard deviation): metres along, angle across
	FADE = {2.5, 4.5, 6.6},              -- age (s) up to which a contact is bright / middle / dim, then gone
	az = 0, dir = 1, last = nil, units = {}, units_t = -1e9, tracks = {}, mti = 0, pod = nil,
	stat = {swept = 0, masked = 0, slow = 0, hit = 0}, log_t = -1e9, lines = 0,
}
local function rdr_log(text)
	if RDR.lines > 400 then return end
	RDR.lines = RDR.lines + 1
	local f = io.open(lfs.writedir() .. "Logs/F-117A_radar.log", "a")
	if f then f:write(os.date("%H:%M:%S "), text, "\n"); f:close() end
end
local function rdr_reset()
	RDR.last, RDR.units, RDR.units_t, RDR.tracks = nil, {}, -1e9, {}
	RDR.az, RDR.dir = -math.rad(GR_SECTOR_DEG or 60), 1
end
local function rdr_units(t)
	local ok, objs = pcall(LoGetWorldObjects, "units")
	if not ok or type(objs) ~= "table" then return end
	local old, new, count, total = RDR.units, {}, 0, 0
	for id, o in pairs(objs) do
		total = total + 1
		local kind = type(o) == "table" and type(o.Type) == "table" and o.Type.level1
		local p = type(o) == "table" and o.Position
		if (kind == 2 or kind == 3) and type(p) == "table" and p.x and p.z then      -- 2 ground, 3 navy
			local was = old[id]
			local speed = nil                                -- unknown until seen twice
			if was and t > was.t then speed = math.sqrt((p.x - was.x) ^ 2 + (p.z - was.z) ^ 2) / (t - was.t) end
			new[id] = {x = p.x, y = p.y or 0, z = p.z, t = t, speed = speed}
			count = count + 1
		end
	end
	RDR.units = new
	if t - RDR.log_t >= 15 then
		RDR.log_t = t
		local s = RDR.stat
		rdr_log(string.format("t %.0f: %d objects, %d ground / navy; since the last line: %d swept in range, %d behind terrain, %d not moving (MTI %d), %d detected",
			t, total, count, s.swept, s.masked, s.slow, RDR.mti, s.hit))
		RDR.stat = {swept = 0, masked = 0, slow = 0, hit = 0}
	end
end
-- line of sight from the jet to just above the unit, against the terrain every 150 m or so
local function rdr_visible(me, u, dist)
	if not LoGetAltitude then return true end
	local x0, y0, z0 = me.Position.x, me.Position.y or 0, me.Position.z
	local n = math.min(150, math.floor(dist / 150))
	for k = 1, n - 1 do
		local f = k / n
		if (1 - f) * dist < 100 then break end
		local h = LoGetAltitude(x0 + (u.x - x0) * f, z0 + (u.z - z0) * f)
		if h and h > y0 + (u.y + 4 - y0) * f then return false end
	end
	return true
end
local function rdr_noise(sd)                             -- normally distributed
	return sd * math.sqrt(-2 * math.log(1 - math.random() * 0.999999)) * math.cos(2 * math.pi * math.random())
end
-- The pod goes back to the centre by itself when its lock reaches the gimbal limit (flight logs 2026-11-30:
-- the point is lost at 32-35 deg off the nose), and on the return-to-centre switch / key. It reports nothing
-- then, so the reticle is put (dimmed) where a centred pod looks: straight ahead, 9 deg below the nose.
local POD_C = {AZ = math.rad(28), EL_UP = math.rad(11), EL_DOWN = math.rad(-72),   -- last point beyond these: gimbal
               DEPRESSION = 0.1571}
-- direction of a world point from the jet, relative to the aircraft's own axes
local function pod_body_angles(me, p)
	local h, th, ph = tonumber(me.Heading) or 0, tonumber(me.Pitch) or 0, tonumber(me.Bank) or 0
	local dx, dy, dz = p.x - me.Position.x, p.y - (me.Position.y or 0), p.z - me.Position.z
	local f, r = dx * math.cos(h) + dz * math.sin(h), -dx * math.sin(h) + dz * math.cos(h)
	local f2, u2 = f * math.cos(th) + dy * math.sin(th), -f * math.sin(th) + dy * math.cos(th)
	local r3, u3 = r * math.cos(ph) - u2 * math.sin(ph), r * math.sin(ph) + u2 * math.cos(ph)
	return math.atan2(r3, f2), math.atan2(u3, math.sqrt(f2 * f2 + r3 * r3))
end
-- how far ahead (m) a centred pod meets the ground (level ground at the height below the jet)
local function pod_centre_range(me)
	local agl = LoGetAltitudeAboveGroundLevel and LoGetAltitudeAboveGroundLevel()
	if not agl and LoGetAltitude then agl = (me.Position.y or 0) - (LoGetAltitude(me.Position.x, me.Position.z) or 0) end
	local down = POD_C.DEPRESSION - (tonumber(me.Pitch) or 0)
	if down < 0.005 then return 1e6 end                       -- looking at the sky: the far edge
	return math.max(0, agl or 0) / math.tan(down)
end
local function send_radar(me)
	if not GR_EXP_BASE or type(me and me.Position) ~= "table" then return end
	local t = LoGetModelTime and LoGetModelTime() or 0
	-- the TV pod's point, remembered (also while the page is not shown)
	local live = false
	if tcn_param("F117_PODS_SW") > 0.5 and tcn_param("F117_ICS_SW") < 0.5 then
		local p = slew_pod_point()
		if p then
			RDR.pod, live = p, true
			local az, el = pod_body_angles(me, p)
			RDR.edge = math.abs(az) > POD_C.AZ or el > POD_C.EL_UP or el < POD_C.EL_DOWN
			RDR.live_t, RDR.centred = t, false
		end
	end
	if tcn_param("F117_POD_CENTER_SW") > 0.5 then RDR.centre_t = t end
	if not live and not RDR.centred then
		-- lost at the gimbal limit, or the return-to-centre switch (with no point, or just before losing it)
		local switched = RDR.centre_t and (not RDR.live_t or RDR.centre_t >= RDR.live_t - 1.5)
		if RDR.edge or switched then
			RDR.centred = true
			rdr_log("pod: back to the centre (" .. (switched and "return-to-centre switch" or "gimbal limit") .. ")")
		end
	end
	if tcn_param("F117_GR_ON") < 0.5 then
		if RDR.last then rdr_reset() end
		return
	end
	local B = GR_EXP_BASE
	local range = math.max(1, tcn_param("F117_GR_RANGE")) * 1852
	local mti = math.floor(tcn_param("F117_GR_MTI") + 0.5)
	if mti ~= RDR.mti then RDR.mti, RDR.tracks = mti, {} end
	local allowed = LoGetWorldObjects ~= nil and (not LoIsObjectExportAllowed or LoIsObjectExportAllowed())
	if not allowed then
		if RDR.lines == 0 then rdr_log("object export is not allowed here (server setting)") end
		LoSetCommand(B + 2, 2)
		LoSetCommand(B + 3, 0)
		LoSetCommand(B, 0)
		return
	end
	local lim = math.rad(GR_SECTOR_DEG)
	if not RDR.last then rdr_reset(); RDR.last = t end
	if t - RDR.units_t >= RDR.REFRESH then RDR.units_t = t; rdr_units(t) end
	-- move the beam and look at what it passed
	local dt = math.max(0, math.min(0.5, t - RDR.last))
	RDR.last = t
	local from = RDR.az
	local to = from + RDR.dir * 2 * lim / RDR.SWEEP_S * dt
	if to >= lim then to, RDR.dir = lim, -1 elseif to <= -lim then to, RDR.dir = -lim, 1 end
	RDR.az = to
	local lo, hi = math.min(from, to), math.max(from, to)
	local h = tonumber(me.Heading) or 0
	for id, u in pairs(RDR.units) do
		local dx, dz = u.x - me.Position.x, u.z - me.Position.z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist <= range and dt > 0 then
			local rel = wrap_pi(math.atan2(dz, dx) - h)
			if rel > lo - 1e-6 and rel <= hi + 1e-6 then
				local s = RDR.stat
				s.swept = s.swept + 1
				if mti == 1 and (u.speed or 0) < RDR.MTI_MS then s.slow = s.slow + 1
				elseif not rdr_visible(me, u, dist) then s.masked = s.masked + 1
				else
					s.hit = s.hit + 1
					local brg = math.atan2(dz, dx) + rdr_noise(RDR.AZ_ERR)
					local d = dist + rdr_noise(RDR.RANGE_ERR)
					RDR.tracks[id] = {x = me.Position.x + d * math.cos(brg), z = me.Position.z + d * math.sin(brg), t = t}
				end
			end
		end
	end
	-- the contacts still on the screen
	local list = {}
	for id, c in pairs(RDR.tracks) do
		local age = t - c.t
		if age > RDR.FADE[3] or age < 0 then
			RDR.tracks[id] = nil
		else
			local right, ahead = nose_frame(me, c.x, c.z)
			local d = math.sqrt(right * right + ahead * ahead)
			if d <= range and math.abs(math.atan2(right, ahead)) <= lim then
				local level = (age <= RDR.FADE[1]) and 3 or (age <= RDR.FADE[2]) and 2 or 1
				list[#list + 1] = {right / range, ahead / range, level, d}
			end
		end
	end
	table.sort(list, function(a, b) if a[3] ~= b[3] then return a[3] > b[3] end return a[4] < b[4] end)
	local n = math.min(#list, GR_MAX)
	for i = 1, n do
		local b = B + 10 + 3 * (i - 1)
		LoSetCommand(b, list[i][1])
		LoSetCommand(b + 1, list[i][2])
		LoSetCommand(b + 2, list[i][3])
	end
	LoSetCommand(B + 1, RDR.az)
	LoSetCommand(B + 2, 1)
	if RDR.pod or RDR.centred then
		local right, ahead
		if RDR.centred then right, ahead = 0, math.min(pod_centre_range(me), 2 * range)
		else right, ahead = nose_frame(me, RDR.pod.x, RDR.pod.z) end
		LoSetCommand(B + 4, right / range)
		LoSetCommand(B + 5, ahead / range)
		LoSetCommand(B + 3, live and 1 or 2)
		-- DIAGNOSTIC (2026-11-30, reticle sideways movement): what is sent, once a second
		if live and t - (RDR.pod_t or -1e9) >= 1 then
			RDR.pod_t = t
			rdr_log(string.format("pod: %.1f deg off the nose, %.1f km, range scale %.0f nm -> sent right %.4f ahead %.4f",
				math.deg(math.atan2(right, ahead)), math.sqrt(right * right + ahead * ahead) / 1000, range / 1852, right / range, ahead / range))
		end
	else
		LoSetCommand(B + 3, 0)
	end
	LoSetCommand(B, n)                                       -- last: "this update is complete"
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
	pcall(send_navdest, me)
	pcall(send_navname, me)
	pcall(send_pod, me)
	pcall(send_ets, me, emitters)
	pcall(send_tdc)
	pcall(send_terrain, me)
	pcall(send_tacan, me)
	pcall(send_ils, me)
	pcall(send_str, me)
	pcall(send_sp_map, me)
	pcall(send_tcn_map, me, LoGetModelTime and LoGetModelTime() or 0)
	pcall(slew_poll)
	local ok, err = pcall(send_radar, me)
	if not ok and RDR.lines < 20 then rdr_log("error: " .. tostring(err)) end
	pcall(log_tvpod, me)
end

-- chain onto whatever other export scripts (Tacview, SRS, ...) defined
local prev_after = LuaExportAfterNextFrame
local prev_stop  = LuaExportStop

function _G.LuaExportAfterNextFrame()
	if prev_after then prev_after() end
	local t = LoGetModelTime and LoGetModelTime() or 0
	local ok, err = pcall(slew_frame, t)
	if not ok then
		pcall(slew_stop, "error: " .. tostring(err))
		SLEW.run = nil
	end
	if t >= next_t then
		next_t = t + PERIOD
		-- (2026-11-30) fetch the cockpit parameter handles afresh each update: the export state lives as long as
		-- the mission, but a respawn builds a new cockpit and handles kept from the old one read nothing (STR,
		-- TACAN, ILS, pod slew dead after a new slot)
		TCN.h = {}
		pcall(send)
	end
end

function _G.LuaExportStop()
	if prev_stop then prev_stop() end
	next_t = 0
	active = false
	SLEW.run, SLEW.seen = nil, 0
	rdr_reset()
	RDR.pod, RDR.log_t, RDR.pod_t = nil, -1e9, nil
	RDR.edge, RDR.centred, RDR.live_t, RDR.centre_t = nil, nil, nil, nil
	TCNMAP.list, TCNMAP.next_t, TCNMAP.retry_t = nil, 0, 0
	NAVINFO.radio, NAVINFO.tcn, NAVINFO.ils, NAVINFO.key = nil, nil, nil, nil
	map_rwys, map_retry_t, map_next_t = nil, 0, 0   -- the next mission may be on another map
end
