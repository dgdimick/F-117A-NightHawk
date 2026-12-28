-------------------------------------------------------------------------------
-- F-117A autopilot
--
-- The jet flies on the F-15C flight model, which ignores the Su-25T autopilot
-- commands, so this device flies the aircraft itself: it sends pitch / roll
-- stick commands (the same axis commands as your joystick) every frame.
--
--   inner loops : hold a pitch angle and a bank angle
--   outer loops : pitch for a climb rate (altitude hold), bank for a heading
--
-- Modes (keys in Input/F-117A, category Autopilot):
--   A        toggle attitude hold           LAlt+1  attitude hold
--   LAlt+2   altitude + bank hold           LAlt+3  level off, then altitude hold
--   LAlt+4/H barometric altitude hold       LAlt+5  radar altitude hold
--   LAlt+6   heading hold                   LAlt+9  disengage
--   LAlt+7   POD TRACK: turns towards where the ELINT pod is locked (a unit or a
--            ground point) and holds the altitude it had when engaged. Turning only:
--            it does not dive towards the pod. Without a lock it flies the last
--            bearing it had. The pod direction comes from the export bridge
--            (Scripts/F-117A_RWR_Export.lua, numbers POD_EXP_BASE in stores_defs.lua).
--   Mode-select panel under the HUD (each press toggles): SPD speed hold (throttle; works
--            alone or with any mode, your throttle switches it off), TOT POD TRACK,
--            SNAV heading hold, VNAV radar altitude hold, MAP DP fly to the selected
--            waypoint (route from the export bridge via STORES/stores.lua) holding the
--            altitude it had when engaged, stepping to the next waypoint when close.
--   LAlt+A (hold) override: you fly; on release the autopilot takes the new
--                 attitude / altitude / heading as its targets
-- It also disengages when you move the stick hard, and if the aircraft keeps
-- going away from what it is asked to do (see the safety section).
-------------------------------------------------------------------------------
local dev = GetSelf()
local DT = 0.02
make_default_activity(DT)

local sensor_data = get_base_data()

-------------------------------------------------------------------------------
-- settings you may want to tune
-------------------------------------------------------------------------------
-- Direction of the stick commands. If the jet pitches / rolls AWAY from the
-- target when the autopilot engages (it will switch itself off and say so),
-- change the matching value to -1.
AP_PITCH_SIGN = 1          -- +1: positive pitch command = nose up
AP_ROLL_SIGN  = 1          -- +1: positive roll command  = roll right

local MAX_STICK_PITCH = 0.6    -- largest stick deflection the autopilot uses
local MAX_STICK_ROLL  = 0.3    -- (was 0.5)

-- How fast the autopilot may move the stick (full travel per second). Stops it
-- from slamming the stick from side to side.
local STICK_SLEW_PITCH = 2.0
local STICK_SLEW_ROLL  = 1.5

-- pitch-angle loop (stick per radian, per rad/s, per rad*s)
local KP_PITCH, KD_PITCH, KI_PITCH = 2.0, 1.0, 0.6
-- bank-angle loop. The F-15C flight model turns stick into ROLL RATE, so the old,
-- higher gains (1.5 / 0.4 / 0.2) over-corrected: the jet rocked left and right with
-- growing swings until it rolled over and dived.
local KP_ROLL, KD_ROLL, KI_ROLL = 0.7, 0.25, 0.05
local INT_ROLL_LIMIT = 0.1

-- If the jet still rocks left and right (OSC_FLIPS swings of more than OSC_SWING
-- within OSC_WINDOW seconds) the roll gains are cut to 60 %, down to 25 % at most.
local OSC_SWING, OSC_FLIPS, OSC_WINDOW = math.rad(4), 4, 12
local OSC_SWING_PITCH = math.rad(2)  -- same for pitch (porpoising), smaller swings count

local MAX_PITCH  = math.rad(20)    -- pitch targets are limited to +-20 deg
local MAX_BANK   = math.rad(30)    -- bank targets are limited to +-30 deg
local HDG_GAIN   = 1.0             -- bank (rad) per heading error (rad) (was 1.5)
local HDG_BANK   = math.rad(20)    -- max bank when turning to a heading (HDG mode)
local ALT_HDG_BANK = math.rad(10)  -- max bank for the heading correction in altitude hold
local ALT_GAIN   = 0.10            -- climb rate (m/s) per metre of altitude error
local MAX_VS     = 10.0            -- m/s (about 2000 ft/min)
-- flight-path loop (climb-rate modes): pitch target = trim pitch + KP_GAMMA *
-- flight-path error; the trim pitch creeps by KI_GAMMA per second of error.
-- Lower both if it still porpoises; raise KI_GAMMA if it settles too slowly.
-- RADAR ALTITUDE HOLD (LAlt+5, VNAV button; 2026-11-21): keeps the height above the ground it had
-- when engaged (at least MIN). Climb rate = how fast the ground under the jet is rising or falling
-- (climb rate minus the change in radar height, smoothed) + RALT_GAIN * height error, so it follows
-- the terrain instead of waiting to be low. It may climb at CLIMB but descends at most at DESC; below
-- FLOOR x the set height it climbs at CLIMB whatever else. With no radar height (0 or less, e.g.
-- out of range) it holds the barometric altitude it last had.
-- Terrain ahead (export bridge, RALT_EXP_BASE / RALT_AHEAD_T in STORES/stores_defs.lua - same numbers
-- here): the height above the ground at points 1..15 s ahead. For each, the climb rate that reaches
-- the set height by then; the largest one is flown if it is more than the above.
local RAD = {MIN_PITCH = math.rad(-8), MIN = 46, RALT_GAIN = 0.3, CLIMB = 60, DESC = 30, FLOOR = 0.6, TAU_H = 0.2, TAU_G = 0.4,
             h = nil, ground = 0, baro = nil,
             EXP = 11800, AHEAD_T = {1, 2, 3, 4, 6, 8, 10, 12, 15}, inbuf = {}, ahead = {}, ahead_at = -100}
local KP_GAMMA   = 0.8             -- rad of pitch per rad of flight-path error
local KI_GAMMA   = 0.25            -- rad of trim pitch per (rad * s)

local HARD_STICK = 0.35            -- your stick beyond this disengages the autopilot

-------------------------------------------------------------------------------
-- commands
-------------------------------------------------------------------------------
local CMD = {
	TOGGLE   = 10940,  -- A
	ATT      = 10941,  -- LAlt+1
	ALT_BANK = 10942,  -- LAlt+2
	LEVEL    = 10943,  -- LAlt+3
	BARO     = 10944,  -- LAlt+4 / H
	RADAR    = 10945,  -- LAlt+5
	HDG      = 10946,  -- LAlt+6
	OVR_ON   = 10947,  -- LAlt+A pressed
	OVR_OFF  = 10948,  -- LAlt+A released
	OFF      = 10949,  -- LAlt+9
	BARO_H   = 10950,  -- H (same as BARO)
	ATT_SW   = 10951,  -- cockpit ATT HOLD switch: toggles the autopilot
	ALT_SW   = 10952,  -- cockpit ALT HOLD switch: toggles altitude hold
	POD      = 11410,  -- LAlt+7 POD TRACK
	-- mode-select panel buttons under the HUD (SYSTEM/ext_sys.lua BX.MP): each press toggles
	TOG_SPD  = 11411,  -- SPD: speed hold (throttle), on its own or with any other mode
	TOG_NAV  = 11412,  -- MAP DP: fly to the selected waypoint, holding the present altitude
	TOG_HDG  = 11413,  -- SNAV: attitude hold (heading hold until 2026-11-22; LAlt+6 still does heading)
	TOG_RALT = 11414,  -- VNAV: radar altitude hold (was barometric until 2026-11-21; ALT button / H do that)
	TOG_POD  = 11415,  -- TOT: POD TRACK
	TOG_ILS  = 11970,  -- ILS: steer towards the ILS station, holding the barometric altitude
	TOG_STR  = 11971,  -- STR: fly to the steerpoint selected on the MFD STEER page (CDU keypad, SYSTEM/ext_sys.lua BX.CDU)
	-- from the export bridge (same numbers as POD_EXP_BASE in STORES/stores_defs.lua)
	POD_LOCK = 11600,  -- 1 = pod locked, bearing valid (sent last); 0 = no lock
	POD_BRG  = 11601,  -- bearing of the locked target relative to the nose, rad clockwise
}
-- cockpit CAS panel switches follow the autopilot (mainpanel_init.lua, args 896/897)
local ATT_SW_POS = get_param_handle("F117_AP_ATT_SW")
local ALT_SW_POS = get_param_handle("F117_AP_ALT_SW")
for _, c in pairs(CMD) do dev:listen_command(c) end
dev:listen_command(2004)            -- thrust axis: to see your own throttle (SPD.CMD_AXIS below)
for k = 0, 9 do dev:listen_command(11800 + k) end   -- terrain ahead (RAD.EXP below)
for k = 0, 4 do dev:listen_command(11910 + k) end   -- ILS from the export bridge (ILS table below)
for k = 0, 4 do dev:listen_command(11974 + k) end   -- steerpoint from the export bridge (STR table below)

-- DCS axis commands
local AXIS_PITCH, AXIS_ROLL = 2001, 2002
dev:listen_command(AXIS_PITCH)     -- to see your own stick
dev:listen_command(AXIS_ROLL)

-------------------------------------------------------------------------------
-- helpers
-------------------------------------------------------------------------------
local function read(name)
	local f = sensor_data[name]
	if f then
		local ok, v = pcall(f)
		if ok and type(v) == "number" then return v end
	end
	return 0
end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function wrap_pi(a) return (a + math.pi) % (2 * math.pi) - math.pi end

-- On-screen autopilot messages (mode changes / why it switched off).
-- Off by default; set to true to see them again.
local SHOW_MESSAGES = false

local function message(text)
	if not SHOW_MESSAGES then return end
	pcall(function() print_message_to_user("AUTOPILOT: " .. text) end)
end

local AP_STATE = get_param_handle("F117_AP_MODE")   -- for a future cockpit light

-------------------------------------------------------------------------------
-- state
-------------------------------------------------------------------------------
local MODE_NAMES = {
	att = "ATTITUDE HOLD", alt_bank = "ALTITUDE + BANK HOLD", level = "LEVEL OFF",
	baro = "BARO ALTITUDE HOLD", radar = "RADAR ALTITUDE HOLD", hdg = "HEADING HOLD",
	pod = "POD TRACK", nav = "STEER TO WAYPOINT", ils = "STEER TO ILS", str = "STEER TO STEERPOINT",
}
local MODE_NUM = {att = 1, alt_bank = 2, level = 3, baro = 4, radar = 5, hdg = 6, pod = 7, nav = 8, ils = 9, str = 10}

-- STR (the STR button of the mode-select panel; 2026-11-23, user): flies to the steerpoint selected on the STEER page,
-- at its altitude if it has one, else the altitude held on engaging. The export bridge (STR_EXP_BASE = 11974) turns the
-- steerpoint's latitude / longitude into: 11974 its number, 11976 bearing off the nose (rad), 11977 distance (nm),
-- 11978 its altitude (m, -1 = none), 11975 state (1 = valid, sent last). Close to it the next steerpoint that is set is
-- selected (11979 -> SYSTEM/ext_sys.lua); with no other one it keeps circling this one.
local STR = {t = -100, state = 0, rel = 0, dist = 99, alt = -1, num = 0, in_rel = 0, in_dist = 99, in_alt = -1, in_num = 0,
             NEXT_NM = 0.25, PASS_NM = 1.5, CMD_NEXT = 11979, stepped_from = nil, min_d = 99, min_num = 0, adv = 0,
             ADV = get_param_handle("F117_STR_ADV"), KNOB = get_param_handle("F117_SP_KNOB")}

-- MAP DP (nav): the waypoint being flown to, from STORES/stores.lua (export bridge route):
-- bearing off the nose (rad, clockwise), distance (nm), 1 while valid, its number. Within
-- NAV.NEXT_NM of it the next waypoint is selected (the sim's "next waypoint" command, 102).
local NAV = {valid = get_param_handle("F117_NAV_AP_VALID"), rel = get_param_handle("F117_NAV_AP_REL"),
             dist = get_param_handle("F117_NAV_AP_DIST"), num = get_param_handle("F117_NAV_AP_NUM"),
             NEXT_NM = 0.8, CMD_NEXT = 102, stepped_from = nil}

-- ILS (the ILS button of the mode-select panel; 2026-11-23, user): steers towards the ILS station tuned on the
-- ILS panel and holds the barometric altitude it had when engaged. Nothing more: no glideslope, no landing.
-- The bearing comes from the export bridge (ILS_EXP_BASE = 11910, STORES/stores_defs.lua): bearing of the
-- station off the nose (rad, clockwise), 1+ while a station is in range. Without one it holds its heading.
local ILS = {t = -100, state = 0, rel = 0, in_rel = 0}
-- SPD: speed hold (2026-11-20, second version). Holds the indicated airspeed it had when switched
-- on. It starts from where the throttle is (no jump) and every frame nudges the throttle:
--   forward while slower than the set speed, back while faster,
--   less as the speed is already moving the right way (so it does not overshoot).
-- throttle rate (per s) = KI * speed error (m/s) - KD * acceleration (m/s^2), at most RATE.
-- The throttle goes out on the thrust axis 2004 as SIGN * (1 - 2 * throttle) (0 idle .. 1 full).
-- The axis direction is taken from your own throttle axis if it has moved (its value against
-- the throttle position), else checked 0.3 s after switching on and flipped if the throttle went
-- the other way. Moving your own throttle switches speed hold off.
local SPD = {on = false, ias_t = 0, thr = 0.6, sign = nil, check = 0, wrong = 0,
             KI = 0.012, KD = 0.04, RATE = 0.15, MAX = 1.0, MIN = 0.0,
             ias_prev = nil, acc = 0,
             CMD_AXIS = 2004, P_ON = get_param_handle("F117_AP_SPD"), sending = false, pilot = nil}
local function throttle_pos()
	local l, r = read("getThrottleLeftPosition"), read("getThrottleRightPosition")
	if l > 1.5 then l = l / 100 end
	if r > 1.5 then r = r / 100 end
	return clamp(math.max(l, r), 0, 1)
end

local ap = {
	mode = nil,            -- nil = off
	override = false,
	pitch_t = 0, bank_t = 0, hdg_t = 0, alt_t = 0,
	int_p = 0, int_r = 0, trim_p = 0,
	level_ok = 0,          -- time spent level (LEVEL mode)
	bad = 0,               -- time spent diverging (safety)
	-- ELINT pod (POD TRACK): bearing waiting for its "update complete", the heading
	-- the pod points along, and when the pod last had a lock
	pod_brg_in = 0, pod_hdg = nil, pod_t = -100, pod_lost_msg = false,
}
local sending = false      -- true while we dispatch our own stick commands
local sent_p, sent_r = 0, 0
local pilot_p, pilot_r = 0, 0
local prev_pitch, prev_roll, q_f, p_f = nil, nil, 0, 0
local out_p, out_r = 0, 0  -- stick the autopilot is holding (slew-limited)
local roll_scale = 1       -- roll gain multiplier (cut when the jet rocks)
local pitch_scale = 1      -- pitch gain multiplier (cut when the jet porpoises)
local osc   = {sign = 0, peak = 0, flips = {}}
local osc_p = {sign = 0, peak = 0, flips = {}}
local t_now = 0

-- true when the error has swung across zero (by more than 'swing') OSC_FLIPS times
-- within OSC_WINDOW seconds
local function rocking(o, e, swing)
	local sg = (e > 0) and 1 or -1
	o.peak = math.max(o.peak, math.abs(e))
	if o.sign ~= 0 and sg ~= o.sign then
		if o.peak > swing then o.flips[#o.flips + 1] = t_now end
		o.peak = 0
	end
	o.sign = sg
	local recent = {}
	for _, ft in ipairs(o.flips) do
		if t_now - ft < OSC_WINDOW then recent[#recent + 1] = ft end
	end
	o.flips = recent
	if #o.flips >= OSC_FLIPS then
		o.flips = {}
		return true
	end
	return false
end

local function now_state()
	return {
		pitch = read("getPitch"),
		roll  = read("getRoll"),
		hdg   = read("getMagneticHeading"),
		baro  = read("getBarometricAltitude"),
		radar = read("getRadarAltitude"),
		vs    = read("getVerticalVelocity"),
		tas   = math.max(read("getTrueAirSpeed"), 50),
		aoa   = read("getAngleOfAttack"),
	}
end

local function send(p, r)
	sending = true
	pcall(dispatch_action, nil, AXIS_PITCH, AP_PITCH_SIGN * p)
	pcall(dispatch_action, nil, AXIS_ROLL,  AP_ROLL_SIGN * r)
	sending = false
	sent_p, sent_r = p, r
end

-- hand the controls back: put the stick where your joystick actually is
local function release_controls()
	sending = true
	pcall(dispatch_action, nil, AXIS_PITCH, pilot_p)
	pcall(dispatch_action, nil, AXIS_ROLL,  pilot_r)
	sending = false
end

local function capture(s)
	-- current attitude / altitude / heading become the targets
	ap.pitch_t = clamp(s.pitch, -MAX_PITCH, MAX_PITCH)
	ap.bank_t  = clamp(s.roll, -MAX_BANK, MAX_BANK)
	if math.abs(s.roll) < math.rad(5) then ap.bank_t = 0 end
	ap.hdg_t   = s.hdg
	ap.alt_t   = (ap.mode == "radar") and math.max(s.radar, RAD.MIN) or s.baro
	if ap.mode == "radar" then RAD.h, RAD.ground, RAD.baro = nil, 0, s.baro end
	ap.trim_p  = clamp(s.pitch, -MAX_PITCH, MAX_PITCH)   -- flight-path loop starts from here
	ap.bad     = 0
end

local function engage(mode)
	local s = now_state()
	local was_on = ap.mode ~= nil
	ap.mode = mode
	ap.override = false
	ap.level_ok = 0
	if not was_on then
		ap.int_p, ap.int_r = 0, 0
		out_p, out_r = pilot_p, pilot_r       -- start from where your stick is
		roll_scale, pitch_scale = 1, 1
		osc   = {sign = 0, peak = 0, flips = {}}
		osc_p = {sign = 0, peak = 0, flips = {}}
	end
	capture(s)
	AP_STATE:set(MODE_NUM[mode])
	if mode == "baro" or mode == "alt_bank" then
		message(string.format("%s %.0f ft", MODE_NAMES[mode], ap.alt_t * 3.28084))
	elseif mode == "radar" then
		message(string.format("%s %.0f ft AGL", MODE_NAMES[mode], ap.alt_t * 3.28084))
	elseif mode == "hdg" then
		message(string.format("%s %03.0f", MODE_NAMES[mode], (math.deg(ap.hdg_t) % 360)))
	elseif mode == "nav" then
		NAV.stepped_from = nil
		message(string.format("%s %.0f ft%s", MODE_NAMES[mode], ap.alt_t * 3.28084,
			((NAV.valid:get() or 0) > 0.5) and "" or " - NO ROUTE DATA, HOLDING HEADING"))
	elseif mode == "str" then
		STR.stepped_from = nil
		message(string.format("%s %.0f ft", MODE_NAMES[mode], ap.alt_t * 3.28084))
	elseif mode == "ils" then
		message(string.format("%s %.0f ft", MODE_NAMES[mode], ap.alt_t * 3.28084))
	elseif mode == "pod" then
		-- no pod lock yet: fly the current heading until there is one
		if t_now - ap.pod_t > 1.0 or not ap.pod_hdg then ap.pod_hdg = s.hdg end
		ap.pod_lost_msg = false
		message(string.format("%s %.0f ft%s", MODE_NAMES[mode], ap.alt_t * 3.28084,
			(t_now - ap.pod_t > 1.0) and " - NO POD LOCK, HOLDING HEADING" or ""))
	else
		message(MODE_NAMES[mode])
	end
end

local function disengage(reason)
	if not ap.mode then return end
	ap.mode = nil
	ap.override = false
	AP_STATE:set(0)
	release_controls()
	message("OFF" .. (reason and (" - " .. reason) or ""))
end

-------------------------------------------------------------------------------
function post_initialize()
	AP_STATE:set(0)
	SPD.P_ON:set(0)
end

-- speed hold on / off
local function speed_hold(on)
	if on then
		SPD.on = true
		SPD.ias_t = read("getIndicatedAirSpeed")
		local pos = throttle_pos()
		SPD.thr, SPD.check, SPD.wrong = pos, 0, 0
		SPD.ias_prev, SPD.acc = nil, 0
		-- axis direction from your own throttle axis, if it has sent a value: value = sign * (1 - 2 * pos)
		if SPD.pilot and math.abs(1 - 2 * pos) > 0.04 and math.abs(SPD.pilot) > 0.04 then
			SPD.sign = (SPD.pilot * (1 - 2 * pos) >= 0) and 1 or -1
		end
		SPD.sign = SPD.sign or 1
		message(string.format("SPEED HOLD %.0f KT", SPD.ias_t * 1.943844))
	else
		SPD.on = false
		message("SPEED HOLD OFF")
	end
	SPD.P_ON:set(SPD.on and 1 or 0)
end

-- mode-select panel buttons: the same button again switches that mode off
local function toggle(mode)
	if ap.mode == mode then disengage() else engage(mode) end
end

function SetCommand(command, value)
	if command == SPD.CMD_AXIS then
		if SPD.sending then return end
		-- your throttle moved: speed hold off
		local v = value or 0
		if SPD.on and SPD.pilot and math.abs(v - SPD.pilot) > 0.05 then speed_hold(false) end
		SPD.pilot = v
		return
	end
	if command >= RAD.EXP and command <= RAD.EXP + #RAD.AHEAD_T then
		if command == RAD.EXP then
			local n = math.floor((value or 0) + 0.5)
			RAD.ahead = {}
			for k = 1, math.min(n, #RAD.AHEAD_T) do RAD.ahead[k] = RAD.inbuf[k] end
			RAD.ahead_at = t_now
		else
			RAD.inbuf[command - RAD.EXP] = value or 0
		end
		return
	end
	if command >= 11910 and command <= 11914 then
		-- ILS from the export bridge: the bearing first, the state last ("update complete")
		if command == 11911 then ILS.in_rel = value or 0
		elseif command == 11910 then
			ILS.state, ILS.t, ILS.rel = math.floor((value or 0) + 0.5), t_now, ILS.in_rel
		end
		return
	end
	if command >= 11974 and command <= 11978 then
		-- steerpoint from the export bridge: values first, the state last ("update complete")
		if command == 11974 then STR.in_num = math.floor((value or 0) + 0.5)
		elseif command == 11976 then STR.in_rel = value or 0
		elseif command == 11977 then STR.in_dist = value or 99
		elseif command == 11978 then STR.in_alt = value or -1
		else
			STR.state, STR.t, STR.rel, STR.dist, STR.alt, STR.num =
				math.floor((value or 0) + 0.5), t_now, STR.in_rel, STR.in_dist, STR.in_alt, STR.in_num
		end
		return
	end
	if command == CMD.TOG_STR then toggle("str") return end
	if command == CMD.TOG_ILS then toggle("ils") return end
	if command == CMD.TOG_SPD then speed_hold(not SPD.on) return end
	if command == CMD.TOG_NAV then toggle("nav") return end
	if command == CMD.TOG_HDG then toggle("att") return end    -- SNAV button: attitude hold (2026-11-22, user)
	if command == CMD.TOG_RALT then toggle("radar") return end
	if command == CMD.TOG_POD then toggle("pod") return end
	if command == AXIS_PITCH or command == AXIS_ROLL then
		if sending then return end
		-- your joystick moved
		if command == AXIS_PITCH then pilot_p = value or 0 else pilot_r = value or 0 end
		if ap.mode and not ap.override then
			if math.abs(value or 0) > HARD_STICK then
				disengage("stick input")
			end
		end
		return
	end

	-- ELINT pod direction from the export bridge (about 10 times a second)
	if command == CMD.POD_BRG then
		ap.pod_brg_in = value or 0
		return
	elseif command == CMD.POD_LOCK then
		if (value or 0) > 0.5 then
			-- the heading the pod points along = our heading + its bearing off the nose
			ap.pod_hdg = wrap_pi(read("getMagneticHeading") + ap.pod_brg_in)
			ap.pod_t = t_now
			ap.pod_lost_msg = false
		end
		return
	end

	if command == CMD.TOGGLE then
		if ap.mode then disengage() else engage("att") end
	elseif command == CMD.ATT      then engage("att")
	elseif command == CMD.ALT_BANK then engage("alt_bank")
	elseif command == CMD.LEVEL    then engage("level")
	elseif command == CMD.BARO or command == CMD.BARO_H then engage("baro")
	elseif command == CMD.RADAR    then engage("radar")
	elseif command == CMD.HDG      then engage("hdg")
	elseif command == CMD.POD      then engage("pod")
	elseif command == CMD.OFF      then disengage()
	elseif command == CMD.ATT_SW then
		if ap.mode then disengage() else engage("att") end
	elseif command == CMD.ALT_SW then
		local m = ap.mode
		if m == "baro" or m == "radar" or m == "alt_bank" or m == "pod" or m == "nav" or m == "str" then engage("att") else engage("baro") end
	elseif command == CMD.OVR_ON then
		if ap.mode then ap.override = true; release_controls() end
	elseif command == CMD.OVR_OFF then
		if ap.mode and ap.override then
			ap.override = false
			capture(now_state())
			ap.int_p, ap.int_r = 0, 0
			out_p, out_r = pilot_p, pilot_r
		end
	end
end

-------------------------------------------------------------------------------
-- per-frame control
-------------------------------------------------------------------------------
local function pitch_for_climb_rate(s, vs_cmd, min_pitch)
	min_pitch = min_pitch or -MAX_PITCH
	-- Steer the flight path (from the climb rate), not pitch + AoA: the old
	-- version added the measured AoA to the pitch target, and AoA jumps whenever
	-- the nose moves, so every pitch change asked for more of the same - the
	-- jet porpoised until it stalled or hit the ground.
	local gamma_c = math.asin(clamp(vs_cmd / s.tas, -0.5, 0.5))   -- wanted
	local gamma   = math.asin(clamp(s.vs / s.tas, -0.9, 0.9))     -- actual
	local e = gamma_c - gamma
	ap.trim_p = clamp(ap.trim_p + KI_GAMMA * e * DT, min_pitch, MAX_PITCH)
	return clamp(ap.trim_p + KP_GAMMA * e, min_pitch, MAX_PITCH)
end

-- speed hold: throttle = trim + KP * speed error; the trim creeps by KI per second of error.
-- Every second: if the throttle went the other way from where it was sent, flip the axis.
local function speed_update(s)
	if not SPD.on then return end
	if read("getRadarAltitude") < 3 and s.tas < 70 then speed_hold(false) return end
	-- the airspeed now, and how fast it is changing (filtered)
	local ias = read("getIndicatedAirSpeed")                          -- m/s
	if SPD.ias_prev then
		SPD.acc = SPD.acc + (((ias - SPD.ias_prev) / DT) - SPD.acc) * 0.05
	end
	SPD.ias_prev = ias
	local e = SPD.ias_t - ias                                         -- + = too slow
	-- nudge the throttle: forward when slow, back when fast, easing off while the speed is
	-- already heading for the set speed
	local rate = clamp(SPD.KI * e - SPD.KD * SPD.acc, -SPD.RATE, SPD.RATE)
	SPD.thr = clamp(SPD.thr + rate * DT, SPD.MIN, SPD.MAX)
	SPD.sending = true
	pcall(dispatch_action, nil, SPD.CMD_AXIS, SPD.sign * (1 - 2 * SPD.thr))
	SPD.sending = false
	-- direction check: did the throttle go where it was sent, or to the mirror position?
	SPD.check = SPD.check + DT
	if SPD.check >= 0.1 then
		SPD.check = 0
		local pos = throttle_pos()
		if math.abs(pos - SPD.thr) > 0.15 and math.abs(pos - (1 - SPD.thr)) < 0.1 then
			SPD.sign = -SPD.sign
			SPD.wrong = SPD.wrong + 1
			if SPD.wrong > 3 then speed_hold(false) message("SPEED HOLD - THROTTLE NOT FOLLOWING") end
		end
	end
end

function update()
	t_now = t_now + DT
	local s = now_state()

	-- body rates from the change in attitude (filtered)
	if prev_pitch then
		q_f = q_f + (((s.pitch - prev_pitch) / DT) - q_f) * 0.3
		p_f = p_f + ((wrap_pi(s.roll - prev_roll) / DT) - p_f) * 0.3
	end
	prev_pitch, prev_roll = s.pitch, s.roll

	-- CAS panel switches: ATT HOLD up while the autopilot is on, ALT HOLD up in
	-- an altitude mode (they drop back when the autopilot disengages)
	local am = ap.mode
	ATT_SW_POS:set(am and 1 or 0)
	ALT_SW_POS:set((am == "baro" or am == "radar" or am == "alt_bank" or am == "pod" or am == "nav" or am == "str") and 1 or 0)

	speed_update(s)

	if not ap.mode or ap.override then return end

	-- on the ground: never fly
	if read("getRadarAltitude") < 3 and s.tas < 70 then
		disengage("on ground")
		return
	end

	---------------------------------------------------------------- targets
	local pitch_c, bank_c = ap.pitch_t, ap.bank_t
	local m = ap.mode

	if m == "level" then
		bank_c  = 0
		pitch_c = pitch_for_climb_rate(s, 0)
		if math.abs(s.roll) < math.rad(3) and math.abs(s.vs) < 1.0 then
			ap.level_ok = ap.level_ok + DT
			if ap.level_ok > 2 then
				ap.mode = "baro"
				ap.alt_t = s.baro
				AP_STATE:set(MODE_NUM.baro)
				message(string.format("LEVEL - %s %.0f ft", MODE_NAMES.baro, s.baro * 3.28084))
			end
		else
			ap.level_ok = 0
		end
	elseif m == "baro" or m == "radar" or m == "alt_bank" then
		local vs_cmd, min_p
		if m == "radar" then
			min_p = RAD.MIN_PITCH
			if s.radar > 0 then
				-- smoothed radar height and how fast the ground below is rising (m/s)
				local h_prev = RAD.h or s.radar
				RAD.h = h_prev + (s.radar - h_prev) * clamp(DT / RAD.TAU_H, 0, 1)
				local ground = s.vs - (RAD.h - h_prev) / DT
				RAD.ground = RAD.ground + (ground - RAD.ground) * clamp(DT / RAD.TAU_G, 0, 1)
				RAD.baro = s.baro
				vs_cmd = RAD.ground + RAD.RALT_GAIN * (ap.alt_t - RAD.h)
				if t_now - RAD.ahead_at < 0.5 then              -- terrain ahead: climb in time
					for k, c in pairs(RAD.ahead) do
						local t = RAD.AHEAD_T[k]
						if t and c then vs_cmd = math.max(vs_cmd, (ap.alt_t - c) / t) end
					end
				end
				-- never descend faster than would use up the height above the floor in 5 s
				local desc = clamp((RAD.h - RAD.FLOOR * ap.alt_t) / 5, 0, RAD.DESC)
				vs_cmd = clamp(vs_cmd, -desc, RAD.CLIMB)
				if RAD.h < RAD.FLOOR * ap.alt_t then vs_cmd = RAD.CLIMB end
			else
				vs_cmd = clamp(ALT_GAIN * ((RAD.baro or s.baro) - s.baro), -MAX_VS, MAX_VS)
			end
		else
			vs_cmd = clamp(ALT_GAIN * (ap.alt_t - s.baro), -MAX_VS, MAX_VS)
		end
		pitch_c = pitch_for_climb_rate(s, vs_cmd, min_p)
		if m ~= "alt_bank" then
			-- wings level on the captured heading (gentle heading correction only)
			bank_c = clamp(HDG_GAIN * wrap_pi(ap.hdg_t - s.hdg), -ALT_HDG_BANK, ALT_HDG_BANK)
		end
	elseif m == "hdg" then
		bank_c  = clamp(HDG_GAIN * wrap_pi(ap.hdg_t - s.hdg), -HDG_BANK, HDG_BANK)
		pitch_c = pitch_for_climb_rate(s, 0)
	elseif m == "nav" then
		-- turn towards the waypoint being flown to and hold the altitude captured on engaging;
		-- close to it, select the next one (once per waypoint). Without route data: hold heading.
		if (NAV.valid:get() or 0) > 0.5 then
			ap.hdg_t = wrap_pi(s.hdg + (NAV.rel:get() or 0))
			local num = NAV.num:get() or 0
			if (NAV.dist:get() or 99) < NAV.NEXT_NM and NAV.stepped_from ~= num then
				NAV.stepped_from = num
				pcall(dispatch_action, nil, NAV.CMD_NEXT)
			end
		end
		bank_c  = clamp(HDG_GAIN * wrap_pi(ap.hdg_t - s.hdg), -HDG_BANK, HDG_BANK)
		pitch_c = pitch_for_climb_rate(s, clamp(ALT_GAIN * (ap.alt_t - s.baro), -MAX_VS, MAX_VS))
	elseif m == "ils" then
		-- turn towards the ILS station (a fresh bearing from the bridge) or hold the heading, and hold the
		-- barometric altitude captured on engaging
		local hdg_c = ap.hdg_t
		if (t_now - ILS.t) < 1.0 and ILS.state >= 1 then
			ap.hdg_t = wrap_pi(s.hdg + ILS.rel)
			hdg_c = ap.hdg_t
		end
		bank_c  = clamp(HDG_GAIN * wrap_pi(hdg_c - s.hdg), -HDG_BANK, HDG_BANK)
		pitch_c = pitch_for_climb_rate(s, clamp(ALT_GAIN * (ap.alt_t - s.baro), -MAX_VS, MAX_VS))
	elseif m == "str" then
		-- turn towards the selected steerpoint (a fresh bearing from the bridge) or hold the heading; fly its altitude
		-- if it has one; close to it, select the next steerpoint
		if (t_now - STR.t) < 1.0 and STR.state >= 1 then
			ap.hdg_t = wrap_pi(s.hdg + STR.rel)
			-- (2026-11-23, user: it must hold its altitude: the steerpoint's own altitude is no longer flown to, only
			-- shown by the HUD diamond; the altitude captured on engaging stays the target)
			-- (2026-11-23, user) with the CDU NAV knob on AUTO: once the steerpoint is flown over (within NEXT_NM, or
			-- closer than PASS_NM and now opening again) go on to the next one, through the counter param F117_STR_ADV
			-- that SYSTEM/ext_sys.lua watches. On MAN the selected steerpoint is kept.
			if STR.min_num ~= STR.num then STR.min_num, STR.min_d = STR.num, 99 end
			if STR.dist < STR.min_d then STR.min_d = STR.dist end
			local auto = math.abs((STR.KNOB:get() or 0) - 5 / 9) < 0.03
			local over = STR.dist < STR.NEXT_NM or (STR.min_d < STR.PASS_NM and STR.dist > STR.min_d + 0.1)
			if auto and over and STR.stepped_from ~= STR.num then
				STR.stepped_from = STR.num
				STR.adv = STR.adv + 1
				STR.ADV:set(STR.adv)
			end
		end
		bank_c  = clamp(HDG_GAIN * wrap_pi(ap.hdg_t - s.hdg), -HDG_BANK, HDG_BANK)
		pitch_c = pitch_for_climb_rate(s, clamp(ALT_GAIN * (ap.alt_t - s.baro), -MAX_VS, MAX_VS))
	elseif m == "pod" then
		-- turn onto the pod's heading (the last one, if the lock has gone) and hold
		-- the altitude captured on engaging
		if t_now - ap.pod_t > 1.0 and not ap.pod_lost_msg then
			ap.pod_lost_msg = true
			message("POD TRACK - NO POD LOCK, HOLDING LAST BEARING")
		end
		local hdg_c = ap.pod_hdg or ap.hdg_t
		bank_c  = clamp(HDG_GAIN * wrap_pi(hdg_c - s.hdg), -HDG_BANK, HDG_BANK)
		pitch_c = pitch_for_climb_rate(s, clamp(ALT_GAIN * (ap.alt_t - s.baro), -MAX_VS, MAX_VS))
	elseif m == "att" then
		if ap.bank_t == 0 then
			bank_c = clamp(HDG_GAIN * wrap_pi(ap.hdg_t - s.hdg), -HDG_BANK, HDG_BANK)
		end
	end

	---------------------------------------------------------------- inner loops
	local e_p = pitch_c - s.pitch
	local e_r = wrap_pi(bank_c - s.roll)

	-- rocking detectors: error changing sign after a real swing, several times
	if rocking(osc, e_r, OSC_SWING) then
		roll_scale = math.max(0.25, roll_scale * 0.6)
		message(string.format("ROLL GAIN REDUCED TO %.0f%%", roll_scale * 100))
	end
	if rocking(osc_p, e_p, OSC_SWING_PITCH) then
		pitch_scale = math.max(0.25, pitch_scale * 0.6)
		message(string.format("PITCH GAIN REDUCED TO %.0f%%", pitch_scale * 100))
	end

	ap.int_p = clamp(ap.int_p + KI_PITCH * e_p * DT, -0.3, 0.3)
	ap.int_r = clamp(ap.int_r + KI_ROLL  * e_r * DT, -INT_ROLL_LIMIT, INT_ROLL_LIMIT)

	local cmd_p = clamp(pitch_scale * (KP_PITCH * e_p - KD_PITCH * q_f) + ap.int_p, -MAX_STICK_PITCH, MAX_STICK_PITCH)
	local cmd_r = clamp(roll_scale * (KP_ROLL * e_r - KD_ROLL * p_f) + ap.int_r, -MAX_STICK_ROLL, MAX_STICK_ROLL)

	-- move the stick smoothly towards the command
	out_p = clamp(cmd_p, out_p - STICK_SLEW_PITCH * DT, out_p + STICK_SLEW_PITCH * DT)
	out_r = clamp(cmd_r, out_r - STICK_SLEW_ROLL  * DT, out_r + STICK_SLEW_ROLL  * DT)

	send(out_p, out_r)

	---------------------------------------------------------------- safety
	-- If the aircraft keeps moving AWAY from the targets for a whole second, the
	-- stick direction is probably reversed (AP_PITCH_SIGN / AP_ROLL_SIGN). (Short
	-- overshoots while settling are handled by the rocking detectors above, so this
	-- no longer trips on them: it used to switch off with the jet nose-down.)
	local bad_p = math.abs(e_p) > math.rad(8)  and e_p * q_f < 0 and math.abs(q_f) > math.rad(2)
	local bad_r = math.abs(e_r) > math.rad(15) and e_r * p_f < 0 and math.abs(p_f) > math.rad(5)
	if bad_p or bad_r then ap.bad = ap.bad + DT else ap.bad = 0 end
	if ap.bad > 1.0 then
		local which = bad_p and "PITCH" or "ROLL"
		disengage("aircraft not following (" .. which .. " direction?)")
	-- (was 60 / 75 deg: by then the jet was already rolling into a dive; the autopilot
	--  never asks for more than 20 deg pitch / 30 deg bank, so give it back earlier)
	elseif math.abs(s.pitch) > math.rad(40) or math.abs(s.roll) > math.rad(55) then
		disengage("attitude limit")
	end
end

need_to_be_closed = false
