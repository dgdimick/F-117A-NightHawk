-------------------------------------------------------------------------------
-- F-117A custom HUD - data (2026-11-20)
-- The jet's own HUD (Su-25T avionics) is kept at minimum brightness (SYSTEM/ext_sys.lua);
-- this device publishes what the green F-117 HUD (HUD/indicator/page.lua) draws, 50 times a
-- second. All angles for the page are in milliradians (the HUD is collimated).
-------------------------------------------------------------------------------
dofile(LockOn_Options.script_path .. "STORES/stores_defs.lua")      -- POD_EXP_BASE

local dev = GetSelf()
local DT = 0.02
make_default_activity(DT)
local sensor_data = get_base_data()

-- Directions you may need to flip after a first flight:
HUD_FPM_BETA_SIGN = 1      -- +1: sideslip moves the flight path marker right for positive values

local DEG = 180 / math.pi
local MRAD = 1000
local function param(n) return get_param_handle(n) end
local function read(name)
	local f = sensor_data[name]
	if f then
		local ok, v = pcall(f)
		if ok and type(v) == "number" then return v end
	end
	return 0
end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local P = {
	on = param("F117_HUD_ON"), brt = param("F117_HUD2_BRT"),
	pitch = param("F117_HUD_PITCH"), pitch_deg = param("F117_HUD_PITCH_DEG"), roll = param("F117_HUD_ROLL"),
	hdg = param("F117_HUD_HDG"),
	fpm_x = param("F117_HUD_FPM_X"), fpm_y = param("F117_HUD_FPM_Y"),
	steer_x = param("F117_HUD_STEER_X"), steer_v = param("F117_HUD_STEER_V"),
	pod_x = param("F117_HUD_POD_X"), pod_y = param("F117_HUD_POD_Y"),
	pod_lock = param("F117_HUD_POD_LOCK"), pod_on = param("F117_HUD_POD_ON"),
	ralt_v = param("F117_HUD_RALT_V"), wp_v = param("F117_HUD_WP_V"),
}
-- digit parameters F117_HUD_<name>_D<k> (k = 1 leftmost), -1 = blank
local function digit_handles(name, n)
	local t = {}
	for k = 1, n do t[k] = param(string.format("F117_HUD_%s_D%d", name, k)) end
	return t
end
local D = {
	ias = digit_handles("IAS", 3), alt = digit_handles("ALT", 5), aoa = digit_handles("AOA", 3),
	mach = digit_handles("MACH", 3), g = digit_handles("G", 2), ralt = digit_handles("RALT", 4),
	wpn = digit_handles("WPN", 2), wpd = digit_handles("WPD", 4),
	wcnt = digit_handles("WCNT", 2), rel = digit_handles("REL", 2),   -- weapon rounds, release countdown (s)
}
-- whole number into digit parameters; `keep` digits from the right are always shown
local function set_digits(h, value, keep)
	local n = #h
	local v = clamp(math.floor(value + 0.5), 0, 10 ^ n - 1)
	local s = tostring(v)
	s = string.rep(" ", n - #s) .. s
	for i = 1, n do
		local c = s:sub(i, i)
		if c == " " and i > n - (keep or 1) then c = "0" end
		h[i]:set(c == " " and -1 or tonumber(c))
	end
end

-- inputs from other devices
local IN = {
	pods = param("F117_PODS_SW"), ics = param("F117_ICS_SW"), power = param("F117_MAIN_BUS"),
	knob = param("F117_HUD_BRT_KNOB"),
	sym = param("F117_HUD_SYM"),            -- HUD SYM knob: 1 OFF, 2 NIGHT, 3 DAY, 4 AUTO (SYSTEM/ext_sys.lua)
	nav_v = param("F117_NAV_AP_VALID"), nav_rel = param("F117_NAV_AP_REL"),
	nav_d = param("F117_NAV_AP_DIST"), nav_n = param("F117_NAV_AP_NUM"),
}
local function num(h) return tonumber(h:get()) or 0 end

-- pod target from the export bridge (Scripts/F-117A_RWR_Export.lua): bearing off the nose and
-- elevation above the horizon (rad); POD_EXP_BASE = 1 marks a complete update with a lock
local pod = {brg = 0, el = 0, dist = 0, brg_in = 0, el_in = 0, dist_in = 0, t = -100}
-- flight path marker smoothing (s): climb angle, sideslip
-- sideslip (2026-11-21, user: the marker shot to the side on every roll and came back): the sensor
-- spikes while rolling, so it is not followed while the roll rate is above ROLL_HOLD (rad/s), may move
-- at most BETA_RATE (rad/s), and the marker goes at most BETA_MAX (mrad) to either side
local FPM = {gamma = 0, beta = 0, TAU = 0.25, TAU_BETA = 0.6, ROLL_HOLD = 0.17, BETA_RATE = 0.03, BETA_MAX = 40,
             roll_prev = nil, p = 0,
             aoa = 0, TAU_AOA = 0.3, AOA_MIN_IAS = 41}     -- AoA digits: smoothing (s), shown from 80 kt (m/s)
-- the pod reticle goes no further than this from the boresight (mrad, true angles from the default
-- eye): a target outside the HUD's view is shown at the edge of the view, in its direction (the
-- clear view between the canopy frame posts: about +-103 across at the tape, +-129 at the boxes)
local POD_VIEW_R = 100
-- HUD SYM knob (2026-11-22): brightness factor of each position (times the RTCL/SYM knob).
-- AUTO goes from NIGHT to DAY with the mission's local time: full day between DAWN[2] and
-- DUSK[1], night before DAWN[1] / after DUSK[2], blended in between (hours).
local SYM = {NIGHT = 0.35, DAY = 1.0, DAWN = {5.5, 7.5}, DUSK = {17.5, 19.5}, level = 1.0, TAU = 0.3}
local function daylight()
	local h = ((get_absolute_model_time and get_absolute_model_time() or 43200) / 3600) % 24
	if h < SYM.DAWN[1] or h > SYM.DUSK[2] then return 0 end
	if h < SYM.DAWN[2] then return (h - SYM.DAWN[1]) / (SYM.DAWN[2] - SYM.DAWN[1]) end
	if h > SYM.DUSK[1] then return (SYM.DUSK[2] - h) / (SYM.DUSK[2] - SYM.DUSK[1]) end
	return 1
end
local now = 0
dev:listen_command(POD_EXP_BASE)
dev:listen_command(POD_EXP_BASE + 1)
dev:listen_command(POD_EXP_BASE + 2)
dev:listen_command(POD_EXP_BASE + 3)

-- Weapon and bomb release cues (2026-11-21, user):
--   selected weapon name + rounds left (STORES/stores.lua F117_ST_SEL / F117_ST_S<n>_LBL / _N);
--   pod triangle on the heading tape at the pod target's bearing (pod locked);
--   bomb release countdown: with a bomb selected and the TV pod locked on the target, the seconds
--   until a bomb released now would land on it - fall time from the height above the target and
--   the climb rate, forward throw = ground speed x fall time x THROW (drag; guided bombs glide
--   further, so for them this is the latest sensible release). REL ss counting down, DROP inside
--   +-DROP_WIN s, PAST once over it. Only when the target is within MAX_OFF of the nose.
local WPN = {sel = get_param_handle("F117_ST_SEL"), lbl = {}, n = {},
             h_lbl = get_param_handle("F117_HUD_WPN_LBL"), h_rel = get_param_handle("F117_HUD_REL_V"),
             h_tape_x = get_param_handle("F117_HUD_POD_TAPE_X"), h_tape_v = get_param_handle("F117_HUD_POD_TAPE_V"),
             BOMB = {}, THROW = 0.92, DROP_WIN = 1.0, MAX_OFF = math.rad(30), G = 9.81,
             -- CCRP steering (2026-11-21, user: help to line the jet up on the target): azimuth
             -- steering line, world-vertical through the pod target (horizon frame), at most ASL_MAX
             -- mrad off the boresight; put the flight path marker on it. Release cue: a bar on the
             -- line CUE_RATE mrad per second to go above the flight path marker (at most CUE_MAX),
             -- it meets the marker at release.
             h_asl_x = get_param_handle("F117_HUD_ASL_X"), h_asl_v = get_param_handle("F117_HUD_ASL_V"),
             h_cue_y = get_param_handle("F117_HUD_RCUE_Y"), h_cue_v = get_param_handle("F117_HUD_RCUE_V"),
             ASL_MAX = 90, CUE_RATE = 4, CUE_MAX = 100}
for i = 1, STORES_MAX do
	WPN.lbl[i] = get_param_handle(string.format("F117_ST_S%d_LBL", i))
	WPN.n[i] = get_param_handle(string.format("F117_ST_S%d_N", i))
end
for k, e in ipairs(STORES_LABELS) do
	local nm = e[2]
	WPN.BOMB[k] = (nm:find("^GBU") or nm:find("^MK") or nm:find("^CBU") or nm == "BOMB") and true or false
end

-- Fantasmagoria (DLIR knob) on the HUD (Su-25T manual, SEAD HUD): diamonds with type codes on
-- the radars in the pod's scan zone (export bridge, ETS_EXP_BASE), a square ARM cursor below the
-- datum slewed with the target designator keys, Lock (Enter) locks the diamond nearest the
-- cursor (it becomes a circle with its range), Target Unlock (Back) frees it.
local ETS = {list = {}, inbuf = {}, t = -100, cx = 0, cy = -40, dir_x = 0, dir_y = 0,
             lock_id = nil, lock_t = -100,
             CMD = {L = 88, R = 89, U = 90, D = 91, CENTER = 92, STOP = 235, LOCK = 100, UNLOCK = 1635},
             RATE = 45, PICK = 25, VIEW = 100, CY0 = -40, ROLL_SIGN = 1,   -- ROLL_SIGN as HUD_ROLL_SIGN (page.lua)
             h = {}, h_cx = param("F117_ETS_CX"), h_cy = param("F117_ETS_CY"), h_on = param("F117_ETS_ON"),
             h_lock = param("F117_ETS_LOCK"), rng = digit_handles("ETSR", 3)}
for i = 1, ETS_MAX do
	ETS.h[i] = {x = param("F117_ETS_S" .. i .. "_X"), y = param("F117_ETS_S" .. i .. "_Y"),
	            v = param("F117_ETS_S" .. i .. "_V"), c = param("F117_ETS_S" .. i .. "_C")}
	for k = 1, 5 do dev:listen_command(ETS_EXP_BASE + 10 * i + k) end
end
dev:listen_command(ETS_EXP_BASE)
for _, c in pairs(ETS.CMD) do dev:listen_command(c) end
-- The jet's own cursor and lock (export bridge, ETS_TDC_BASE). They are what arms and fires the
-- missile, so while they arrive the HUD shows them instead of its own copy (2026-11-21: the copy
-- drifted away from the jet's cursor, the jet never locked, and the AGM-88C would not fire).
-- Cursor: x * ax across, y * ay up (rad from the boresight). ay is a guess (half the scan zone
-- height); TDC_Y_GAIN / TDC_X_GAIN correct it if the cursor and the diamonds do not line up.
-- y0: elevation of cursor y = 0 (the top of the scan zone, about 70 mrad below the nose; checked
-- against the jet's own HUD 2026-11-21)
ETS.tdc = {t = -100, state = 0, x = 0, y = 0, ax = 0.5236, ay = 0.0873, y0 = -0.0698, lock_id = 0, dist = 0, la = 0, inbuf = {}}
ETS.TDC_X_GAIN, ETS.TDC_Y_GAIN = 1, 1
ETS.TDC_Y_TRIM = -3.5      -- mrad: the green square sat this much above the jet's own (2026-11-21 screenshot)
ETS.h_la = param("F117_ETS_LA")
for k = 0, 8 do dev:listen_command(ETS_TDC_BASE + k) end
local function tdc_live() return (now - ETS.tdc.t) < 1.0 and ETS.tdc.state >= 1 end

-- where a radar (horizon frame: bearing / elevation, rad) appears on the HUD (mrad from the boresight)
local function ets_screen(brg, el, pitch, roll)
	local x, y = brg * MRAD, (el - pitch) * MRAD
	local t = roll * ETS.ROLL_SIGN
	return x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t)
end

local function ets_command(command, value)
	local C = ETS.CMD
	if command == C.L then ETS.dir_x = -1
	elseif command == C.R then ETS.dir_x = 1
	elseif command == C.U then ETS.dir_y = 1
	elseif command == C.D then ETS.dir_y = -1
	elseif command == C.STOP then ETS.dir_x, ETS.dir_y = 0, 0
	elseif command == C.CENTER then ETS.cx, ETS.cy = 0, ETS.CY0
	elseif command == C.UNLOCK then ETS.lock_id = nil
	elseif command == C.LOCK and not tdc_live() then
		-- (no data from the jet) the diamond nearest the cursor, if close enough
		local pitch, roll = read("getPitch"), read("getRoll")
		local best, bd = nil, ETS.PICK
		for _, r in ipairs(ETS.list) do
			local sx, sy = ets_screen(r.brg, r.el, pitch, roll)
			local d = math.sqrt((sx - ETS.cx) ^ 2 + (sy - ETS.cy) ^ 2)
			if d < bd then best, bd = r, d end
		end
		if best then ETS.lock_id, ETS.lock_t = best.id, now end
	elseif command == ETS_EXP_BASE then
		local n = math.floor((value or 0) + 0.5)
		ETS.list = {}
		for i = 1, math.min(n, ETS_MAX) do
			local b = ETS.inbuf[i]
			if b then ETS.list[#ETS.list + 1] = {brg = b[1] or 0, el = b[2] or 0, code = b[3] or 0, dist = b[4] or 0, id = b[5] or 0} end
		end
		ETS.t = now
	else
		local d = command - ETS_EXP_BASE
		local i, k = math.floor(d / 10), d % 10
		if i >= 1 and i <= ETS_MAX and k >= 1 and k <= 5 then
			ETS.inbuf[i] = ETS.inbuf[i] or {}
			ETS.inbuf[i][k] = value or 0
		end
	end
end

-- TACAN homing (2026-11-23, user): the export bridge (Scripts/F-117A_RWR_Export.lua, TCN_EXP_BASE in
-- stores_defs.lua) sends the selected station's bearing off the nose and range; the TACAN panel state
-- (SYSTEM/ext_sys.lua BX.TCN) comes as F117_TCN_* parameters. The HUD shows the channel, the magnetic
-- bearing and the range, a diamond on the heading tape at the station's bearing and, when the station is
-- off the tape (more than TAPE_DEG to either side), a chevron on that side: turn that way.
local TCN = {t = -100, state = 0, rel = 0, nm = 0, in_rel = 0, in_nm = 0,
             TAPE_DEG = 17.6,                         -- tape half width: 88 mrad at 5 mrad per degree
             f = param("F117_TCN_FUNC"), ch = param("F117_TCN_CH"), y = param("F117_TCN_Y"),
             h_on = param("F117_HUD_TCN_ON"), h_sig = param("F117_HUD_TCN_SIG"), h_dme = param("F117_HUD_TCN_DME"),
             h_x = param("F117_HUD_TCN_X"), h_dir = param("F117_HUD_TCN_DIR"), h_y = param("F117_HUD_TCN_Y"),
             h_brg = param("F117_HUD_TCN_BRG"),
             d_ch = digit_handles("TCN", 3), d_brg = digit_handles("TBRG", 3), d_dme = digit_handles("TDME", 4)}
for k = 0, 3 do dev:listen_command(TCN_EXP_BASE + k) end

-- ILS (2026-11-23, user): the export bridge (ILS_EXP_BASE, stores_defs.lua) sends the tuned ILS's bearing / range
-- and, inside its beams, the localizer and glideslope deviations. The panel comes as F117_ILS_PWR / F117_ILS_FREQ.
-- HUD: "ILS 108.30" + range, a small circle on the heading tape at the ILS (and a chevron pair when it is off the
-- tape), and inside the beams a steering circle beside the flight path marker: it sits where the beams say the
-- jet should be (left / right = localizer, up / down = glideslope) - fly the flight path marker into it.
local ILS = {t = -100, state = 0, rel = 0, nm = 0, dev = 0, gs = 0, in_rel = 0, in_nm = 0, in_dev = 0, in_gs = 0,
             TAPE_DEG = 17.6, LOC_MRAD = 15, GS_MRAD = 25, X_MAX = 85, Y_MAX = 80,
             pwr = param("F117_ILS_PWR"), f = param("F117_ILS_FREQ"),
             h_on = param("F117_HUD_ILS_ON"), h_sig = param("F117_HUD_ILS_SIG"), h_loc = param("F117_HUD_ILS_LOC"),
             h_dme = param("F117_HUD_ILS_DME"), h_x = param("F117_HUD_ILS_X"), h_dir = param("F117_HUD_ILS_DIR"),
             h_cx = param("F117_HUD_ILS_CX"), h_cy = param("F117_HUD_ILS_CY"),
             d_f = digit_handles("ILSF", 5), d_nm = digit_handles("ILSD", 4),
             -- for the MFD NAV page: 0 no beam, 1 localizer, 2 and glideslope; deviations (deg); distance (nm)
             n_v = param("F117_NAV_ILS"), n_dev = param("F117_NAV_ILS_DEV"), n_gs = param("F117_NAV_ILS_GS"),
             n_nm = param("F117_NAV_ILS_NM"), n_tcn = param("F117_NAV_TCN_NM")}
for k = 0, 4 do dev:listen_command(ILS_EXP_BASE + k) end

-- Steerpoints (2026-11-23, user): the CDU's steerpoints (SYSTEM/ext_sys.lua BX.CDU) shown instead of the route waypoint
-- while the CDU NAV knob is on MAN (F117_SP_MAN) or the STR autopilot is on (F117_AP_MODE 10). The export bridge sends the
-- selected one: 11974 number, 11976 bearing off the nose (rad), 11977 distance (nm), 11973 elevation above the horizon
-- (rad), 11975 state (last). HUD: "S03 26.9" instead of "W02", the steering cue on the heading tape at its bearing, and a
-- diamond where it is in the world (horizon frame, like the pod reticle).
local STR = {t = -100, state = 0, num = 0, rel = 0, nm = 0, el = 0, in_num = 0, in_rel = 0, in_nm = 0, in_el = 0,
             man = param("F117_SP_MAN"), apm = param("F117_AP_MODE"),
             h_mode = param("F117_HUD_SPMODE"), h_v = param("F117_HUD_SP_V"), h_x = param("F117_HUD_SP_X"),
             h_y = param("F117_HUD_SP_Y")}
for k = 3, 8 do dev:listen_command(11970 + k) end
function SetCommand(command, value)
	if command >= 11973 and command <= 11978 then
		if command == 11973 then STR.in_el = value or 0
		elseif command == 11974 then STR.in_num = math.floor((value or 0) + 0.5)
		elseif command == 11976 then STR.in_rel = value or 0
		elseif command == 11977 then STR.in_nm = value or 0
		elseif command == 11975 then
			STR.state, STR.t = math.floor((value or 0) + 0.5), now
			STR.num, STR.rel, STR.nm, STR.el = STR.in_num, STR.in_rel, STR.in_nm, STR.in_el
		end
		return
	end
	if command >= ILS_EXP_BASE and command <= ILS_EXP_BASE + 4 then
		if command == ILS_EXP_BASE + 1 then ILS.in_rel = value or 0
		elseif command == ILS_EXP_BASE + 2 then ILS.in_nm = value or 0
		elseif command == ILS_EXP_BASE + 3 then ILS.in_dev = value or 0
		elseif command == ILS_EXP_BASE + 4 then ILS.in_gs = value or 0
		else
			ILS.state, ILS.t = math.floor((value or 0) + 0.5), now
			ILS.rel, ILS.nm, ILS.dev, ILS.gs = ILS.in_rel, ILS.in_nm, ILS.in_dev, ILS.in_gs
		end
		return
	end
	if command == TCN_EXP_BASE + 1 then TCN.in_rel = value or 0 return end
	if command == TCN_EXP_BASE + 2 then TCN.in_nm = value or 0 return end
	if command == TCN_EXP_BASE + 3 then return end
	if command == TCN_EXP_BASE then
		TCN.state, TCN.t = math.floor((value or 0) + 0.5), now
		TCN.rel, TCN.nm = TCN.in_rel, TCN.in_nm
		return
	end
	if command >= ETS_TDC_BASE and command <= ETS_TDC_BASE + 8 then
		local T = ETS.tdc
		if command == ETS_TDC_BASE then
			local b = T.inbuf
			T.state, T.t = math.floor((value or 0) + 0.5), now
			T.x, T.y = b[1] or 0, b[2] or 0
			T.ax, T.ay = b[3] or T.ax, b[4] or T.ay
			T.lock_id = (T.state == 2) and (b[5] or 0) or 0
			T.dist, T.la = b[6] or 0, b[7] or 0
			T.y0 = b[8] or T.y0
		else
			T.inbuf[command - ETS_TDC_BASE] = value or 0
		end
		return
	end
	if (command >= ETS_EXP_BASE and command < ETS_EXP_BASE + 10 * (ETS_MAX + 1)) or command == ETS.CMD.L
		or command == ETS.CMD.R or command == ETS.CMD.U or command == ETS.CMD.D or command == ETS.CMD.STOP
		or command == ETS.CMD.CENTER or command == ETS.CMD.LOCK or command == ETS.CMD.UNLOCK then
		ets_command(command, value)
		return
	end
	if command == POD_EXP_BASE + 1 then pod.brg_in = value or 0
	elseif command == POD_EXP_BASE + 2 then pod.dist_in = value or 0
	elseif command == POD_EXP_BASE + 3 then pod.el_in = value or 0
	elseif command == POD_EXP_BASE then
		if (value or 0) > 0.5 then pod.brg, pod.el, pod.dist, pod.t = pod.brg_in, pod.el_in, pod.dist_in, now end
	end
end

function post_initialize()
	P.on:set(1)
end

function update()
	now = now + DT
	local power = num(IN.power) > 0.5
	-- HUD SYM knob: OFF blanks the HUD; NIGHT / DAY / AUTO set the brightness level
	local sym = math.floor(num(IN.sym) + 0.5)                      -- 0 (not set yet) = AUTO
	P.on:set((power and sym ~= 1) and 1 or 0)
	local want = (sym == 2) and SYM.NIGHT
		or (sym == 3) and SYM.DAY
		or (SYM.NIGHT + (SYM.DAY - SYM.NIGHT) * daylight())
	SYM.level = SYM.level + (want - SYM.level) * clamp(DT / SYM.TAU, 0, 1)
	-- brightness: the RTCL/SYM knob (0..1, SYSTEM/ext_sys.lua), never fully dark, times the level
	P.brt:set(SYM.level * (0.15 + 0.85 * clamp(num(IN.knob), 0, 1)))

	local pitch, roll = read("getPitch"), read("getRoll")
	P.pitch:set(pitch * MRAD)
	P.pitch_deg:set(pitch * DEG)
	P.roll:set(roll)
	local hdg = (read("getMagneticHeading") * DEG) % 360
	P.hdg:set(hdg)

	-- flight path marker, placed like the pod reticle on the pitch ladder (horizon frame): up by
	-- the climb angle (from the vertical speed and true airspeed, smooth), across by the sideslip
	-- (filtered: the raw angle-of-attack / sideslip sensors jump about). Kept within 130 mrad
	-- below / 60 mrad above the boresight.
	local aoa, beta = read("getAngleOfAttack"), read("getAngleOfSlide")
	local tas = read("getTrueAirSpeed")
	local gamma = (tas > 30) and math.asin(clamp(read("getVerticalVelocity") / tas, -0.9, 0.9)) or pitch
	FPM.gamma = FPM.gamma + (gamma - FPM.gamma) * clamp(DT / FPM.TAU, 0, 1)
	-- roll rate (smoothed); while rolling, the sideslip reading is ignored (held)
	if FPM.roll_prev then
		local dr = (roll - FPM.roll_prev + math.pi) % (2 * math.pi) - math.pi
		FPM.p = FPM.p + (dr / DT - FPM.p) * 0.3
	end
	FPM.roll_prev = roll
	if math.abs(FPM.p) < FPM.ROLL_HOLD then
		local want = FPM.beta + ((tas > 30 and beta or 0) - FPM.beta) * clamp(DT / FPM.TAU_BETA, 0, 1)
		FPM.beta = FPM.beta + clamp(want - FPM.beta, -FPM.BETA_RATE * DT, FPM.BETA_RATE * DT)
	end
	P.fpm_x:set(clamp(HUD_FPM_BETA_SIGN * FPM.beta * MRAD, -FPM.BETA_MAX, FPM.BETA_MAX))
	P.fpm_y:set((pitch + clamp(FPM.gamma - pitch, -0.130, 0.060)) * MRAD)

	set_digits(D.ias, read("getIndicatedAirSpeed") * 1.943844)
	set_digits(D.alt, read("getBarometricAltitude") * 3.28084)
	-- AoA: meaningless without airflow (the sensor jumps about standing still), so 0 below
	-- AOA_MIN_IAS; smoothed so the tenths do not flicker
	local ias = read("getIndicatedAirSpeed")
	local aoa_in = (ias > FPM.AOA_MIN_IAS) and math.abs(aoa * DEG) or 0
	FPM.aoa = FPM.aoa + (aoa_in - FPM.aoa) * clamp(DT / FPM.TAU_AOA, 0, 1)
	set_digits(D.aoa, FPM.aoa * 10, 2)                               -- "10.0"
	set_digits(D.mach, read("getMachNumber") * 100, 3)               -- "0.85"
	set_digits(D.g, math.max(0, read("getVerticalAcceleration")) * 10, 2)   -- "1.0"
	local ralt = read("getRadarAltitude") * 3.28084
	P.ralt_v:set(ralt < 5000 and 1 or 0)
	set_digits(D.ralt, ralt)

	-- waypoint: number, distance, and a steering cue on the heading tape (STORES/stores.lua)
	local wp = num(IN.nav_v) > 0.5
	-- steerpoints instead of the route: knob on MAN, STR autopilot, or (any knob position) a steerpoint is keyed in
	local fresh = STR.state >= 1 and (now - STR.t) < 2.0
	local spm = num(STR.man) > 0.5 or math.floor(num(STR.apm) + 0.5) == 10 or fresh
	local sp_ok = spm and fresh
	STR.h_mode:set(spm and 1 or 0)
	STR.h_v:set(sp_ok and 1 or 0)
	if spm then
		P.wp_v:set(sp_ok and 1 or 0)
		P.steer_v:set(sp_ok and 1 or 0)
		if sp_ok then
			set_digits(D.wpn, STR.num, 2)
			set_digits(D.wpd, STR.nm * 10, 2)
			P.steer_x:set(clamp(STR.rel * DEG * 5, -88, 88))
			-- the steerpoint in the world: bearing across, elevation up, held inside the view
			local dx, dy = STR.rel * MRAD, (STR.el - pitch) * MRAD
			local d = math.sqrt(dx * dx + dy * dy)
			if d > POD_VIEW_R then dx, dy = dx * POD_VIEW_R / d, dy * POD_VIEW_R / d end
			STR.h_x:set(dx)
			STR.h_y:set(pitch * MRAD + dy)
		end
		wp = false
	else
		P.wp_v:set(wp and 1 or 0)
		P.steer_v:set(wp and 1 or 0)
	end
	if wp then
		set_digits(D.wpn, num(IN.nav_n), 2)
		set_digits(D.wpd, num(IN.nav_d) * 10, 2)                      -- "11.1"
		P.steer_x:set(clamp(num(IN.nav_rel) * DEG * 5, -88, 88))      -- 5 mrad per degree on the tape
	end

	-- TACAN: shown with the function knob at REC or T/R; the signal needs a fresh update from the bridge
	do
		local func = math.floor(num(TCN.f) + 0.5)
		local on = power and (func == 1 or func == 2)
		local sig = on and TCN.state > 0 and (now - TCN.t) < 1.0
		TCN.h_on:set(on and 1 or 0)
		TCN.h_sig:set(sig and 1 or 0)
		TCN.h_dme:set((sig and TCN.state == 2) and 1 or 0)
		TCN.h_y:set(num(TCN.y) > 0.5 and 1 or 0)
		ILS.n_tcn:set(sig and TCN.nm or 0)
		if on then set_digits(TCN.d_ch, num(TCN.ch), 1) end
		if sig then
			local deg = TCN.rel * DEG
			TCN.h_x:set(clamp(deg * 5, -88, 88))
			TCN.h_dir:set(deg > TCN.TAPE_DEG and 1 or (deg < -TCN.TAPE_DEG and -1 or 0))
			set_digits(TCN.d_brg, (hdg + deg) % 360, 3)                    -- magnetic bearing to the station
			TCN.h_brg:set(math.floor(((hdg + deg) % 360) + 0.5) % 360)      -- the same as a number (MFD NAV page)
			if TCN.state == 2 then set_digits(TCN.d_dme, TCN.nm * 10, 2) end   -- "42.5"
		else
			TCN.h_dir:set(0)
		end
	end

	-- ILS: shown with the PWR knob on; the signal needs a fresh update from the bridge
	do
		local on = power and num(ILS.pwr) > 0.5
		local sig = on and ILS.state >= 1 and (now - ILS.t) < 1.0
		local loc = sig and ILS.state >= 2
		ILS.h_on:set(on and 1 or 0)
		ILS.h_sig:set(sig and 1 or 0)
		ILS.h_loc:set(loc and 1 or 0)
		ILS.h_dme:set(sig and 1 or 0)
		ILS.n_v:set(loc and (ILS.state == 3 and 2 or 1) or 0)
		ILS.n_dev:set(loc and ILS.dev or 0)
		ILS.n_gs:set((loc and ILS.state == 3) and ILS.gs or 0)
		ILS.n_nm:set(sig and ILS.nm or 0)
		if on then set_digits(ILS.d_f, num(ILS.f) / 10, 5) end               -- 10830 = "108.30"
		if sig then
			local deg = ILS.rel * DEG
			ILS.h_x:set(clamp(deg * 5, -88, 88))
			ILS.h_dir:set(deg > ILS.TAPE_DEG and 1 or (deg < -ILS.TAPE_DEG and -1 or 0))
			set_digits(ILS.d_nm, ILS.nm * 10, 2)
		else
			ILS.h_dir:set(0)
		end
		if loc then
			-- steering circle beside the flight path marker (the page draws both in the horizon frame)
			local gs_ok = ILS.state == 3
			ILS.h_cx:set(num(P.fpm_x) + clamp(-ILS.dev * ILS.LOC_MRAD, -ILS.X_MAX, ILS.X_MAX))
			ILS.h_cy:set(num(P.fpm_y) + (gs_ok and clamp(-ILS.gs * ILS.GS_MRAD, -ILS.Y_MAX, ILS.Y_MAX) or 0))
		end
	end
	-- pod reticle: over the pod's target while it has a lock (horizon frame: bearing across,
	-- elevation up), at the boresight without one; shown while the FLIR or DLIR pod is on
	-- (the Fantasmagoria / DLIR pod has its own symbols: ets_update below)
	local pod_on = num(IN.pods) > 0.5 and num(IN.ics) < 0.5
	P.pod_on:set(pod_on and 1 or 0)
	local locked = pod_on and (now - pod.t) < 1.0
	P.pod_lock:set(locked and 1 or 0)
	if locked then
		-- a target outside the HUD's view: the reticle waits at the edge of the view (POD_VIEW_R
		-- from the boresight) in the target's direction. (Distance from the boresight does not
		-- depend on the bank, so this needs no roll.)
		local dx, dy = pod.brg * MRAD, (pod.el - pitch) * MRAD
		local d = math.sqrt(dx * dx + dy * dy)
		if d > POD_VIEW_R then dx, dy = dx * POD_VIEW_R / d, dy * POD_VIEW_R / d end
		P.pod_x:set(dx)
		P.pod_y:set(pitch * MRAD + dy)
	end

	-- selected weapon, pod bearing on the heading tape, bomb release countdown
	do
		local sel = math.floor((tonumber(WPN.sel:get()) or 0) + 0.5)
		local lbl = (sel >= 1 and sel <= STORES_MAX) and math.floor((tonumber(WPN.lbl[sel]:get()) or 0) + 0.5) or 0
		local cnt = (sel >= 1 and sel <= STORES_MAX) and (tonumber(WPN.n[sel]:get()) or 0) or 0
		if cnt <= 0 then lbl = 0 end
		WPN.h_lbl:set(power and lbl or 0)
		set_digits(D.wcnt, cnt)
		-- pod target known: TV pod (FLIR knob) on and locked (with the DLIR pod the target list holds radars)
		local tgt = pod_on and (now - pod.t) < 1.0 and pod.dist > 0
		WPN.h_tape_v:set((power and tgt) and 1 or 0)
		if tgt then WPN.h_tape_x:set(clamp(pod.brg * DEG * 5, -88, 88)) end   -- 5 mrad per degree
		local rel, togo = 0, 0
		local bomb = power and tgt and WPN.BOMB[lbl]
		if bomb and math.abs(pod.brg) < WPN.MAX_OFF then
			local vh, vz = tas * math.cos(FPM.gamma), tas * math.sin(FPM.gamma)
			local h = -pod.dist * math.tan(pod.el)                       -- height above the target (m)
			if vh > 30 and h > 0 then
				local tf = (vz + math.sqrt(vz * vz + 2 * WPN.G * h)) / WPN.G   -- fall time
				togo = (pod.dist * math.cos(pod.brg) - vh * tf * WPN.THROW) / vh
				if togo > WPN.DROP_WIN then rel = 1; set_digits(D.rel, math.min(togo, 99))
				elseif togo >= -WPN.DROP_WIN then rel = 2
				else rel = 3 end
			end
		end
		WPN.h_rel:set(rel)
		-- steering line and release cue (bomb selected, TV pod locked)
		WPN.h_asl_v:set(bomb and 1 or 0)
		if bomb then WPN.h_asl_x:set(clamp(pod.brg * MRAD, -WPN.ASL_MAX, WPN.ASL_MAX)) end
		WPN.h_cue_v:set((rel == 1 or rel == 2) and 1 or 0)
		WPN.h_cue_y:set(num(P.fpm_y) + clamp(togo, 0, WPN.CUE_MAX / WPN.CUE_RATE) * WPN.CUE_RATE)
	end

	-- Fantasmagoria (DLIR knob on): radar diamonds, ARM cursor, lock
	local ics = power and num(IN.ics) > 0.5
	ETS.h_on:set(ics and 1 or 0)
	if (now - ETS.t) > 2 then ETS.list = {} end                    -- export bridge silent
	local T, live = ETS.tdc, tdc_live()
	if live then
		-- the jet's cursor and lock
		ETS.cx = clamp(T.x * T.ax * ETS.TDC_X_GAIN * MRAD, -ETS.VIEW, ETS.VIEW)
		ETS.cy = clamp((T.y0 + T.y * T.ay * ETS.TDC_Y_GAIN) * MRAD + ETS.TDC_Y_TRIM, -ETS.VIEW, ETS.VIEW)
		ETS.lock_id = (T.state == 2) and T.lock_id or nil
		ETS.lock_t = now
	else
		ETS.cx = clamp(ETS.cx + ETS.dir_x * ETS.RATE * DT, -ETS.VIEW, ETS.VIEW)
		ETS.cy = clamp(ETS.cy + ETS.dir_y * ETS.RATE * DT, -ETS.VIEW, ETS.VIEW)
	end
	ETS.h_la:set((ics and live and T.la > 0.5) and 1 or 0)
	local locked = nil
	for i = 1, ETS_MAX do
		local r, h = ETS.list[i], ETS.h[i]
		local show = false
		if r and ics then
			local sx, sy = ets_screen(r.brg, r.el, pitch, roll)
			show = math.sqrt(sx * sx + sy * sy) <= ETS.VIEW               -- on the glass only
			local is_lock = ETS.lock_id ~= nil and r.id == ETS.lock_id
			if is_lock then locked = r end
			if show then
				h.x:set(r.brg * MRAD); h.y:set(r.el * MRAD); h.c:set(r.code)
				h.v:set(is_lock and 2 or 1)
			end
		end
		if not show then h.v:set(0) end
	end
	local jet_lock = live and T.state == 2
	if jet_lock then
		set_digits(ETS.rng, T.dist * 10, 2)                          -- km, "12.3" (the jet's lock)
	elseif locked then
		ETS.lock_t = now
		ETS.cx, ETS.cy = ets_screen(locked.brg, locked.el, pitch, roll)   -- the cursor stays on it
		ETS.cx, ETS.cy = clamp(ETS.cx, -ETS.VIEW, ETS.VIEW), clamp(ETS.cy, -ETS.VIEW, ETS.VIEW)
		set_digits(ETS.rng, locked.dist * 10, 2)                     -- km, "12.3"
	elseif ETS.lock_id and (now - ETS.lock_t) > 3 then
		ETS.lock_id = nil                                              -- radar gone or off
	end
	ETS.h_lock:set((jet_lock or locked) and 1 or 0)
	ETS.h_cx:set(ETS.cx)
	ETS.h_cy:set(ETS.cy)
end

need_to_be_closed = false
