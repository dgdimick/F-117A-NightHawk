-------------------------------------------------------------------------------
-- FUEL page figures (dofile'd by STORES/stores.lua; drawn by STORES/indicator/page.lua page 1).
-- Published as F117_FUEL_* parameters. Weights in lb. Speed is the TRUE airspeed (wind not counted).
-- FLOW is measured from the change of the fuel weight over the last FLOW_WINDOW s (the engine sensors
-- are only used until FLOW_MIN s are on record, e.g. at the start or after refuelling).
-- Buttons (stores.lua): JKR- / JKR+ joker, RST resets USED. Bingo is MFDB.bingo (stores.lua).
-------------------------------------------------------------------------------
local KG_TO_LB, MS_TO_KT = 2.204623, 1.943844
local FLOW_WINDOW, FLOW_MIN = 20, 10      -- s
local RISE_KG   = 2                       -- a rise of more than this in 1 s = fuel coming in
local REF_HOLD  = 10                      -- s the REFUEL line stays after the last rise
local MOVING    = 50                      -- m/s: range, economy and arrival fuel need at least this
local MIN_PPH   = 200                     -- below this flow, times and range are not shown

FUEL = {joker = JOKER_INIT_LB, used = 0, samples = {}, flew = false, next_t = 3, prev = nil,
        ref = nil, h = {}}

local function set(n, v)
	local h = FUEL.h[n]
	if not h then h = get_param_handle("F117_FUEL_" .. n); FUEL.h[n] = h end
	h:set(v)
end
-- a value with its "valid" flag (F117_FUEL_<n>_V)
local function show(n, v, ok, top)
	set(n .. "_V", ok and 1 or 0)
	set(n, ok and math.max(0, math.min(top, v)) or 0)
end

function FUEL.press(what)
	if what == "RST" then
		FUEL.used = 0
		set("USED", 0)
	else
		local step = (what == "JKR+") and BINGO_STEP_LB or -BINGO_STEP_LB
		FUEL.joker = math.max(BINGO_MIN_LB, math.min(BINGO_MAX_LB, FUEL.joker + step))
		set("JOKER", FUEL.joker)
	end
end

-- once a second: burned fuel, incoming fuel and the flow record
local function sample(t, kg)
	local d = (FUEL.prev or kg) - kg
	FUEL.prev = kg
	local r = FUEL.ref
	if d < -RISE_KG then
		if not r then r = {got = 0, rises = {}}; FUEL.ref = r end
		r.got, r.last = r.got - d, t
		r.rises[#r.rises + 1] = {t = t, kg = -d}
		FUEL.samples = {}
	else
		if d > 0 then FUEL.used = FUEL.used + d * KG_TO_LB end
		FUEL.samples[#FUEL.samples + 1] = {t = t, kg = kg}
		while t - FUEL.samples[1].t > FLOW_WINDOW do table.remove(FUEL.samples, 1) end
	end
	if r and t - r.last > REF_HOLD then FUEL.ref = nil end
end

-- nearest airfield from the MAP data: distance (nm) and its label (character numbers). Only one runway
-- of an airfield carries the label, so an unlabelled one borrows it from a neighbour within 5 km.
local function nearest(map)
	local best, bd
	for i = 1, math.min(map.n, MAP_RWY_MAX) do
		local r = map.rwy[i]
		local d = r.right * r.right + r.ahead * r.ahead
		if not bd or d < bd then best, bd = r, d end
	end
	if not best then return nil end
	local name = best.name
	if (name[1] or 0) == 0 then
		for i = 1, math.min(map.n, MAP_RWY_MAX) do
			local r = map.rwy[i]
			local dx, dy = r.right - best.right, r.ahead - best.ahead
			if (r.name[1] or 0) > 0 and dx * dx + dy * dy < 25e6 then name = r.name break end
		end
	end
	return math.sqrt(bd) / 1852, name
end

-- d: t, kg, sensor_flow (kg/s), tas (m/s), ralt (m), full_kg, bingo (lb), nav (route data), nav_live,
--    map (runway data), map_live
function FUEL.update(d)
	local t, kg = d.t, d.kg
	if kg > 0 and t >= FUEL.next_t then
		FUEL.next_t = t + 1
		sample(t, kg)
	end
	-- USED counts from takeoff
	if not FUEL.flew and d.tas > 60 and d.ralt > 20 then FUEL.flew, FUEL.used = true, 0 end

	local flow = d.sensor_flow
	local first = FUEL.samples[1]
	local last = FUEL.samples[#FUEL.samples]
	if first and last.t - first.t >= FLOW_MIN and first.kg > last.kg then
		flow = (first.kg - last.kg) / (last.t - first.t)
	end
	local lb, pph = kg * KG_TO_LB, flow * 3600 * KG_TO_LB
	local kt = d.tas * MS_TO_KT
	local burning, moving = pph > MIN_PPH, d.tas > MOVING
	local cruise = burning and moving

	set("TOT", lb)
	set("PCT", kg / d.full_kg * 100)
	set("FLOW", pph)
	show("END", burning and lb / pph * 60 or 0, burning, 999)
	show("TTB", burning and (lb - d.bingo) / pph * 60 or 0, burning, 999)
	show("RNG", cruise and (lb - d.bingo) / pph * kt or 0, cruise, 9999)
	show("ECO", cruise and kt / pph * 1000 or 0, cruise, 99.9)
	set("USED", FUEL.used)
	set("JOKER", FUEL.joker)
	set("WARN", (lb < FUEL.joker and lb >= d.bingo) and 1 or 0)

	-- fuel left on reaching the waypoint being flown to
	local wp_dist
	if d.nav_live and (d.nav.cur or 0) > 0 then
		for i = 1, math.min(d.nav.n, NAV_MAX) do
			if d.nav.num[i] == d.nav.cur then wp_dist = d.nav.dist[i] / 10 end       -- sent as nm x 10
		end
	end
	set("WP_V", wp_dist and 1 or 0)
	set("WP_NUM", wp_dist and d.nav.cur or 0)
	show("WPF", (wp_dist and cruise) and lb - pph * wp_dist / kt or 0, wp_dist ~= nil and cruise, 999999)

	local dist, name
	if d.map_live then dist, name = nearest(d.map) end
	set("HOME_V", dist and 1 or 0)
	set("HOME_NM", dist and math.min(999, dist) or 0)
	for k = 1, MAP_NAME_LEN do set("HOME_C" .. k, name and name[k] or 0) end
	show("HOMEF", (dist and cruise) and lb - pph * dist / kt or 0, dist ~= nil and cruise, 999999)

	local r = FUEL.ref
	set("REF_V", r and 1 or 0)
	if r then
		local sum = 0
		for i = #r.rises, 1, -1 do
			if t - r.rises[i].t >= 10 then break end
			sum = sum + r.rises[i].kg
		end
		local span = math.max(1, math.min(10, t - r.rises[1].t + 1))
		set("REF_LB", r.got * KG_TO_LB)
		set("REF_RATE", sum / span * 60 * KG_TO_LB)             -- lb per minute
	end

	-- bar: full = the jet's full fuel (as the percentage; this jet has no external tanks). The most fuel seen
	-- is not used: more than full is reported at the spawn, which left a full jet's bar at 74 % (2026-12-01).
	local full = d.full_kg * KG_TO_LB
	set("BAR", math.min(1, lb / full) * FUEL_BAR_SEGS)
	set("BAR_BINGO", math.min(1, d.bingo / full) * (FUEL_BAR_Y1 - FUEL_BAR_Y0))
	set("BAR_JOKER", math.min(1, FUEL.joker / full) * (FUEL_BAR_Y1 - FUEL_BAR_Y0))
end
