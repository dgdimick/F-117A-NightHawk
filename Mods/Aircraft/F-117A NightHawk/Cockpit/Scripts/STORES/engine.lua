-------------------------------------------------------------------------------
-- ENGINE page figures and buttons (table ENG; dofile'd by STORES/stores.lua, drawn by
-- STORES/indicator/engine_page.lua). Published as <prefix>ENG_* parameters, <name>_L / _R per side. The same
-- file in the B-1B and F-117A mods: MAP_PREFIX and ENG_* in stores_defs.lua differ.
-- RPM, turbine temperature and fuel flow are the sim's readings; oil, hydraulic pressure and nozzle position are
-- the mod's own estimates (SYSTEM). The sim reports a left and a right side only (B-1B: engines 1-2 / 3-4).
-- Views (ENG_VIEWS): 0 main, TRND graphs, TIME run times, LOG exceedances, CRZ economy, STRT start-up, SYS
-- systems, BIG large figures. A view's button opens it, pressing it again goes back to the main one.
-------------------------------------------------------------------------------
local PX = MAP_PREFIX
local KG_TO_LB = 2.204623
local SWEEP = 270                      -- dial: degrees from the bottom of the scale to the top
local BLINK = 0.4                      -- s on / s off of a flashing alert
local HOLD  = 2                        -- s a left / right difference must last to be flagged
local SIDES = {"L", "R"}

ENG = {h = {}, since = {}, view = 0, kg = false, bug = 0, last_t = nil,
       side = {L = {past = {}}, R = {past = {}}},
       trend = {next_t = 0, list = {}, drawn = nil},
       log = {list = {}, open = {}}}

local function set(n, v)
	local h = ENG.h[n]
	if not h then h = get_param_handle(PX .. "ENG_" .. n); ENG.h[n] = h end
	h:set(v)
end
local function get(name) return tonumber(get_param_handle(name):get()) or 0 end
local function round(v) return math.floor(v + 0.5) end

-- needle angle for a value (radians; the display turns anticlockwise for positive values)
local function needle(v, top)
	local f = math.max(0, math.min(1, v / top))
	return -math.rad(-SWEEP / 2 + f * SWEEP)
end

local function reset_peaks()
	for _, s in pairs(ENG.side) do s.pk_rpm, s.pk_tit = nil, nil end
end
local function reset_times()
	for _, s in pairs(ENG.side) do s.t_run, s.t_mil, s.t_ab, s.t_orpm, s.t_otit = 0, 0, 0, 0, 0 end
end
reset_times()

-- RST clears what is on the screen: the times, the log or the graphs in those views, otherwise the peaks
function ENG.reset()
	if ENG.view == ENG_VIEWS.TIME then reset_times()
	elseif ENG.view == ENG_VIEWS.LOG then ENG.log = {list = {}, open = {}}
	elseif ENG.view == ENG_VIEWS.TRND then ENG.trend = {next_t = 0, list = {}, drawn = nil}
	else reset_peaks() end
end

-- a press of an ENGINE page bezel button; what = the entry in ENG_OSB
function ENG.press(what)
	if ENG_VIEWS[what] then
		ENG.view = (ENG.view == ENG_VIEWS[what]) and 0 or ENG_VIEWS[what]
		ENG.trend.drawn = nil
	elseif what == "RST" then ENG.reset()
	elseif what == "UNIT" then ENG.kg = not ENG.kg
	elseif what == "BUG+" or what == "BUG-" then
		local step = (what == "BUG+") and 1 or -1
		if ENG.bug == 0 then
			if step < 0 then return end                       -- off stays off
			-- BUG+: the marker starts at the present RPM
			local now = math.max(ENG.side.L.rpm or 0, ENG.side.R.rpm or 0)
			ENG.bug = math.max(ENG_BUG_MIN, math.min(ENG_RPM_TOP, round(now)))
		else
			ENG.bug = ENG.bug + step
			if ENG.bug < ENG_BUG_MIN then ENG.bug = 0 end       -- below the lowest setting: off
			ENG.bug = math.min(ENG_RPM_TOP, ENG.bug)
		end
	end
end

-- 0 OFF, 1 START (spooling up), 2 STOP (spooling down), 3 IDLE, 4 RUN, 5 MIL, 6 AB
local function state(s, rpm, burner)
	local past = s.past
	past[#past + 1] = rpm
	if #past > 11 then table.remove(past, 1) end            -- about a second ago
	if rpm < 5 then return 0 end
	if burner then return 6 end
	if rpm < ENG_IDLE_MIN then return (rpm >= past[1]) and 1 or 2 end
	if rpm <= ENG_IDLE_MAX then return 3 end
	if rpm >= ENG_MIL_RPM then return 5 end
	return 4
end

local function burner(arg)
	if not ENG_HAS_AB or not get_aircraft_draw_argument_value then return false end
	local ok, v = pcall(get_aircraft_draw_argument_value, arg)
	return ok and type(v) == "number" and v > 0.05
end

-- the exceedance log: one entry per excursion, with the time it began and the worst value; it stays "open" until
-- the value has been good again for HOLD s
local function log_watch(t, side, kind, bad, value, worse)
	local key = side .. kind
	local e = ENG.log.open[key]
	if bad then
		if not e then
			e = {t = t, side = side, kind = kind, value = value}
			ENG.log.open[key] = e
			table.insert(ENG.log.list, 1, e)
			if #ENG.log.list > ENG_LOG_ROWS then table.remove(ENG.log.list) end
		elseif worse(value, e.value) then
			e.value = value
		end
		e.good_since = nil
	elseif e then
		e.good_since = e.good_since or t
		if t - e.good_since >= HOLD then ENG.log.open[key] = nil end
	end
end
local function higher(a, b) return a > b end
local function lower(a, b) return a < b end

local function draw_trend()
	local T = ENG.trend
	if T.drawn == #T.list .. "/" .. T.next_t then return end
	T.drawn = #T.list .. "/" .. T.next_t
	local W = ENG_TREND_BOX
	for _, g in ipairs(ENG_TREND_GRAPHS) do
		-- the scale fits the samples, at least g.span high, in whole steps
		local lo, hi = 1e9, -1e9
		for _, s in ipairs(T.list) do
			for _, side in ipairs(SIDES) do
				local v = s[g.key .. side]
				lo, hi = math.min(lo, v), math.max(hi, v)
			end
		end
		if hi < lo then lo, hi = 0, g.span end
		local mid = (lo + hi) / 2
		if hi - lo < g.span then lo, hi = mid - g.span / 2, mid + g.span / 2 end
		if lo < 0 then hi, lo = hi - lo, 0 end
		lo, hi = math.floor(lo / g.step) * g.step, math.ceil(hi / g.step) * g.step
		set("TR_" .. g.key .. "_LO", lo)
		set("TR_" .. g.key .. "_HI", hi)
		local first = ENG_TREND_N - #T.list          -- the newest sample is at the right
		for i = 1, ENG_TREND_N do
			local s = T.list[i - first]
			for _, side in ipairs(SIDES) do
				local p = string.format("TR_%s%s%d_", g.key, side, i)
				if s then
					set(p .. "X", W.x0 + (W.x1 - W.x0) * (i - 1) / (ENG_TREND_N - 1))
					set(p .. "Y", g.y0 + (g.y1 - g.y0) * (s[g.key .. side] - lo) / (hi - lo))
				end
				set(p .. "V", s and 1 or 0)
			end
		end
	end
end

-- STRT view: the next thing to do
local function start_cue(v)
	local up = {L = v.L.rpm >= ENG_IDLE_MIN, R = v.R.rpm >= ENG_IDLE_MIN}
	if not (up.L and up.R) then
		if ENG.side.L.state == 1 or ENG.side.R.state == 1 then return 5 end        -- starting
		if ENG_HAS_APU and get(PX .. "APU_READY") < 0.5 then
			return (get(PX .. "APU_SW") > 0.5) and 2 or 1
		end
		return up.L and 4 or 3
	end
	if ENG_HAS_APU then
		if get(PX .. "GEN_L_SW") < 0.5 then return 6 end
		if get(PX .. "GEN_R_SW") < 0.5 then return 7 end
		if get(PX .. "APU_SW") > 0.5 then return 8 end
	end
	return 9
end

local function minsec(name, seconds)
	local s = math.floor(seconds)
	set(name .. "_M", math.floor(s / 60))
	set(name .. "_S", s % 60)
end

-- t = time (s), read = sensor reader
function ENG.update(t, read)
	local dt = ENG.last_t and math.max(0, math.min(1, t - ENG.last_t)) or 0
	ENG.last_t = t
	local blink = math.floor(t / BLINK) % 2 == 0
	local flow = ENG.kg and (1 / KG_TO_LB) or 1                -- from lb to the chosen units
	local v = {
		L = {rpm = read("getEngineLeftRPM"), tit = read("getEngineLeftTemperatureBeforeTurbine"),
		     ff = read("getEngineLeftFuelConsumption") * 3600 * KG_TO_LB, arg = 28},
		R = {rpm = read("getEngineRightRPM"), tit = read("getEngineRightTemperatureBeforeTurbine"),
		     ff = read("getEngineRightFuelConsumption") * 3600 * KG_TO_LB, arg = 29},
	}
	local hyd_alert = false
	for _, side in ipairs(SIDES) do
		local e = v[side]
		local s = ENG.side[side]
		local oil, hyd = get(ENG_OIL_PARAM[side]), get(ENG_HYD_PARAM[side])
		local running = e.rpm >= ENG_IDLE_MIN
		s.rpm = e.rpm
		s.pk_rpm = math.max(s.pk_rpm or e.rpm, e.rpm)
		s.pk_tit = math.max(s.pk_tit or e.tit, e.tit)
		s.state = state(s, e.rpm, burner(e.arg))
		set("RPM_" .. side, e.rpm)
		set("TIT_" .. side, e.tit)
		set("RPMA_" .. side, needle(e.rpm, ENG_RPM_TOP))
		set("TITA_" .. side, needle(e.tit, ENG_TIT_TOP))
		set("PKRPM_" .. side, s.pk_rpm)
		set("PKTIT_" .. side, s.pk_tit)
		set("PKRPMA_" .. side, needle(s.pk_rpm, ENG_RPM_TOP))
		set("PKTITA_" .. side, needle(s.pk_tit, ENG_TIT_TOP))
		set("FF_" .. side, e.ff * flow)
		set("FFE_" .. side, e.ff * flow / ENG_PER_SIDE)      -- one engine of the side's
		set("OIL_" .. side, oil)
		set("HYD_" .. side, hyd)
		set("NOZ_" .. side, get(ENG_NOZ_PARAM[side]))
		set("GEN_" .. side, (get(ENG_GEN_PARAM[side]) > 0.5) and 0 or 1)
		set("STATE_" .. side, s.state)
		-- alerts: 1 during the lit half of the flash. Low pressures only count on a running engine.
		local bad = {RPM = e.rpm > ENG_RPM_LIMIT, TIT = e.tit > ENG_TIT_LIMIT,
		             OIL = running and oil < ENG_OIL_MIN, HYD = running and hyd < ENG_HYD_MIN,
		             GEN = get(ENG_GEN_PARAM[side]) > 0.5}
		for n, on in pairs(bad) do set("A_" .. n .. "_" .. side, (on and blink) and 1 or 0) end
		hyd_alert = hyd_alert or bad.HYD
		-- run times
		if running then s.t_run = s.t_run + dt end
		if running and e.rpm >= ENG_MIL_RPM then s.t_mil = s.t_mil + dt end
		if s.state == 6 then s.t_ab = s.t_ab + dt end
		if bad.RPM then s.t_orpm = s.t_orpm + dt end
		if bad.TIT then s.t_otit = s.t_otit + dt end
		for _, n in ipairs({"run", "mil", "ab", "orpm", "otit"}) do minsec("T_" .. n:upper() .. "_" .. side, s["t_" .. n]) end
		log_watch(t, side, 1, bad.RPM, e.rpm, higher)
		log_watch(t, side, 2, bad.TIT, e.tit, higher)
		log_watch(t, side, 3, bad.OIL, oil, lower)
		log_watch(t, side, 4, bad.HYD, hyd, lower)
	end
	set("A_HYDANY", (hyd_alert and blink) and 1 or 0)
	if ENG_HYD3_PARAM then set("HYD3", get(ENG_HYD3_PARAM)) end
	-- left / right split: both engines turning, the difference lasting HOLD s
	local L, R = v.L, v.R
	local both = L.rpm > 20 and R.rpm > 20
	local df = math.abs(L.ff - R.ff)
	local differ = {RPM = math.abs(L.rpm - R.rpm) >= ENG_SPLIT_RPM, TIT = math.abs(L.tit - R.tit) >= ENG_SPLIT_TIT,
	                FF = df >= ENG_SPLIT_FF and df >= 0.1 * math.max(L.ff, R.ff)}
	local any = false
	for n, d in pairs(differ) do
		if both and d then ENG.since[n] = ENG.since[n] or t else ENG.since[n] = nil end
		local on = ENG.since[n] ~= nil and t - ENG.since[n] >= HOLD
		any = any or on
		set("SPLIT_" .. n, on and 1 or 0)
	end
	set("SPLIT", any and 1 or 0)

	-- the graphs: a sample every ENG_TREND_S, whether or not the view is open
	local T = ENG.trend
	if t >= T.next_t then
		T.next_t = t + ENG_TREND_S
		T.list[#T.list + 1] = {RPML = L.rpm, RPMR = R.rpm, TITL = L.tit, TITR = R.tit}
		if #T.list > ENG_TREND_N then table.remove(T.list, 1) end
	end
	if ENG.view == ENG_VIEWS.TRND then draw_trend() end

	-- the log's rows, newest first
	for i = 1, ENG_LOG_ROWS do
		local e = ENG.log.list[i]
		local p = "LOG" .. i
		set(p .. "_ON", e and 1 or 0)
		if e then
			minsec(p, e.t)
			set(p .. "_SIDE", (e.side == "L") and 1 or 2)
			set(p .. "_KIND", e.kind)
			set(p .. "_VAL", e.value)
			set(p .. "_NOW", (ENG.log.open[e.side .. e.kind] == e) and 1 or 0)
		end
	end
	set("LOG_N", #ENG.log.list)

	-- CRZ: the FUEL page's figures (STORES/fuel.lua), in the chosen units
	local function fuel(n) return get(PX .. "FUEL_" .. n) end
	set("TOTFF", fuel("FLOW") * flow)
	set("CRZ_TOT", fuel("TOT") * flow)
	set("CRZ_ECO", fuel("ECO") / flow)                         -- NM per 1000 lb -> per 1000 kg
	set("CRZ_ECO_V", fuel("ECO_V"))
	set("CRZ_RNG", fuel("RNG"))
	set("CRZ_RNG_V", fuel("RNG_V"))
	set("CRZ_TTB", fuel("TTB"))
	set("CRZ_TTB_V", fuel("TTB_V"))

	set("CUE", start_cue(v))
	set("VIEW", ENG.view)
	set("KG", ENG.kg and 1 or 0)
	set("BUG", ENG.bug)
	set("BUGA", needle(ENG.bug, ENG_RPM_TOP))
end
