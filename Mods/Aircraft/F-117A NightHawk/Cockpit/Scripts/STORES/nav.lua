-------------------------------------------------------------------------------
-- NAV page figures and buttons (table NAVP; dofile'd by STORES/stores.lua, drawn by
-- STORES/indicator/nav_page.lua). Published as <prefix>NAVP_* parameters. The same file in the B-1B and
-- F-117A mods: MAP_PREFIX and NAV_* in stores_defs.lua differ.
-- Mode: 0 not reported, 1 ROUTE, 2 RETURN, 3 LANDING, 4 OFF (the avionics' mode, LoGetNavigationInfo through
-- the export bridge). In RETURN / LANDING the destination, its runway and the airfield's details come from the
-- bridge (NAV_DEST_BASE, NAV_INFO_BASE); otherwise the destination is the waypoint flown to.
-- Approach needles: the ILS where the mod has it (NAV_HAS_ILS, HUD/hud.lua), else an ESTIMATE from the runway's
-- centre and the approach course (3 degree glidepath to a point NAV_AIM_BACK m short of the centre, radar altitude).
-------------------------------------------------------------------------------
local PX = MAP_PREFIX
local MS_TO_KT, M_TO_FT, KG_TO_LB = 1.943844, 3.280840, 2.204623
local MOVING = 50                     -- m/s: times and arrival fuel need at least this

NAVP = {h = {}, dest = {t = -100, ok = 0}, inbuf = {}, now = 0,
        info = {t = -100, ok = 0}, infobuf = {},
        mode = 0, info_on = false, mins = NAV_MIN_INIT,
        pick = nil,          -- runway end chosen with RWY: 1 / 2, nil = the one nearest the heading
        crs = nil,           -- approach course set by hand (CRS+ / CRS-), nil = from the runway
        place = nil,         -- the airfield those two belong to
        course = nil}

local function set(n, v)
	local h = NAVP.h[n]
	if not h then h = get_param_handle(PX .. "NAVP_" .. n); NAVP.h[n] = h end
	h:set(v)
end
local function get(n) return tonumber(get_param_handle(PX .. n):get()) or 0 end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function wrap(a) return (a + 180) % 360 - 180 end
local function round(v) return math.floor(v + 0.5) end

function NAVP.init(dev)
	for k = 0, NAV_INFO_N do dev:listen_command(NAV_INFO_BASE + k) end
end

-- bridge: the destination (k = command - NAV_DEST_BASE; 0 comes last: 1 = valid)
function NAVP.data(k, v)
	if k == 0 then
		local d, b = NAVP.dest, NAVP.inbuf
		d.t, d.ok = NAVP.now, math.floor((v or 0) + 0.5)
		d.right, d.ahead, d.rright, d.rahead = b[1] or 0, b[2] or 0, b[3] or 0, b[4] or 0
		d.axis, d.c1, d.c2 = b[5] or -1, math.floor((b[6] or 0) + 0.5), math.floor((b[7] or 0) + 0.5)
	else
		NAVP.inbuf[k] = v
	end
end

-- bridge: details of the destination airfield (NAV_INFO_BASE, stores_defs.lua). true if the command was one
function NAVP.command(command, value)
	local k = command - NAV_INFO_BASE
	if k < 0 or k > NAV_INFO_N then return false end
	if k == 0 then
		local I, b = NAVP.info, NAVP.infobuf
		I.t, I.ok = NAVP.now, round(value or 0)
		I.len, I.elev, I.vhf, I.uhf, I.tcn = b[1] or 0, b[2] or -99999, b[3] or 0, b[4] or 0, round(b[5] or 0)
		I.ils = {}
		for i = 0, 1 do
			local khz = round(b[6 + 2 * i] or 0)
			if khz > 0 then I.ils[#I.ils + 1] = {khz = khz, course = b[7 + 2 * i] or 0} end
		end
	else
		NAVP.infobuf[k] = value
	end
	return true
end

local function info_live() return NAVP.info.ok >= 1 and NAVP.now - NAVP.info.t < 3 end

-- a press of a NAV page bezel button; what = the entry in NAV_OSB
function NAVP.press(what)
	local mode = NAVP.mode
	local arriving = mode == 2 or mode == 3
	if what == "MODE" then
		pcall(dispatch_action, nil, NAV_CMD_MODE)
	elseif (what == "NEXT" or what == "PREV") and (mode == 1 or arriving) then
		pcall(dispatch_action, nil, (what == "NEXT") and NAV_CMD_NEXT or NAV_CMD_PREV)
	elseif not arriving then
		return                                          -- the rest work in RETURN and LANDING only
	elseif what == "INFO" then
		NAVP.info_on = not NAVP.info_on
	elseif what == "RWY" then
		if NAVP.crs then NAVP.crs = nil                 -- back from the hand-set course to the runway
		elseif NAVP.sel and NAVP.sel > 0 then NAVP.pick = 3 - NAVP.sel end
	elseif what == "CRS+" or what == "CRS-" then
		local base = NAVP.crs or NAVP.course or NAVP.hdg or 0
		local step = (what == "CRS+") and NAV_CRS_STEP or -NAV_CRS_STEP
		-- to the next whole step in that direction
		local k = base / NAV_CRS_STEP
		k = (step > 0) and math.floor(k + 0.01) + 1 or math.ceil(k - 0.01) - 1
		NAVP.crs = (k * NAV_CRS_STEP) % 360
	elseif what == "MIN+" or what == "MIN-" then
		local step = (what == "MIN+") and NAV_MIN_STEP or -NAV_MIN_STEP
		NAVP.mins = clamp(NAVP.mins + step, 0, NAV_MIN_MAX)
	end
end

-- estimated approach speed (kt) for the present weight: empty + fuel + what is on the stations
local function approach_speed(kg, stores, live)
	local mass = NAV_EMPTY_KG + kg
	if stores and live then
		for i = 1, math.min(stores.n, STORES_MAX) do
			local label = STORES_LABELS[stores.lbl[i]]
			if label and stores.cnt[i] > 0 then
				mass = mass + stores.cnt[i] * (NAV_STORE_KG[label[2]] or NAV_STORE_KG_OTHER)
			end
		end
	end
	return NAV_APP_KT * math.sqrt(mass / NAV_APP_REF_KG)
end

-- d: t, read, hdg (true, deg), kg, nav (route data), nav_live, stores, stores_live
function NAVP.update(d)
	local t, read, nav = d.t, d.read, d.nav
	NAVP.now = t
	local hdg = d.hdg or 0
	NAVP.hdg = hdg
	local tas = read("getTrueAirSpeed")
	local kt, moving = tas * MS_TO_KT, tas > MOVING
	local lb, pph = d.kg * KG_TO_LB, get("FUEL_FLOW")
	local ralt = read("getRadarAltitude") * M_TO_FT
	local mode = 0
	if d.nav_live and nav.info_t and t - nav.info_t < 2 then
		mode = 4
		if nav.master == 1 and nav.sub and nav.sub >= 1 and nav.sub <= 3 then mode = nav.sub end
	end
	NAVP.mode = mode
	local arriving = mode == 2 or mode == 3
	set("MODE", mode)
	set("LINK", d.nav_live and 1 or 0)

	-- the route: the current waypoint's row, and for each one from there on the distance along the route
	local n = d.nav_live and math.min(nav.n, NAV_MAX) or 0
	local cur
	for i = 1, n do if nav.num[i] == nav.cur then cur = i end end
	local along, total = {}, nil
	if cur then
		along[cur] = nav.dist[cur] / 10
		for i = cur + 1, n do
			local dx, dy = nav.right[i] - nav.right[i - 1], nav.ahead[i] - nav.ahead[i - 1]
			along[i] = along[i - 1] + math.sqrt(dx * dx + dy * dy) / 1852
		end
		total = along[n]
	end
	for i = 1, NAV_MAX do
		local on = i <= n
		local function row(name, v) set(name .. i, v) end
		row("ON", on and 1 or 0)
		row("CUR", (on and i == cur) and 1 or 0)
		row("NUM", on and nav.num[i] or 0)
		row("BRG", on and nav.brg[i] or 0)
		row("NM", on and (nav.dist[i] / 10) or 0)
		local timed = on and along[i] ~= nil and moving
		row("TV", timed and 1 or 0)
		row("MIN", timed and math.min(999, along[i] / kt * 60) or 0)
		row("LB", timed and math.max(0, lb - pph * along[i] / kt) or 0)
	end
	set("TOT_V", total and 1 or 0)
	set("TOT_NM", total or 0)
	set("TOT_TV", (total and moving) and 1 or 0)
	set("TOT_MIN", (total and moving) and math.min(999, total / kt * 60) or 0)

	-- destination: kind 1 = waypoint, 2 = airfield, 0 = none
	local dest = NAVP.dest
	local field = arriving and dest.ok >= 1 and t - dest.t < 3
	local kind, dist, rel = 0, 0, 0
	if field then
		kind = 2
		dist = math.sqrt(dest.right ^ 2 + dest.ahead ^ 2) / 1852
		rel = math.deg(math.atan2(dest.right, dest.ahead))
	elseif cur then
		kind = 1
		dist, rel = nav.dist[cur] / 10, wrap(nav.brg[cur] - hdg)
	end
	set("KIND", kind)
	set("WPNUM", cur and nav.num[cur] or 0)
	set("BRG", math.floor(hdg + rel + 0.5) % 360)
	set("DIST", dist)
	local timed = kind > 0 and moving
	local minutes = timed and dist / kt * 60 or 0
	set("TV", timed and 1 or 0)
	set("MIN", math.min(999, minutes))
	set("ARRLB", timed and math.max(0, lb - pph * minutes / 60) or 0)
	local turn = 0
	if kind > 0 then turn = (math.abs(rel) < 3) and 3 or (rel < 0 and 1 or 2) end
	set("TURN", turn)
	set("TURNDEG", math.floor(math.abs(rel) + 0.5))

	-- airfield: its code as on the MAP page (the destination's map label), then the full name if the mod's
	-- bridge sends one: "ENEV EVENES". Up to NAV_NAME_LEN characters (0 = a space).
	local text, full = {}, {}
	for k = 1, 12 do
		local v = (nav.nm and nav.nm[math.floor((k + 1) / 2)]) or 0
		full[k] = (k % 2 == 1) and math.floor(v / 40) or v % 40
	end
	if field then
		local lab = {math.floor(dest.c1 / 40), dest.c1 % 40, math.floor(dest.c2 / 40), dest.c2 % 40}
		local same = true                              -- the name starts with the code: show the name only
		for k = 1, 4 do
			if lab[k] > 0 then
				text[#text + 1] = lab[k]
				if lab[k] ~= full[k] then same = false end
			end
		end
		if full[1] > 0 then
			if same or #text == 0 then text = {} else text[#text + 1] = 0 end
			for k = 1, 12 do text[#text + 1] = full[k] end
		end
	end
	local len = 0                                  -- characters used (the page centres the line)
	for k = 1, NAV_NAME_LEN do
		local c = text[k] or 0
		if c > 0 then len = k end
		set("C" .. k, c)
	end
	set("NAMED", len > 0 and 1 or 0)
	set("NAMELEN", len)

	-- runway: its two directions and the approach course: set by hand, else the end chosen with RWY, else the
	-- one nearest the heading. A different airfield forgets both.
	local axis = (field and dest.axis >= 0) and dest.axis % 180 or nil
	if field then
		local place = string.format("%d/%d/%d", dest.c1, dest.c2, round(dest.axis))
		if NAVP.place ~= place then
			if NAVP.place then NAVP.pick, NAVP.crs = nil, nil end
			NAVP.place = place
		end
	end
	local course, sel = nil, 0
	if axis then
		sel = NAVP.pick or ((math.abs(wrap(hdg - axis)) > 90) and 2 or 1)
		course = (sel == 1) and axis or axis + 180
	end
	if arriving and NAVP.crs then course, sel = NAVP.crs, 0 end
	NAVP.course, NAVP.sel = course, sel
	set("RWY_V", axis and 1 or 0)
	set("RWY_A", axis and math.floor(axis + 0.5) % 360 or 0)
	set("RWY_B", axis and math.floor(axis + 180.5) % 360 or 0)
	set("RWY_SEL", sel)
	set("MAN", (arriving and NAVP.crs) and 1 or 0)
	set("CRS_V", course and 1 or 0)
	set("CRS", course and math.floor(course + 0.5) % 360 or 0)

	-- wind along and across the approach course (the export bridge's figures, STORES/map.lua)
	local from, wkt = MAPP.wind(t)
	local windy = course ~= nil and from ~= nil
	set("WIND_V", windy and 1 or 0)
	if windy then
		local a = math.rad(wrap(from - course))
		local head, cross = wkt * math.cos(a), wkt * math.sin(a)
		set("TAIL", (head <= -0.5) and 1 or 0)
		set("HEAD", math.abs(head))
		set("XWIND", math.abs(cross))
		set("XSIDE", (cross >= 0.5) and 2 or (cross <= -0.5) and 1 or 0)       -- 1 from the left, 2 from the right
	end

	-- approach needles: offsets of the beam from the centre (screen units), where to fly
	local lat, gs, src = nil, nil, 0
	if NAV_HAS_ILS and get("NAV_ILS") >= 1 then
		src = 1
		lat = -get("NAV_ILS_DEV")
		if get("NAV_ILS") >= 2 then gs = -get("NAV_ILS_GS") end
	elseif course and field then
		local rd = math.sqrt(dest.rright ^ 2 + dest.rahead ^ 2)
		local off = math.rad(wrap(hdg + math.deg(math.atan2(dest.rright, dest.rahead)) - course))
		local go, cross = rd * math.cos(off) - NAV_AIM_BACK, rd * math.sin(off)
		if go > 100 and go < 37000 then
			local a = math.deg(math.atan2(cross, go))
			if math.abs(a) < 30 then
				src = 2
				lat = a
				gs = 3 - math.deg(math.atan2(ralt / M_TO_FT, go))          -- high: the path is below
			end
		end
	end
	set("SRC", src)
	set("LAT_V", lat and 1 or 0)
	set("GS_V", gs and 1 or 0)
	local x = lat and clamp(lat / NAV_LOC_FS, -1, 1) or 0
	local y = gs and clamp(gs / NAV_GS_FS, -1, 1) or 0
	set("LAT_X", x * NAV_APP_HALF)
	set("GS_Y", y * NAV_APP_HALF)

	-- aircraft state
	local vv = read("getVerticalVelocity")
	set("RALT", ralt)
	set("IAS", read("getIndicatedAirSpeed") * MS_TO_KT)
	set("VS", math.floor(vv * M_TO_FT * 6 + 0.5) * 10)
	set("APP", approach_speed(d.kg, d.stores, d.stores_live))
	local gear, flaps = get("ST_GEAR"), get("ST_FLAPS")

	-- airfield details (INFO)
	local I = NAVP.info
	local have = arriving and info_live()
	set("INFO", (arriving and NAVP.info_on) and 1 or 0)
	set("I_OK", have and 1 or 0)
	set("I_LEN_V", (have and I.len > 0) and 1 or 0)
	set("I_LEN", have and I.len or 0)
	set("I_ELEV_V", (have and I.elev > -9999) and 1 or 0)
	set("I_ELEV", have and I.elev or 0)
	set("I_VHF_V", (have and I.vhf > 0) and 1 or 0)
	set("I_VHF", have and I.vhf / 1000 or 0)
	set("I_UHF_V", (have and I.uhf > 0) and 1 or 0)
	set("I_UHF", have and I.uhf / 1000 or 0)
	set("I_TCN_V", (have and I.tcn > 0) and 1 or 0)
	set("I_TCN", have and I.tcn or 0)
	for i = 1, 2 do
		local l = have and I.ils[i] or nil
		set("I_ILS" .. i .. "_V", l and 1 or 0)
		set("I_ILS" .. i, l and l.khz / 1000 or 0)
		set("I_ILS" .. i .. "_CRS", l and round(l.course) % 360 or 0)
	end

	-- decision height: a flashing MINIMUMS while descending through it with the gear down
	set("MINS", NAVP.mins)
	local below = arriving and NAVP.mins > 0 and gear >= 1.5 and ralt <= NAVP.mins and ralt > NAV_MIN_GROUND and vv < 0.5

	-- next step: 1 follow waypoint, 2 no waypoint, 3 fly to the airfield, 4 select landing, 5 lower gear,
	-- 6 flaps down, 7 line up, 8 too high, 9 too low, 10 on approach, 11 select NAV, 12 no route data,
	-- 13 waiting for the destination; 16 minimums
	local hint
	if not d.nav_live then hint = 12
	elseif mode == 4 then hint = 11
	elseif mode == 2 then hint = (not field) and 13 or (dist < 10 and 4 or 3)
	elseif mode == 3 then
		if gear < 1.5 then hint = 5
		elseif flaps < 1.5 then hint = 6
		elseif lat and math.abs(x) > 0.4 then hint = 7
		elseif gs and y < -0.5 then hint = 8
		elseif gs and y > 0.5 then hint = 9
		elseif lat then hint = 10
		else hint = 13 end
	else hint = cur and 1 or 2 end
	if below then hint = (t % 0.8 < 0.5) and 16 or 0 end
	set("HINT", hint)

	-- which button labels are boxed
	set("BOX_INFO", (arriving and NAVP.info_on) and 1 or 0)
end
