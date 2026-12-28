-------------------------------------------------------------------------------
-- F-117A system device
-- Reads flight/engine data from the sim every frame and publishes it as
-- cockpit parameters (F117_*). mainpanel_init.lua maps those parameters onto
-- the needles / drums / lamps of the F-15C cockpit model.
-------------------------------------------------------------------------------
dofile(LockOn_Options.script_path .. "command_defs.lua")

local dev = GetSelf()
local update_time_step = 0.02
make_default_activity(update_time_step)

local sensor_data = get_base_data()

-------------------------------------------------------------------------------
-- unit conversions
-------------------------------------------------------------------------------
local MS_TO_KTS  = 1.943844
local M_TO_FT    = 3.280840
local KG_TO_LB   = 2.204623
local RAD_TO_DEG = 57.29578

-------------------------------------------------------------------------------
-- helpers
-------------------------------------------------------------------------------
local function read(name)
	local f = sensor_data[name]
	if f then
		local ok, v = pcall(f)
		if ok and type(v) == "number" then
			return v
		end
	end
	return 0
end

local function clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- first-order lag so derived gauges (oil, hydraulics, nozzles) don't snap
local function lag(current, target, rate)
	return current + (target - current) * clamp(rate * update_time_step, 0, 1)
end

-- Odometer style drum value (0..1, 0.1 per digit) for the digit at `place`
-- (1, 10, 100, ...).
--   resolution = place value of the lowest (continuously turning) drum of the
--                counter; this drum only rolls while that lowest drum turns 9 -> 0.
--   resolution == nil -> this IS the lowest drum, turn it continuously.
local function drum(value, place, resolution)
	if value < 0 then value = 0 end
	if not resolution then
		return ((value / place) % 10) / 10
	end
	local digit = math.floor(value / place) % 10
	local rem   = value % place
	local roll  = 0
	if rem > place - resolution then
		roll = (rem - (place - resolution)) / resolution
	end
	return (digit + roll) / 10
end

-- Main electrical power, 0 (off) .. 1 (on), following the EXT PWR switch with a short
-- lag. Gauges and lamps that need main power are scaled by it, so they sink to zero /
-- go dark without power. Pitot-static and standby instruments (airspeed, altimeters,
-- vertical velocity, compass, clock, accelerometer, slip ball) do not need power.
local pwr_level = 1
local POWERED_PREFIX = {"F117_RPM_", "F117_FTIT_", "F117_FF_", "F117_NOZ_", "F117_OIL_",
                        "F117_HYD_", "F117_FUEL_", "F117_AOA_", "F117_TURN", "F117_LAMP_",
                        "F117_FAN_", "F117_EGT_", "F117_RALT_"}
local POWERED_NAME = {F117_GEAR_N = true, F117_GEAR_L = true, F117_GEAR_R = true,
                      F117_FLAP_LAMP = true}

local params = {}
local powered = {}
local function set(name, value)
	local h = params[name]
	if not h then
		h = get_param_handle(name)
		params[name] = h
		local p = POWERED_NAME[name] or false
		for _, prefix in ipairs(POWERED_PREFIX) do
			if name:sub(1, #prefix) == prefix then p = true end
		end
		powered[name] = p
	end
	if powered[name] then value = value * pwr_level end
	h:set(value)
end

-- On-screen text (overspeed / over-G / gear warnings, afterburner notices, lamp test and
-- model part test read-outs). Off; set to true to see them again.
local SHOW_MESSAGES = false
local function say(msg, seconds)
	if not SHOW_MESSAGES then return end
	if print_message_to_user then pcall(print_message_to_user, msg, seconds or 2) end
end

-------------------------------------------------------------------------------
-- state
-------------------------------------------------------------------------------
local oil_l, oil_r = 0, 0
local hyd_pc1, hyd_pc2, hyd_utl = 0, 0, 0
local noz_l, noz_r = 100, 100

local FUEL_LOW_LBS = 1500

-------------------------------------------------------------------------------
-- commands
-------------------------------------------------------------------------------
dev:listen_command(Keys.PlaneCockpitIllumination)        -- RShift+L by default
dev:listen_command(Keys.PlaneCockpitIlluminationGauges)
dev:listen_command(Keys.PlaneCockpitIlluminationPanels)

-- Bomb bay doors (external model arg 900). Custom command numbers, bound in
-- Input/F-117A/keyboard/default.lua and joystick/default.lua.
local CMD_BOMB_BAY_TOGGLE = 10900
local CMD_BOMB_BAY_OPEN   = 10901
local CMD_BOMB_BAY_CLOSE  = 10902
local BOMB_BAY_ARG        = 900
local BOMB_BAY_TIME_S     = 2.0		-- full open/close travel time

local bomb_bay_target = 0
local bomb_bay_pos    = 0

dev:listen_command(CMD_BOMB_BAY_TOGGLE)
dev:listen_command(CMD_BOMB_BAY_OPEN)
dev:listen_command(CMD_BOMB_BAY_CLOSE)

-- Wheel brake axes. The F-117A profile binds these custom axes; the value is
-- reversed here and passed on to DCS's wheel brake commands, so a toe brake /
-- slider works without ticking "Invert" in Axis Tune.
local BRAKE_AXES = {
	[10920] = 2101,	-- Wheel Brake        -> iCommandWheelBrake
	[10921] = 2112,	-- Wheel Brake Left   -> iCommandLeftWheelBrake
	[10922] = 2113,	-- Wheel Brake Right  -> iCommandRightWheelBrake
}
for cmd in pairs(BRAKE_AXES) do dev:listen_command(cmd) end

-- Landing gear animation (external model). DCS's stock F-117A unit and the F-15C
-- flight model BOTH write the standard gear args 0 / 3 / 5, each with its own
-- timing, which made the gear flicker while it moved. The model's retraction
-- parts (legs, doors) were moved to private args 950 / 953 / 955
-- (Shapes/F-117.edm, original in Backup/F-117.edm.before_gear_fix) and are
-- driven only from here.
local GEAR = {
	{arg = 950, std = 0, time = 5.0},	-- nose   (was arg 0)
	{arg = 955, std = 5, time = 6.0},	-- left   (was arg 5)
	{arg = 953, std = 3, time = 6.0},	-- right  (was arg 3)
}
local gear_target   = nil      -- 1 = down, 0 = up (set on the first update)
local gear_handle_0 = nil      -- gear handle value at spawn, for calibration
local gear_target_0 = nil
local GEAR_HANDLE   = get_param_handle("BASE_SENSOR_GEAR_HANDLE")
-- cockpit gear lever (model arg 83 -> 770, see mainpanel_init.lua): lever value
-- for "down", calibrated at spawn from the sim's own arg 83; 1 if unreadable
local LEVER_TIME    = 0.4      -- seconds to throw the lever
local lever_down    = 1
local lever_pos     = nil
dev:listen_command(Keys.PlaneGear)
dev:listen_command(Keys.PlaneGearUp)
dev:listen_command(Keys.PlaneGearDown)

-- Electrical power for the cockpit screens and radio: F117_ELEC_POWER.
-- On while the EXT PWR switch is at NORM (the keyboard electric power command,
-- 315, also moves it). At spawn: on if an engine is
-- already running (hot / air start), off for a cold start.
local CMD_POWER_ON_OFF = 315
local GEN_ONLINE_RPM   = 50       -- % RPM at which a generator takes the load
local elec_switch      = nil      -- set on the first update
dev:listen_command(CMD_POWER_ON_OFF)

-- Engine panel (cockpit model args 369/498/499 -> 864/862/863, originals in
-- Backup/Cockpit_F-117A.EDM.before_engine_panel / .before_ext_pwr; click spots
-- PNT_EXT_PWR, PNT_ENG_MASTER_L/R):
--   EXT PWR          : electrical power, OFF <-> NORM. Sends the sim's electric
--                      power command (315) and follows the keyboard power command.
--   L / R ENG MASTER : start / stop that engine (guard opens and closes).
local CMD_EXT_PWR                      = 10974
local CMD_MASTER_L, CMD_MASTER_R       = 10976, 10977
local ENG_START = {L = 311, R = 312}   -- iCommandLeft/RightEngineStart
local ENG_STOP  = {L = 313, R = 314}   -- iCommandLeft/RightEngineStop
local ENGINES_START, ENGINES_STOP = 309, 310
local MASTER_TIME = 0.6                -- s for guard up, switch, guard down
local master    = nil                  -- {L = bool, R = bool}, set on the first update
local right_engine_seen = false        -- the sim has reported a right-engine RPM
local THR_OFF  = -0.1                  -- throttle lever OFF detent (model value)
local THR_RATE = 1.5                   -- lever travel, model units per second
local thr_pos  = {L = THR_OFF, R = THR_OFF}
local master_pos = {L = 0, R = 0}      -- animation 0 (off, guard down) .. 1 (on, guard down)
-- MASTER ARM switch (model arg 124 -> 865, click spot PNT_MASTER_ARM): laser
-- ranger, SAFE = off, ARM = on. EW panel PODS switch (model arg 437 -> 948, click
-- spot PNT_EW_PODS, command 10979): ELINT pod (electro-optical / TV camera),
-- STBY (aft) = off, forward = on. (Until 2026-11-18 the OFF/NIGHT/DAY knob, arg
-- 866, did this; it now has no function and stays at OFF.) Both systems are
-- toggles in the sim, so the switches track what was sent (and follow the
-- keyboard toggles); both start off. The FLIR / DLIR knobs: see BX.IRADS.
-- (Backups: Backup/Cockpit_F-117A.EDM.before_arm_daynight,
--  Backup/F-117A-CLICKABLE.edm.before_arm_daynight)
local CMD_MASTER_ARM, CMD_DAY_NIGHT    = 10978, 10979
local CMD_LASER, CMD_EOS               = 392, 87   -- iCommandPlaneLaserRangerOnOff / EOSOnOff
local laser_on, eos_on                 = false, false

-- EXT LT panel (model args 484 -> 867 POSITION knob, 485 -> 868 FORMATION knob,
-- 451 -> 869 ANTI-COLLISION switch; Backup/*.before_ext_lights / .before_anticol):
--   NAV LTS switch (2026-11-23, command 10983, arg 1192): navigation lights (command 175,
--                           a toggle) OFF <-> ON; the model's red / green position lights follow it
--   ALL EXT switch (10982, arg 804): the model's formation and flashing anti-collision
--                           lights (BX.ext_on); it no longer touches the navigation lights
--   POSITION / FORMATION knobs : not used (stay OFF)
-- LDG/TAXI LIGHT switch (left console, model arg 428 -> 888; Backup/*.before_taxi_switch,
-- All start off; the switches follow the keyboard commands too.
local CMD_TAXI_LDG_SW = 10984
local CMD_ANTICOL_SW  = 10982
-- AUX INST knob (right console, model arg 477 -> 886; Backup/*.before_aux_inst):
-- no function, it stays at OFF (FLT INST and STORM FLOOD do the lighting).
-- External model lights (Shapes/F-117.edm, original Backup/F-117.edm.before_lights).
-- The model's light visibility args were 190-194, the numbers the sim itself
-- writes for its own (different) lights, so DCS's nav-light command lit the
-- landing lights. They are now private and driven from here (need power):
local EXT_LIGHT = {
	LANDING = 960,   -- 2 white spots on the main gear, 350 m   (gear light FAR)
	NAV     = 961,   -- red / green position lights            (ANTI-COLLISION switch)
	TAXI    = 962,   -- white spot on the nose gear, 150 m      (gear light NEAR)
	ANTICOL = 963,   -- red anti-collision lights, flashing     (ANTI-COLLISION switch)
	FORM    = 964,   -- green formation lights                  (ANTI-COLLISION switch)
}
local ANTICOL_PERIOD, ANTICOL_ON_TIME = 1.2, 0.15  -- s
local anticol_clock = 0
local CMD_NAV_LIGHTS, CMD_GEAR_LIGHT = 175, 328    -- iCommandPlaneLightsOnOff / HeadLightOnOff
local nav_on     = false
local gear_light = 0                               -- 0 off, 1 near, 2 far

-- Mode-select panel under the HUD: 7 grey push buttons above the legends (SPD TOT SNAV EDIT
-- TRK SEL, MAP DP, RCRD) and 7 below (ALT ILS VNAV HNAV ATK STR TM/SRCH). Clicks arrive as
-- 11420-11433 (button index 0-6 top row, 7-13 bottom row, left to right). A click pushes the
-- button in (params F117_MPB_<i> -> model args 1100-1113) and runs its function; the legend
-- of the active mode is lit (F117_LAMP_MP_<i> -> args 1120-1133, needs power):
--   TRK SEL = (6) Longitudinal Missile Aiming Mode, HNAV = (1) Navigation Modes,
--   ATK = (7) Air-To-Ground Mode, ALT = autopilot altitude hold (lit while it holds).
-- Buttons without a function only move. (Set up below, after BX.)
-- a click pushes the button in for this long, then it springs back out (the release
-- of a click does not reach this device reliably, so the press is timed)
local BUTTON_PRESS_TIME = 0.25   -- s
local TAIL_SPLAY_ARG = 965       -- external model: V-tails toe out = airbrake (see update)

-- HUD SYMBOL brightness knob: each click sends the sim's "HUD Brightness down / up"
-- command HUD_BRT_REPEAT times (one command is a very small step) and turns the knob
-- one notch. The knob starts at full brightness, as the HUD does.
local CMD_HUD_BRT_DOWN, CMD_HUD_BRT_UP = 10980, 10981
local HUD_BRT_DOWN, HUD_BRT_UP = 747, 746   -- iCommandHUDBrightnessDown / Up
local HUD_BRT_REPEAT = 4
local HUD_BRT_NOTCH  = 0.1                   -- knob travel per click (0..1)
local hud_brt_knob   = 1
dev:listen_command(CMD_HUD_BRT_DOWN)
dev:listen_command(CMD_HUD_BRT_UP)
dev:listen_command(HUD_BRT_UP)                -- the sim's own HUD brightness up: undone (BX.HUD_MIN)

-- HUD SYM knob (2026-11-22): OFF / NIGHT / DAY / AUTO for the green F-117 HUD (HUD/hud.lua reads
-- F117_HUD_SYM: 1 OFF = HUD blank, 2 NIGHT = dim, 3 DAY = full, 4 AUTO = follows the time of day).
-- Right click / wheel up (10989) turns it one position clockwise (towards AUTO), left click /
-- wheel down (10975) one back (towards OFF); it stops at both ends. Starts at AUTO.
-- (Until 2026-11-22 it cycled the colour of the jet's own HUD, which is hidden - no visible effect.)
local CMD_HUD_COLOR      = 10989
local CMD_HUD_COLOR_PREV = 10975
local hud_color_pos   = 3                    -- 0 OFF, 1 NIGHT, 2 DAY, 3 AUTO
local hud_color_knob  = 1                    -- model arg 814: position / 3
dev:listen_command(CMD_HUD_COLOR)
dev:listen_command(CMD_HUD_COLOR_PREV)

-- CAUTIONS (numbers = CAUTIONS in STORES/stores_defs.lua, shown on the MFD CAUTION page):
--   1 L GEN OUT  2 R GEN OUT  3 OIL PRESS  4 HYD PRESS  5 FUEL LOW  6 BINGO FUEL
--   7 OVERSPEED  8 OVER G     9 HIGH AOA  10 GEAR UP   11 BAY OPEN 12 CANOPY
-- A caution coming on lights the MASTER CAUTION; 10953 resets it (WARNING/CAUTION knob
-- click spot or keybind) until the next new caution.
-- State and settings added on 2026-11-12 live in one table: DCS runs Lua 5.1, where a
-- function may use at most 60 outer locals, and SetCommand / update were over that.
local BX = {}
-- EXT LTS panel (2026-11-23, user): NAV LTS switch (click spot PNT_EXT_LT_NAV, command 10983, model arg
-- 1192) = navigation lights only (sim command 175); ALL EXT (10982, arg 804) = formation + flashing
-- anti-collision lights, no longer the navigation lights
BX.CMD_NAV_SW = 10983
BX.ext_on = false
-- the jet's own HUD (Su-25T avionics) is held at minimum brightness: STEPS "brightness down"
-- commands at AT s after the start, and any "brightness up" is undone (SetCommand). The green
-- F-117 HUD (HUD/hud.lua, HUD/indicator) replaces it. echo: not used (kept for an up we send).
BX.HUD_MIN = {AT = 1.0, FOR = 5.0, t = 0, done = false, echo = 0, DOWN = 747}
-- TEST_SHOW = true: the jet's own HUD at full brightness (for comparing it with the green one; also
-- needs a cockpit model with ILS-PLASHKA-* in place, scratchpad fix_hud_connectors_both.py). Off.
BX.HUD_MIN.TEST_SHOW = false
if BX.HUD_MIN.TEST_SHOW then BX.HUD_MIN.DOWN = 746 end      -- brightness UP at the start instead
-- (the Su-25T avionics' HUD may ignore brightness commands: it is also hidden by its connectors
-- ILS-PLASHKA-* sitting behind the seat in the cockpit model, fix_hud_connectors.py)
BX.HUD_SYM_POS = 4       -- HUD SYM knob positions (OFF, NIGHT, DAY, AUTO): clicks stop at the ends

-- mode-select panel push buttons / legend lamps (see the note above BUTTON_PRESS_TIME)
BX.MP = {
	CMD0 = 11420,
	-- TRK SEL (4) = next waypoint / airfield / target (iCommandPlaneChangeTarget, 102; was the
	-- longitudinal missile aiming mode 110 until 2026-11-20 - a momentary button, no lamp)
	-- autopilot buttons (2026-11-20; AUTOPILOT/autopilot.lua, each press toggles its mode):
	-- SPD (0) speed hold 11411, TOT (1) POD TRACK 11415, SNAV (2) attitude hold 11413 (heading until 2026-11-22),
	-- MAP DP (5) fly to the selected waypoint at the present altitude 11412, VNAV (9) radar altitude hold 11414 (baro until 2026-11-21; ALT (7) 10952 = baro)
	cmd = {[0] = 11411, [1] = 11415, [2] = 11413, [4] = 102, [5] = 11412, [9] = 11414,
	       [10] = 105, [11] = 111, [7] = 10952,
	       [8] = 11970,
		       [12] = 11971},                                 -- STR (12): fly to the steerpoint selected on the STEER page                                  -- ILS (8): ILS approach and landing (AUTOPILOT/autopilot.lua, 2026-11-23)
	lamp_mode = {[10] = 105, [11] = 111},              -- legend lit while in that mode
	-- legend lit while the autopilot is in that mode (F117_AP_MODE: 1 attitude, 4 baro, 5 radar, 7 pod, 8 nav)
	ap_lamp = {[1] = 7, [2] = 1, [5] = 8, [9] = 5, [7] = 4, [8] = 9, [12] = 10},   -- SNAV attitude hold, VNAV radar hold, ALT baro hold
	SPD = 0,                                           -- lit while speed hold is on (F117_AP_SPD)
	ap_mode = get_param_handle("F117_AP_MODE"), ap_spd = get_param_handle("F117_AP_SPD"),
	ALT = 7,                                           -- lit while altitude hold is on
	mode = 105,                                        -- the Su-25T avionics start in NAV
	pressed = {}, btn = {}, lamp = {},
	alt_sw = get_param_handle("F117_AP_ALT_SW"),       -- AUTOPILOT/autopilot.lua
}
for i = 0, 13 do
	BX.MP.btn[i], BX.MP.lamp[i] = "F117_MPB_" .. i, "F117_LAMP_MP_" .. i
	dev:listen_command(BX.MP.CMD0 + i)
end

-- F-117 cockpit model (Cockpit_F-117A.EDM since 2026-11-19): values for its extra gauges
-- and counter drums (mainpanel_init.lua, args 700-779). Called once per frame from update()
-- with values update() already has; kept in BX so update() gains no upvalues (Lua 5.1 limit).
BX.gmax, BX.gmin, BX.lox = 1, 1, 5
BX.g_reset = get_param_handle("F117_G_RESET")
BX.OXY_LOW_L = 1  -- simulated reserve: 20% of the 5-litre gauge
-- Counter drums show whole digits (a continuously rolling units drum flickered with the
-- small jitter of the engine values). The value is smoothed a little first, so a digit
-- does not chatter when the value sits on a boundary.
-- Smoothing alone still let a value sitting near x.5 (EGT 501.5) flip 501 / 502 several times
-- a second, so the units drum kept jumping (2026-11-19): the shown number now changes only
-- once the smoothed value is BX.HYST away from it (hysteresis), and the smoothing is slower.
BX.smooth, BX.shown, BX.HYST = {}, {}, 0.9
-- bingo fuel (lb) as set on the MFD FUEL page (F117_BINGO_LB, STORES/stores.lua); 3000 until it is there
function BX.bingo_lbs()
	local lb = tonumber(get_param_handle("F117_BINGO_LB"):get()) or 0
	if lb > 0 then return lb end
	return 3000
end

function BX.digits(prefix, value, n)                  -- prefix..1 = units drum ... prefix..n
	if value < 0 then value = 0 end
	local s = BX.smooth[prefix]
	s = s and lag(s, value, 2) or value
	BX.smooth[prefix] = s
	local v = BX.shown[prefix]
	if not v or math.abs(s - v) >= BX.HYST then
		v = math.floor(s + 0.5)
		BX.shown[prefix] = v
	end
	for k = 1, n do
		set(prefix .. k, (math.floor(v / 10 ^ (k - 1)) % 10) / 10)
	end
end
function BX.f117_cockpit(rpm_l, rpm_r, ftit_l, ftit_r, ff_l, ff_r, fuel_lbs, g, alt_ft)
	set("F117_RALT_FT", clamp(read("getRadarAltitude") * 3.28084, 0, 5000))
	-- FLIGHT RST clears both peak hands to the current load. Keep the automatic ground reset.
	if BX.g_reset:get() > 0 then
		BX.gmax, BX.gmin = g, g
		BX.g_reset:set(0)
	elseif read("getIndicatedAirSpeed") < 5 and math.abs(g - 1) < 0.2 then
		BX.gmax, BX.gmin = 1, 1
	else
		BX.gmax, BX.gmin = math.max(BX.gmax, g), math.min(BX.gmin, g)
	end
	set("F117_G_MAX", BX.gmax)
	set("F117_G_MIN", BX.gmin)
	local t = get_absolute_model_time and get_absolute_model_time() or 0
	set("F117_CLOCK_S", t % 60)
	-- cabin pressure altitude: follows the aircraft to 8,000 ft, then holds (rises slowly above 23,000 ft)
	local cabin = clamp(alt_ft, 0, 8000) + math.max(alt_ft - 23000, 0) * 0.4
	set("F117_CABIN_KFT", cabin / 1000)
	BX.lox = math.max(BX.lox - update_time_step * 0.5 / 3600, 0)   -- 5 l, about 0.5 l per hour
	set("F117_LOX_L", BX.lox)
	set("F117_BETA_DEG", read("getAngleOfSlide") * 57.2958)
	set("F117_GEAR_DOWN_ALL", math.min(read("getNoseLandingGearDown"), read("getLeftMainLandingGearDown"),
		read("getRightMainLandingGearDown")))
	-- switch positions that follow the aircraft (external model args): canopy, flaps, refuel door
	local function ext(n) local v = get_aircraft_draw_argument_value(n); return type(v) == "number" and v or 0 end
	-- CANOPY / FLIGHT CONTROLS (flaps) / A/R switches flip on their command (SetCommand, BX.CMD_SW).
	-- Each is re-synced to its part only after the part has stood still at an end for 3 s
	-- (moved some other way, or the sim refused the command).
	local function cmd_switch(k, pos, param)
		if BX.cmd_sw[k] == nil then BX.cmd_sw[k] = (pos > 0.5) and 1 or 0 end
		if BX.cmd_last[k] and math.abs(pos - BX.cmd_last[k]) < 1e-4 then
			BX.cmd_still[k] = (BX.cmd_still[k] or 0) + update_time_step
		else
			BX.cmd_still[k] = 0
		end
		BX.cmd_last[k] = pos
		if BX.cmd_still[k] > 3 and (pos < 0.02 or pos > 0.98) then BX.cmd_sw[k] = (pos > 0.5) and 1 or 0 end
		set(param, BX.cmd_sw[k])
	end
	cmd_switch("canopy", ext(38), "F117_CANOPY_SW")
	cmd_switch("flap", math.max(ext(9), ext(10)) > 0.05 and 1 or 0, "F117_FLAP_SW")
	cmd_switch("ar", ext(22), "F117_AR_DOOR")
	-- counter drums
	local fan_l, fan_r = read("getEngineLeftFanRPM"), read("getEngineRightFanRPM")
	if fan_l <= 0 then fan_l = rpm_l * 0.96 end
	if fan_r <= 0 then fan_r = rpm_r * 0.96 end
	BX.digits("F117_RPM_L_DG", rpm_l, 3)
	BX.digits("F117_RPM_R_DG", rpm_r, 3)
	BX.digits("F117_FAN_L_DG", fan_l, 3)
	BX.digits("F117_FAN_R_DG", fan_r, 3)
	BX.digits("F117_EGT_L_DG", ftit_l, 3)
	BX.digits("F117_EGT_R_DG", ftit_r, 3)
	BX.digits("F117_FF_L_DG", ff_l, 5)
	BX.digits("F117_FF_R_DG", ff_r, 5)
	BX.digits("F117_FUEL_TOT_DG", fuel_lbs, 5)
	BX.digits("F117_FUEL_L_DG", fuel_lbs / 2, 4)
	BX.digits("F117_FUEL_R_DG", fuel_lbs / 2, 4)
end

BX.CMD_CAUTION_RESET, BX.CMD_LAMP_TEST = 10953, 10954
BX.CAUTION_COUNT   = 12
BX.caution_was     = {}
BX.master_caution  = false
-- Cockpit lamps 1-19 (params F117_LAMP_<n>, see mainpanel_init.lua). Which lamp carries
-- which legend is not known yet: LT TEST (10954) lights them one at a time and names the
-- lamp on screen. MASTER_CAUTION_LAMP is a guess; CAUTION_LAMPS maps caution -> lamp.
BX.LAMP_COUNT          = 19
BX.MASTER_CAUTION_LAMP = 17
BX.CAUTION_LAMPS       = {}      -- e.g. {[5] = 3, [6] = 4}: FUEL LOW on lamp 3, BINGO on lamp 4
BX.lamp_test           = 0       -- 0 = off, n = lamp n lit
BX.EGT_WARN            = 950     -- L / R EGT caution cell above this exhaust temperature (sim units, deg C)
-- flight limits (warnings only)
BX.LIMIT_MACH, BX.LIMIT_G_POS, BX.LIMIT_G_NEG, BX.LIMIT_AOA_DEG = 0.92, 6.0, -3.0, 20
-- Afterburner inhibit (the F-117A has none; the F-15C flight model does). While the
-- model's afterburner args (28 / 29) show a lit burner, the throttle is pulled back a
-- little through the thrust axis until it goes out. The axis direction is found by
-- trial; if the throttle does not follow, the inhibit switches itself off.
BX.AB_BLOCK        = false       -- off at the user's request (2026-11-13): full afterburner
-- How much afterburner is allowed: 0 = none, 0.5 = up to half, 1 = all of it (no limit).
-- The throttle is only eased back while the burner is lit beyond this, in small steps
-- with time for the burner to respond, so it settles at the limit, not below full dry power.
BX.AB_MAX          = 0.5
BX.AB_STEP         = 0.015       -- throttle travel taken off per step
BX.AB_WAIT         = 0.4         -- s between steps
BX.CMD_THRUST_AXIS = 2004        -- iCommandPlaneThrustCommon
BX.ab = {sign = 1, tries = 0, wait = 0, disabled = false, told = false}

-- Interior lights (2026-11-22 rebuilt for the F-117 cockpit model, Tools/cockpit_build/build_lighting.py).
-- COCKPIT LTS panel, left: INST knob = instrument backlight (glowing gauge markings, model arg 938),
-- CONSOLE knob = panel lettering backlight (arg 887), FLOOD/STORM knob = three flood lights (arg 839).
-- Each knob OFF .. BRT in LT_LEVELS steps: left click dimmer, right click brighter (LT_STEP commands);
-- the keybinds (10999 / 10998 / 10957) step brighter and go round from BRT to OFF.
-- RShift+L (the sim's Cockpit Illumination key) switches everything on (BRT) / off together.
-- LT_MAX: how bright BRT really is (emissive amount / light power at arg 1 = 1.0 in the model) -
-- tune these, not the model.
BX.CMD_LT_FLOOD, BX.CMD_LT_CONSOLE, BX.CMD_LT_INST = 10957, 10998, 10999
BX.LT_CYCLE   = {[10999] = "inst", [10998] = "console", [10957] = "flood"}
BX.LT_STEP    = {[11436] = {"inst", -1}, [11437] = {"inst", 1}, [11438] = {"console", -1},
                 [11439] = {"console", 1}, [11496] = {"flood", -1}, [11497] = {"flood", 1}}
BX.LT_LEVELS  = {0, 0.25, 0.5, 0.75, 1}
-- Start procedure (2026-11-22, user): EXT PWR (battery) ON -> APU switch ON (left console, command 11510) ->
-- wait SPOOL seconds: the ENGINE DATA / EVENTS button lamp blinks green while the APU spools up and stays
-- green when it is ready -> only then do the engine switches / start keys work. Engines already running at
-- the start of the mission (hot / air start) = APU ready. Switching the battery off stops the APU; the APU
-- can be switched off once the engines run (they keep running).
BX.APU = {CMD = 11510, on = false, t = 0, ready = false, SPOOL = 20, msg_t = 0}
dev:listen_command(BX.APU.CMD)
-- FLIGHT CONTROLS display, line 2: cold-start advice (2026-11-25). Returns the message code (FCS/indicator/page.lua
-- L2 list; 0 = none) and whether the start is complete (both engines on their generators, GEN switches on, APU off).
-- Only on the ground. Steps: 5 APU SWITCH ON, 6 APU SPOOLING UP, 7 START ENGINES, 8 ENGINE STARTING,
-- 9 / 10 START L / R ENGINE, 11 / 12 / 13 L / R / both GEN SWITCH(ES) ON, 14 APU SWITCH OFF.
function BX.fcs_advice(rpm_l, rpm_r, airborne)
	if airborne or master == nil then return 0, false end
	local onl_l, onl_r = rpm_l >= GEN_ONLINE_RPM, rpm_r >= GEN_ONLINE_RPM
	local a, g = BX.APU, BX.GEN
	if not (onl_l and onl_r) then
		if master.L or master.R or onl_l or onl_r then
			if (master.L and not onl_l) or (master.R and not onl_r) then return 8, false end   -- spooling up
			return (onl_l and 10 or 9), false                                                   -- the other one still to go
		end
		if a.ready then return 9, false end                                                  -- START L ENGINE first, then R
		return (a.on and 6 or 5), false
	end
	if not g.L and not g.R then return 13, false end
	if not g.L then return 11, false end
	if not g.R then return 12, false end
	if a.on then return 14, false end
	return 0, true
end
BX.APU.MESSAGES = false     -- on-screen text (APU STARTING / READY / NOT READY ...): off, the user does not want it
function BX.apu_say(msg)
	if BX.APU.MESSAGES and print_message_to_user then pcall(print_message_to_user, msg, 6) end
end
-- GEN switches (2026-11-24, "soft gate"): L GEN / R GEN (commands 11486 / 11487, panel args 1206 / 1207, 1 = ON).
-- Two electrical buses: F117_ELEC_POWER = battery bus (ADI, cautions, panel lamps; follows the BATTERY switch)
-- and F117_MAIN_BUS = main bus (HUD, MFDs, radio, TACAN / ILS, RWR). The main bus needs the battery AND a
-- source: the APU once it is ready, or a generator (its GEN switch ON and its engine at GEN_ONLINE_RPM).
-- Battery alone therefore lights the panel and ADI, but the screens stay dark until the APU is ready or an
-- engine drives a generator. Switching the APU off after engine start with the GENs still OFF blacks the
-- screens out again and lights the GEN OUT cautions (the "soft" part: nothing else is disabled, no message).
-- Hot / air start: both GEN switches start ON. GATE = false turns the whole thing off (main bus = battery bus).
BX.GEN = {CMD_L = 11486, CMD_R = 11487, L = false, R = false, ok_l = false, ok_r = false, GATE = true}
dev:listen_command(BX.GEN.CMD_L)
dev:listen_command(BX.GEN.CMD_R)
-- Ground power (radio menu F8 > Ground Power, 2026-11-24): the sim announces it as the cockpit events
-- "GroundPowerOn" / "GroundPowerOff" (the stock modules list them in their electric device's Events table).
-- Whether a Lua device of a mod receives them is UNTESTED: the listener is wrapped in pcall, and every
-- event that arrives is written to dcs.log ("F117 ground power: ..."). Ground power counts as a main bus
-- source (like the APU) while on the ground; it needs the battery switch ON as well.
-- The EXT PWR switch (right console ELEC panel, cmd 11488, arg 1208 F117_GND_PWR_SW; OFF / NORM, the RESET
-- position is not modelled) connects it: ground power only powers the jet while that switch is at NORM
-- (BX.GND.ok). It powers both buses by itself, no battery needed. Cold start: OFF.
-- Three positions (2026-11-25, user): OFF / NORM / RESET, model arg 1208 = F117_GND_PWR_SW 0 / 0.5 / 1. Clicks 11986 (towards
-- OFF) / 11987 (towards RESET); 11488 (key) still toggles OFF <-> NORM. RESET is spring loaded: it stays in RESET
-- for RESET_S seconds (BX.GND.reset counts down) and falls back to NORM; the sim has no fault to clear, so it does nothing else.
BX.GND = {on = false, src = "none", sw = false, ok = false, CMD = 11488, CMD_DN = 11986, CMD_UP = 11987, reset = 0, RESET_S = 0.6}
dev:listen_command(BX.GND.CMD)
dev:listen_command(BX.GND.CMD_DN)
dev:listen_command(BX.GND.CMD_UP)
-- Battery life (2026-11-25, user): 30 minutes with the BATTERY switch on and no source (generator carrying the jet,
-- ground power, APU ready). It is empty -> the switch falls back to OFF and cannot be switched on again until a
-- source has recharged it (RECHARGE_X seconds of charge per second, e.g. F8 > Ground Power at NORM). LOW_S: BATTERY LOW
-- flashes on the FLIGHT CONTROLS display.
BX.BATT = {FULL_S = 1800, s = 1800, RECHARGE_X = 2, LOW_S = 300}
-- returns true when the battery has just run flat (the caller switches the battery off)
function BX.batt_update(on, src)
	local B = BX.BATT
	if src then B.s = math.min(B.FULL_S, B.s + update_time_step * B.RECHARGE_X)
	elseif on then B.s = math.max(0, B.s - update_time_step) end
	return on and not src and B.s <= 0
end
function BX.gnd_event(event)
	if event == "GroundPowerOn" then BX.GND.on = true
	elseif event == "GroundPowerOff" then BX.GND.on = false
	else return end
	BX.GND.src = "event"
	if log and log.write then pcall(log.write, "F117", log.INFO, "F117 ground power: " .. tostring(event)) end
end
pcall(function() dev:listen_event("GroundPowerOn") end)
pcall(function() dev:listen_event("GroundPowerOff") end)
function CockpitEvent(event, params) BX.gnd_event(event) end
-- TACAN panel, right console (2026-11-23, user). Click spots (left click = first command, right click =
-- second): FUNC knob OFF / REC / T/R / A/A REC / A/A T/R (11950 / 11951), channel TENS knob +-10 (11952 /
-- 11953), channel ONES knob +-1 (11954 / 11955), X/Y button (11956), VOL knob (11957 / 11958), TEST
-- button (11959). Channel 1..126 shown on the drums; the export bridge (Scripts/F-117A_RWR_Export.lua) reads
-- F117_TCN_FUNC / _CH / _Y, finds the station and sends its bearing and range to HUD/hud.lua.
-- A/A modes have no station to home on: no signal.
BX.TCN = {func = 0, ch = 1, y = false, vol = 0.5, test_t = 0}
BX.TCN.FUNC_UP, BX.TCN.FUNC_DN, BX.TCN.TENS_UP, BX.TCN.TENS_DN = 11950, 11951, 11952, 11953
BX.TCN.ONES_UP, BX.TCN.ONES_DN, BX.TCN.XY, BX.TCN.VOL_UP, BX.TCN.VOL_DN, BX.TCN.TEST = 11954, 11955, 11956, 11957, 11958, 11959
for c = 11950, 11959 do dev:listen_command(c) end
-- start channel: the export bridge sends the channel of the closest airfield TACAN (TCN_EXP_BASE + 4 =
-- 11904, stores_defs.lua); the panel takes the first one it hears, once, when the pilot spawns
BX.TCN.START_CMD, BX.TCN.start_done = 11904, false
dev:listen_command(BX.TCN.START_CMD)
-- ILS panel (2026-11-23, user): PWR knob OFF / PWR (left click OFF, right click PWR; 11966 / 11967), the five
-- frequency wheels "1 0 8 . 3 0": MHz ones wheel +-1 within 108..111 (11960 / 11961), tenths +-1 (11962 / 11963),
-- hundredths 0 / 5 (11964 / 11965); VOL knob (11968 / 11969). The export bridge reads F117_ILS_PWR / F117_ILS_FREQ
-- (kHz) and sends the beam deviations to HUD/hud.lua; the panel starts on the closest ILS (11916, once).
BX.ILS = {pwr = false, mhz = 108, tenth = 3, hund = 0, vol = 0.5, start_done = false, START_CMD = 11916}
for c = 11960, 11969 do dev:listen_command(c) end
dev:listen_command(BX.ILS.START_CMD)
function BX.ils_khz() local I = BX.ILS return I.mhz * 1000 + I.tenth * 100 + I.hund * 10 end
function BX.ils_cmd(command, value)
	if (value or 1) == 0 then return end
	local I = BX.ILS
	if command == 11960 then I.mhz = (I.mhz - 108 - 1) % 4 + 108
	elseif command == 11961 then I.mhz = (I.mhz - 108 + 1) % 4 + 108
	elseif command == 11962 then I.tenth = (I.tenth - 1) % 10
	elseif command == 11963 then I.tenth = (I.tenth + 1) % 10
	elseif command == 11964 or command == 11965 then I.hund = (I.hund == 0) and 5 or 0
	elseif command == 11966 then I.pwr = false
	elseif command == 11967 then I.pwr = true
	elseif command == 11968 then I.vol = math.max(0, I.vol - 0.1)
	elseif command == 11969 then I.vol = math.min(1, I.vol + 0.1) end
end
function BX.tcn_cmd(command, value)
	if (value or 1) == 0 then return end
	local T = BX.TCN
	if command == T.FUNC_UP then T.func = math.min(4, T.func + 1)
	elseif command == T.FUNC_DN then T.func = math.max(0, T.func - 1)
	elseif command == T.TENS_UP then T.ch = (T.ch - 1 + 10) % 126 + 1
	elseif command == T.TENS_DN then T.ch = (T.ch - 1 - 10) % 126 + 1
	elseif command == T.ONES_UP then T.ch = (T.ch - 1 + 1) % 126 + 1
	elseif command == T.ONES_DN then T.ch = (T.ch - 1 - 1) % 126 + 1
	elseif command == T.XY then T.y = not T.y        -- X / Y (airfield stations are all X: Y = no signal)
	elseif command == T.VOL_UP then T.vol = math.min(1, T.vol + 0.1)
	elseif command == T.VOL_DN then T.vol = math.max(0, T.vol - 0.1)
	elseif command == T.TEST then T.test_t = 1.0 end
end
-- CDU keypad + steerpoints (2026-11-23, user; right console below the battery switch). Keys are clicked as
-- 12000 + index (clickabledata.lua): 0 DATA HOLD (toggles DMM / DMS), 1 UP = previous / 7 DOWN = next steerpoint (1..20),
-- 6 MODE MARK (store present position, needs the export bridge feed 12040-12042), 12-23 number pad
-- (1 2 3 / 4 5 6 / 7 8 9 / CLR 0 ENTR). Entry: LAT LONG (key 6) -> N (2) / S (8) -> 7 digits DDMMmmm (DMM) or
-- DDMMSSs (DMS) -> ENTR -> E (6) / W (4) -> 8 digits DDDMMmmm / DDDMMSSs -> ENTR stores steerpoint SEL.
-- The longitude ENTR goes straight on to the altitude: feet -> ENTR (nothing typed keeps the old one). ALT (key 3)
-- shows / edits the altitude only. While entering it the CDU upper window reads "ALt" and the lower one shows feet,
-- which stay there for 3 s after ENTR. CLR = backspace, with nothing typed it cancels the entry, or, when idle, clears the selected steerpoint. NAV knob 12024 / 12025: 10 positions OFF STBY GND STD HDG AIR | AUTO (sim route, the start) MAN (our steerpoints)
-- DR AUX 1 AUX 2. The params F117_SPD<i>_LAT / _LON (degrees) / _ALT (m) / _OK feed the export bridge and the
-- MFD STEER page (F117_SP_*, window rows F117_SPW<r>_*).
BX.CDU = {fmt = 0, knob = 5, sel = 1, sp = {}, ent = nil, err_t = 0, dirty = true, N = 20, pos = {}}
for c = 12000, 12025 do dev:listen_command(c) end
for c = 12040, 12042 do dev:listen_command(c) end
dev:listen_command(11979)       -- from the autopilot (STR mode): arrived, select the next steerpoint that is set
-- EDIT keeps a private draft. The route and the export bridge see only committed data.
function BX.cdu_edit()
	local C = BX.CDU
	get_param_handle("F117_OPEN_STEER"):set(1)
	if C.ent then return end  -- preserve an entry already in progress
	local old = C.sp[C.sel] or {}
	C.edit = {lat = old.lat, lon = old.lon, alt = old.alt}
	C.ent = {field = 1, buf = ""}
	C.dirty, C.alt_show, C.err_t = true, nil, 0
	BX.CDUD.test_t, BX.CDUD.t = nil, 0
end

function BX.cdu_next()
	local C = BX.CDU
	for i = C.sel + 1, C.N do                                   -- the next one that is set; none after the last (no wrap)
		if C.sp[i] then
			-- Never commit a pending edit to a different point after automatic advance.
			if C.edit then C.edit, C.ent = nil, nil; BX.cdu_err() end
			C.sel = i; C.dirty = true return
		end
	end
end
-- MARK on the MFD MAP page (STORES/map.lua, command 13090 = MAP_CMD_MARK): store the present position in the first
-- free steerpoint (nothing is overwritten) and answer with its number, 0 = no position or all 20 are set
dev:listen_command(13090)
BX.MAP_MARK_SEQ = 0
function BX.store_position(record)
	local C = BX.CDU
	for i = 1, C.N do
		if not C.sp[i] and not (C.edit and i == C.sel) then
			local p = C.pos
			if not (p.lat and p.lon) then return -1 end
			if record and (not p.alt or not C.fix_age or C.fix_age >= 3) then return -1 end
			C.sp[i] = {lat = p.lat, lon = p.lon, alt = p.alt}
			C.dirty = true
			return i
		end
	end
	return 0
end
function BX.cdu_mark()
	local slot = math.max(0, BX.store_position())
	BX.MAP_MARK_SEQ = BX.MAP_MARK_SEQ + 1
	get_param_handle("F117_MAP_MARK_SP"):set(slot)
	get_param_handle("F117_MAP_MARK_SEQ"):set(BX.MAP_MARK_SEQ)
end
-- the STR autopilot flew over a steerpoint: it counts F117_STR_ADV up
BX.STR_ADV_SEEN = 0
function BX.cdu_poll_adv()
	local h = BX.STR_ADV_H
	if not h then h = get_param_handle("F117_STR_ADV"); BX.STR_ADV_H = h end
	local v = math.floor((h:get() or 0) + 0.5)
	if v ~= BX.STR_ADV_SEEN then
		if v > BX.STR_ADV_SEEN then BX.cdu_next() end
		BX.STR_ADV_SEEN = v
	end
end
-- Keep simulation conveniences off the physical DEP, CDU and TV switch.
BX.SIM_MARK, BX.SIM_TIMER, BX.SIM_TEST = 12026, 12027, 12028
for c = BX.SIM_MARK, BX.SIM_TEST do dev:listen_command(c) end
function BX.sim_shortcut(command, value)
	if not BX.main_on or (value or 1) == 0 then return end
	local mp = BX.MP
	if command == BX.SIM_MARK then
		mp.record, mp.flash = BX.store_position(true), 3
	elseif command == BX.SIM_TIMER then
		if mp.running then mp.running = false
		elseif mp.elapsed then mp.elapsed = nil
		else mp.running, mp.elapsed = true, 0 end
	elseif command == BX.SIM_TEST then
		local X = BX.CDUD
		if X.test_t then X.test_t = nil else X.test_t = 3 end
		X.t = 0
	end
end

function BX.mp_update(set, dt)
	local mp = BX.MP
	if mp.flash then
		mp.flash = mp.flash - dt
		if mp.flash <= 0 then mp.record, mp.flash = nil, nil end
	end
	set("F117_REC_RESULT", mp.record or -2)  -- -2 idle, -1 no feed, 0 full, 1..20 saved
	if mp.running then mp.elapsed = mp.elapsed + dt end
	local sec = math.floor((mp.elapsed or 0) + 0.00001)
	if sec ~= mp.last_sec then
		mp.last_sec = sec
		set("F117_TM_H", math.floor(sec / 3600) % 100)
		set("F117_TM_M", math.floor(sec / 60) % 60)
		set("F117_TM_S", sec % 60)
	end
	set("F117_TM_STATE", mp.running and 1 or (mp.elapsed and 2 or 0))
end

BX.CDU.DIGIT = {[12]=1,[13]=2,[14]=3,[15]=4,[16]=5,[17]=6,[18]=7,[19]=8,[20]=9,[22]=0}
-- digits typed -> degrees (nil if out of range); lon has 3 degree digits
function BX.cdu_parse(buf, lon, fmt)
	local dl = lon and 3 or 2
	buf = buf .. string.rep("0", dl + 5 - #buf)
	local d = tonumber(buf:sub(1, dl)); local m = tonumber(buf:sub(dl + 1, dl + 2))
	local r = tonumber(buf:sub(dl + 3, dl + 5))
	local deg
	if fmt == 0 then
		deg = d + (m + r / 1000) / 60
		if m >= 60 then return nil end
	else
		local s = math.floor(r / 10) + (r % 10) / 10 -- SS + tenth (3 digits: SSs)
		deg = d + m / 60 + s / 3600
		if m >= 60 or s >= 60 then return nil end
	end
	if deg > (lon and 180 or 90) then return nil end
	return deg
end
-- degrees -> D, field2, field3 per format (DMM: minutes with decimals; DMS: minutes, seconds)
function BX.cdu_split(deg, fmt)
	local a = math.abs(deg)
	if fmt == 0 then
		local tot = math.floor(a * 60000 + 0.5)
		local d = math.floor(tot / 60000)
		return d, (tot % 60000) / 1000, 0
	end
	local tot = math.floor(a * 36000 + 0.5)
	local d = math.floor(tot / 36000)
	local r = tot % 36000
	return d, math.floor(r / 600), (r % 600) / 10
end
-- digits typed so far shown as numbers (padded with zeros)
function BX.cdu_buf_fields(buf, lon, fmt)
	local dl = lon and 3 or 2
	buf = buf .. string.rep("0", dl + 5 - #buf)
	local d = tonumber(buf:sub(1, dl)); local m = tonumber(buf:sub(dl + 1, dl + 2)); local r = tonumber(buf:sub(dl + 3, dl + 5))
	if fmt == 0 then return d, m + r / 1000, 0 end
	return d, m, math.floor(r / 10) + (r % 10) / 10
end
function BX.cdu_err() BX.CDU.err_t = 1.5; BX.CDU.dirty = true end
function BX.cdu_key(k)
	local C, X = BX.CDU, BX.CDUD
	if k == 8 then return end  -- no BIT inhibit model; do not trigger a display test
	-- Show normal data before acting on another key or a NAV knob turn.
	if X.test_t then X.test_t, X.t = nil, 0 end
	C.dirty = true
	C.alt_show = nil
	if k == 24 then C.knob = math.max(0, C.knob - 1) return end            -- knob: 0 OFF 1 STBY 2 GND 3 STD HDG 4 AIR 5 AUTO 6 MAN 7 DR 8 AUX 1 9 AUX 2
	if k == 25 then C.knob = math.min(9, C.knob + 1) return end
	-- SNSR UPDT (2026-11-30): TV pod to the selected steerpoint, again = cancel. The export bridge does the slewing
	-- (F117_POD_SLEW counts the presses); ERR flashes with no steerpoint set or the TV pod not on.
	if k == 3 then
		if C.sp[C.sel] and BX.irads_on("FLIR") and not BX.ics_on then C.slew = (C.slew or 0) + 1
		else BX.cdu_err() end
		return
	end
	local e, dg = C.ent, BX.CDU.DIGIT[k]
	if C.edit and k == 21 then
		C.edit, C.ent, C.err_t = nil, nil, 0
		return
	end
	if not e then
		if k == 17 then C.ent = {field = 1, buf = "", hem = nil}
		elseif k == 14 then C.ent = {field = 3, buf = ""}
		elseif k == 1 then C.sel = (C.sel - 2) % C.N + 1      -- UP arrow: up the list (previous steerpoint)
		elseif k == 7 then C.sel = C.sel % C.N + 1            -- DOWN arrow: down the list (next steerpoint)
		elseif k == 0 then C.fmt = 1 - C.fmt
		elseif k == 21 then C.sp[C.sel] = nil
		elseif k == 6 then
			local p = C.pos
			if p.lat and p.lon then C.sp[C.sel] = {lat = p.lat, lon = p.lon, alt = p.alt}
			else BX.cdu_err() end
		end
		return
	end
	if k == 21 then                                          -- CLR
		if #e.buf > 0 then e.buf = e.buf:sub(1, -2)
		elseif e.hem then e.hem = nil
		else C.ent = nil end
		return
	end
	if dg ~= nil then
		if e.field == 3 then
			if #e.buf < 5 then e.buf = e.buf .. dg end
		elseif not e.hem then
			if e.field == 1 and (dg == 2 or dg == 8) then e.hem = (dg == 2) and 1 or 2
			elseif e.field == 2 and (dg == 6 or dg == 4) then e.hem = (dg == 6) and 1 or 2 end
		elseif #e.buf < (e.field == 2 and 8 or 7) then
			e.buf = e.buf .. dg
		end
		return
	end
	if k == 23 then                                          -- ENTR
		if e.field == 3 then
			local s = C.edit or C.sp[C.sel]
			if not s then BX.cdu_err() C.ent = nil return end
			if #e.buf > 0 then s.alt = tonumber(e.buf) * 0.3048 end
			if C.edit then C.sp[C.sel], C.edit = s, nil end
			C.ent = nil
			C.alt_show = 3                                    -- s: the CDU windows keep showing the altitude
			return
		end
		local deg
		if C.edit and not e.hem and e.buf == "" then
			-- ENTR on an untouched field retains the original full-precision coordinate.
			if e.field == 1 then deg = C.edit.lat else deg = C.edit.lon end
			if not deg then BX.cdu_err() return end
		else
			if not e.hem or #e.buf < 4 then BX.cdu_err() return end
			deg = BX.cdu_parse(e.buf, e.field == 2, C.fmt)
			if not deg then BX.cdu_err() return end
			if e.hem == 2 then deg = -deg end
		end
		if e.field == 1 then
			if C.edit then C.edit.lat = deg end
			e.lat = deg; C.ent = {field = 2, buf = "", hem = nil, lat = deg}
		else
			local old = C.sp[C.sel]
			if C.edit then C.edit.lon = deg
			else C.sp[C.sel] = {lat = e.lat, lon = deg, alt = old and old.alt} end
			C.ent = {field = 3, buf = ""}                       -- then the altitude (ENTR with nothing typed keeps it)
		end
	end
end
function BX.cdu_cmd(command, value)
	if command >= 12040 then                                  -- present position from the export bridge
		local v = value or 0
		if command == 12040 then BX.CDU.pos.lat = v / 60000
		elseif command == 12041 then BX.CDU.pos.lon = v / 60000
		else BX.CDU.pos.alt = v; BX.CDU.fix_age = 0 end
		return
	end
	if (value or 1) == 0 then return end
	if command < 12024 then                                   -- keypad key: cap pushed in for 0.15 s (F117_CDU_KEY_<k>)
		BX.CDU.kt = BX.CDU.kt or {}
		BX.CDU.kt[command - 12000] = 0.15
	end
	BX.cdu_key(command - 12000)
end
-- altitude to show in feet: the digits being typed, else the selected steerpoint's (nil = none)
function BX.cdu_alt_ft()
	local C = BX.CDU
	local e, s = C.ent, C.sp[C.sel]
	if e then
		if e.field ~= 3 then return nil end
		if #e.buf > 0 then return tonumber(e.buf) end
	end
	if s and s.alt then return math.floor(s.alt / 0.3048 + 0.5) end
end
-- publish: rows for the MFD page and the bridge (only when something changed)
function BX.cdu_publish(set, dt)
	local C = BX.CDU
	if C.fix_age then C.fix_age = C.fix_age + dt end
	if C.err_t > 0 then
		C.err_t = C.err_t - dt
		if C.err_t <= 0 then C.dirty = true end
	end
	-- NAV knob every frame (not only on change), so it cannot stay at its model rest pose (OFF)
	set("F117_SP_KNOB", C.knob / 9)
	set("F117_SP_MAN", C.knob == 6 and 1 or 0)
	set("F117_POD_SLEW", C.slew or 0)
	-- keypad caps: pushed in (1) for a moment after a click
	if C.kt then
		C.kp = C.kp or {}
		for k, t in pairs(C.kt) do
			t = t - dt
			local v = (t > 0) and 1 or 0
			if v == 0 then C.kt[k] = nil else C.kt[k] = t end
			if C.kp[k] ~= v then C.kp[k] = v; set("F117_CDU_KEY_" .. k, v) end
		end
	end
	if not C.dirty then return end
	C.dirty = false
	local e, fmt = C.ent, C.fmt
	set("F117_SP_FMT", fmt)
	set("F117_SP_SEL", C.sel)
	set("F117_SP_EDIT", C.edit and 1 or 0)
	set("F117_SP_ERR", C.err_t > 0 and 1 or 0)
	set("F117_SP_FIELD", e and e.field or 0)
	set("F117_SP_NDIG", e and #e.buf or 0)
	local cur = C.edit or C.sp[C.sel]
	-- rows 1 / 2 = latitude / longitude, row 3 = altitude (feet): the entry in progress, else the selected steerpoint
	for r = 1, 2 do
		local lon = (r == 2)
		local hem, f1, f2, f3, act = 0, 0, 0, 0, 0
		if e and e.field == r then act = 1 end
		if act == 1 and (not C.edit or e.hem) then
			hem = e.hem or 0
			f1, f2, f3 = BX.cdu_buf_fields(e.buf, lon, fmt)
		else
			local deg
			if e and e.field < 3 and not C.edit then
				if r == 1 then deg = e.lat end
			elseif cur then
				deg = lon and cur.lon or cur.lat
			end
			if deg then
				hem = (deg < 0) and 2 or 1
				f1, f2, f3 = BX.cdu_split(deg, fmt)
			end
		end
		local p = "F117_SP_R" .. r
		set(p .. "_HEM", hem); set(p .. "_D", f1); set(p .. "_M", f2); set(p .. "_S", f3); set(p .. "_ACT", act)
		set(p .. "_SET", (hem ~= 0) and 1 or 0)
	end
	set("F117_SP_ALT", BX.cdu_alt_ft() or 0)
	set("F117_SP_ALT_ACT", (e and e.field == 3) and 1 or 0)
	set("F117_SP_ALT_SET", (e and e.field == 3) and 1 or (((not e or C.edit) and cur and cur.alt) and 1 or 0))
	-- list window: 8 rows around the selection
	local top = math.max(1, math.min(C.N - 7, C.sel - 3))
	for r = 1, 8 do
		local i = top + r - 1
		local s = C.sp[i]
		local p = "F117_SPW" .. r
		set(p .. "_NUM", i)
		set(p .. "_SELROW", i == C.sel and 1 or 0)
		set(p .. "_OK", s and 1 or 0)
		if s then
			local d1, a1, b1 = BX.cdu_split(s.lat, fmt)
			local d2, a2, b2 = BX.cdu_split(s.lon, fmt)
			set(p .. "_LATH", s.lat < 0 and 2 or 1); set(p .. "_LAT_D", d1); set(p .. "_LAT_M", a1); set(p .. "_LAT_S", b1)
			set(p .. "_LONH", s.lon < 0 and 2 or 1); set(p .. "_LON_D", d2); set(p .. "_LON_M", a2); set(p .. "_LON_S", b2)
		end
	end
	for i = 1, C.N do
		local s, p = C.sp[i], "F117_SPD" .. i
		set(p .. "_OK", s and 1 or 0)
		if s then set(p .. "_LAT", s.lat); set(p .. "_LON", s.lon); set(p .. "_ALT", s.alt or -1) end
	end
end
-- CDU displays (2026-11-24, user: "like a digital clock"): the four windows above the keypad show 7-segment digits
-- (CDU/indicator/cdu_digits.lua draws them; every segment is a parameter F117_CDUD_<w><cell><seg>, w = U upper row
-- 8 cells / T TO 3 / L lower row 9 / D BIT-DEST 2, seg a..g + p = decimal point). The NAV knob (BX.CDU.knob) picks the view:
--   0 OFF / 1 STBY / 2 GND / 9 AUX 2   blank (STBY and GND show the unlit segments only; OFF dark)
--   3 STD HDG  heading (deg) / true airspeed (kt)
--   4 AIR      true airspeed (kt) / barometric altitude (ft)
--   5 AUTO, 6 MAN   steerpoint: TO = selected number, BIT/DEST = last steerpoint set, upper = latitude, lower = longitude
--                   (the DATA HOLD key toggles DMM / DMS; typed entry shows as you type)
--                   altitude entry and 3 s after it: lower = altitude (feet; dashes = none) instead of longitude;
--                   during the entry itself the upper window asks with "ALt" (latitude back after ENTR)
--   7 DR       distance (nm) / bearing (deg) to the selected steerpoint (needs the position feed 12040-12041)
--   8 AUX 1    present position (latitude / longitude)
-- Hemisphere cell: n / S for latitude, E / U (a W as a segment letter) for longitude.
BX.CDUD = {WIN = {U = 8, T = 3, L = 9, D = 2}, mask = {}, t = 0}
do
	local a, b, c, d, e, f, g = 1, 2, 4, 8, 16, 32, 64
	BX.CDUD.GLYPH = {
		["0"] = a+b+c+d+e+f, ["1"] = b+c, ["2"] = a+b+d+e+g, ["3"] = a+b+c+d+g, ["4"] = b+c+f+g, ["5"] = a+c+d+f+g,
		["6"] = a+c+d+e+f+g, ["7"] = a+b+c, ["8"] = a+b+c+d+e+f+g, ["9"] = a+b+c+d+f+g, ["-"] = g, [" "] = 0,
		n = c+e+g, S = a+c+d+f+g, E = a+d+e+f+g, U = b+c+d+e+f,
		A = a+b+c+e+f+g, L = d+e+f, t = d+e+f+g,                       -- "ALt" altitude prompt
	}
	BX.CDUD.BITS = {{"a", 1}, {"b", 2}, {"c", 4}, {"d", 8}, {"e", 16}, {"f", 32}, {"g", 64}, {"p", 128}}
end
-- a number right-aligned into `width` cells with `dec` decimals: returns {sym=, dp=} cells
function BX.cdud_num(v, width, dec)
	local s = string.format("%." .. dec .. "f", math.max(0, v))
	local cells = {}
	for ch in s:gmatch(".") do
		if ch == "." then if #cells > 0 then cells[#cells].dp = true end
		else cells[#cells + 1] = {sym = ch} end
	end
	while #cells < width do table.insert(cells, 1, {sym = " "}) end
	while #cells > width do table.remove(cells, 1) end     -- too big: keeps the low digits
	return cells
end
function BX.cdud_dashes(n)
	local cells = {}
	for i = 1, n do cells[i] = {sym = "-"} end
	return cells
end
-- latitude / longitude row from hemisphere (1 N/E, 2 S/W, 0 none), degrees, minutes (decimals in DMM), seconds (DMS)
function BX.cdud_latlon(hem, D, M, S, lon, fmt)
	local n = lon and 9 or 8
	if hem == 0 then return BX.cdud_dashes(n) end
	local cells = {{sym = lon and (hem == 1 and "E" or "U") or (hem == 1 and "n" or "S")}}
	local function digits(v, w)
		local s = string.format("%0" .. w .. "d", math.floor(v + 0.0001))
		for ch in s:gmatch(".") do cells[#cells + 1] = {sym = ch} end
	end
	digits(D, lon and 3 or 2)
	if fmt == 0 then                                             -- DD MM.mmm
		local th = math.floor(M * 1000 + 0.5)
		digits(math.floor(th / 1000), 2); cells[#cells].dp = true
		digits(th % 1000, 3)
	else                                                         -- DD MM SS.s
		digits(M, 2)
		local tn = math.floor(S * 10 + 0.5)
		digits(math.floor(tn / 10), 2); cells[#cells].dp = true
		digits(tn % 10, 1)
	end
	return cells
end
function BX.cdud_publish(set, info)
	local C, X = BX.CDU, BX.CDUD
	if X.test_t then
		X.test_t = X.test_t - info.dt
		if not info.batt or C.knob == 0 or X.test_t <= 0 then
			X.test_t, X.t = nil, 0
		end
	elseif C.alt_show then
		C.alt_show = C.alt_show - info.dt
		if C.alt_show <= 0 then C.alt_show = nil end
	end
	X.t = X.t - info.dt
	if X.t > 0 then return end
	X.t = 0.1
	local knob = C.knob
	local rows = {U = {}, T = {}, L = {}, D = {}}
	local pos, cur = C.pos, C.edit or C.sp[C.sel]
	local function sp_rows()
		local e, fmt = C.ent, C.fmt
		for r = 1, 2 do
			local lon = (r == 2)
			local hem, f1, f2, f3 = 0, 0, 0, 0
			if e and e.field == r and (not C.edit or e.hem) then
				hem = e.hem or 0
				f1, f2, f3 = BX.cdu_buf_fields(e.buf, lon, fmt)
			else
				local deg
				if e and e.field < 3 and not C.edit then if r == 1 then deg = e.lat end
				elseif cur then deg = lon and cur.lon or cur.lat end
				if deg then hem = (deg < 0) and 2 or 1; f1, f2, f3 = BX.cdu_split(deg, fmt) end
			end
			rows[lon and "L" or "U"] = BX.cdud_latlon(hem, f1, f2, f3, lon, fmt)
		end
		if (e and e.field == 3) or C.alt_show then
			local ft = BX.cdu_alt_ft()
			rows.L = ft and BX.cdud_num(ft, 9, 0) or BX.cdud_dashes(5)
		end
		if e and e.field == 3 then                                  -- asking: "ALt" on the left of the upper window
			rows.U = {{sym = "A"}, {sym = "L"}, {sym = "t"}}
			while #rows.U < 8 do rows.U[#rows.U + 1] = {sym = " "} end
		end
	end
	if knob == 3 then
		rows.U = BX.cdud_num(info.hdg, 8, 0); rows.L = BX.cdud_num(info.tas, 9, 0)
	elseif knob == 4 then
		rows.U = BX.cdud_num(info.tas, 8, 0); rows.L = BX.cdud_num(info.alt, 9, 0)
	elseif knob == 5 or knob == 6 or knob == 7 then
		rows.T = BX.cdud_num(C.sel, 3, 0)
		local last
		for i = 1, C.N do if C.sp[i] then last = i end end
		rows.D = last and BX.cdud_num(last, 2, 0) or BX.cdud_dashes(2)
		if knob == 7 then
			if cur and pos.lat and pos.lon then
				local R, la = 3440.065, math.rad((cur.lat + pos.lat) / 2)
				local x = math.rad(cur.lon - pos.lon) * math.cos(la) * R
				local y = math.rad(cur.lat - pos.lat) * R
				rows.U = BX.cdud_num(math.sqrt(x * x + y * y), 8, 1)
				rows.L = BX.cdud_num((math.deg(math.atan2(x, y)) + 360) % 360, 9, 0)
			else
				rows.U, rows.L = BX.cdud_dashes(8), BX.cdud_dashes(9)
			end
		else
			sp_rows()
		end
	elseif knob == 8 then
		if pos.lat and pos.lon then
			local fmt = C.fmt
			local d1, m1, s1 = BX.cdu_split(pos.lat, fmt)
			local d2, m2, s2 = BX.cdu_split(pos.lon, fmt)
			rows.U = BX.cdud_latlon(pos.lat < 0 and 2 or 1, d1, m1, s1, false, fmt)
			rows.L = BX.cdud_latlon(pos.lon < 0 and 2 or 1, d2, m2, s2, true, fmt)
		else
			rows.U, rows.L = BX.cdud_dashes(8), BX.cdud_dashes(9)
		end
	end
	local live = info.batt and knob >= 3 and knob <= 8
	set("F117_CDUD_GHOST", (info.batt and knob >= 1) and 1 or 0)
	for w, n in pairs(X.WIN) do
		local cells = rows[w]
		for i = 1, n do
			local cell = live and cells[i - (n - #cells)] or nil           -- short rows are right-aligned in the window
			local m = cell and ((X.GLYPH[cell.sym] or 0) + (cell.dp and 128 or 0)) or 0
			if X.test_t then m = 255 end  -- all seven segments and the decimal point, even in blank cells
			local key = w .. i
			if X.mask[key] ~= m then
				X.mask[key] = m
				for _, sb in ipairs(X.BITS) do
					set("F117_CDUD_" .. key .. sb[1], (m % (sb[2] * 2) >= sb[2]) and 1 or 0)
				end
			end
		end
	end
end
BX.LT_TEST    = false   -- true = diagnostic pulse, see update()
-- glow (inst / console) is an emissive amount: the mode-panel lamps blew out to white at 1.0, so keep it
-- low; flood is the light power (1 = the model's full 100 W)
BX.LT_MAX     = {inst = 0.3, console = 0.3, flood = 1.0}
BX.lt         = {inst = 1, console = 1, flood = 1}   -- index into LT_LEVELS (1 = OFF)

-- Automatic bomb bay doors: they open while the weapon release button is held (airborne
-- only) and close BAY_AUTO_CLOSE_S after it is let go. Doors opened by hand stay open.
BX.BAY_AUTO          = true
BX.BAY_AUTO_CLOSE_S  = 3.0
BX.BAY_AUTO_TIME_S   = 0.8       -- door travel time when opened automatically
BX.RELEASE_ON  = {[84] = true, [350] = true}    -- PlaneFire / PlanePickleOn
BX.RELEASE_OFF = {[85] = true, [351] = true}
BX.bay_auto, BX.release_held, BX.bay_close_timer = false, false, 0
-- BAY DOOR knob (2026-11-24, user: open the left or right bay on its own): 0 L OPEN / 1 AUTO-CLOSE / 2 R OPEN, clicks 11984 (left) /
-- 11985 (right) (model arg 1268, F117_BAY_KNOB = knob / 2; click spot PNT_BAY_DOOR). AUTO-CLOSE: both doors follow the keys / the
-- weapon release as before; L OPEN / R OPEN: that door open, the other closed (the release does not open them then). The doors have
-- their own positions: right door = external arg 900, left door = 901, shared rack = 902 = min of both (Shapes/F-117.edm); the DOOR TRAP squares
-- (args 1266 L / 1267 R) light while the door is open. Clicks are counted per frame (DCS also fires left + right together every ~0.3 s)
BX.bay = {L = 0, R = 0, knob = 1, net = 0}
dev:listen_command(11984)
dev:listen_command(11985)
-- WEAPON FIRE interlock (2026-11-24, user: no bomb drop while the bay door of that station is closed). The profile's Weapon Fire is
-- 10903 (down) / 10904 (up) (Input/F-117A/*/default.lua; the stock Weapon Fire 84 / Weapon Release 350 are unbound). Here the release is only
-- passed on to the sim (84 down / 85 up) once the doors are open: AUTO/CLOSE opens both doors on the press (airborne) and the bomb follows
-- when they are open (~0.8 s); L OPEN / R OPEN: only if the door of the station that releases is open - otherwise nothing happens (no message).
-- A press releases from the selected station (STORES page, F117_ST_SEL), or from both stations when the ripple amount is 2.
BX.FIRE = {DN = 10903, UP = 10904, held = false, sent = false, OPEN_AT = 0.95, BAY_OF_STATION = {[1] = "L", [2] = "R"}}
dev:listen_command(10903)
dev:listen_command(10904)
function BX.fire_doors_ok()
	local B, F = BX.bay, BX.FIRE
	local function open(side) return ((side == "L") and B.L or B.R) >= F.OPEN_AT end
	if (BX.ripple_qty or 0) >= 1 then return open("L") and open("R") end       -- two stations per press
	local h = F.sel_h
	if not h then h = get_param_handle("F117_ST_SEL"); F.sel_h = h end
	local side = F.BAY_OF_STATION[math.floor((h:get() or 0) + 0.5)]
	if side then return open(side) end
	return open("L") or open("R")                                               -- selected station unknown
end
function BX.bay_move(p, t, step)
	if p < t then return math.min(t, p + step) end
	if p > t then return math.max(t, p - step) end
	return p
end
-- External model part test (keybind only, 10958): the model has animations nothing drives
-- and whose purpose is unknown. Each press moves the next one to 1 (the previous back to
-- 0) and names its arg on screen, so the part can be identified from the outside view.
BX.CMD_PART_TEST = 10958
BX.PART_TEST_ARGS = {903, 1001, 114, 1000, 1010, 1011, 1014, 1015, 224, 247, 248}
BX.part_test = 0
dev:listen_command(BX.CMD_PART_TEST)
-- Su-25T anti-radar mode = L-081 Fantasmagoria pod (iCommandPlaneRadarOnOff, 86, a toggle; key I) =
-- the DLIR knob (IRADS panel, see BX.IRADS below). BX.ics_on = the pod is on.
BX.CMD_FANTASM = 86
BX.ics_on = false
-- IRADS panel (2026-11-24, user): FLIR knob (arg 810, click spot PNT_EW_PODS, TV pod = sim EOS toggle 87)
-- and DLIR knob (arg 806, PNT_EW_ICS, Fantasmagoria pod = sim toggle 86) each have four positions
-- OFF / STBY / IR / IR-LSR (pos 0..3). A pod must warm up in STBY first: WARM_S seconds with the knob at
-- STBY (or beyond) and the main bus up, adding up over several visits (kept at OFF, lost when the engines stop). Until then the knob stops at STBY. IR and IR/LSR
-- (the OPER arc) switch the pod on, A/G mode only; leaving A/G drops the knob back to STBY (still warm).
-- The three lamp boxes beside each knob (bottom red, middle yellow, top green): all dark at OFF; at STBY
-- red for RED_S seconds, then yellow while warming, then green when ready (args 1260-1262 FLIR, 1263-1265 DLIR). Clicks 11980 / 11981 (FLIR left / right),
-- 11982 / 11983 (DLIR). (They were 11511-11515 until 2026-11-24: those numbers are the export bridge's MAP data (MAP_EXP_BASE 11500 +
-- 10 * runway + ...), which moved the knobs by itself - the 'noise' seen in dcs.log. Keep clicks out of 11200-11999's export ranges.)
BX.IRADS = {WARM_S = 45, RED_S = 2, INIT_S = 3, t = 0,
	CMD = {[11980] = {"FLIR", -1}, [11981] = {"FLIR", 1}, [11982] = {"DLIR", -1}, [11983] = {"DLIR", 1}},
	FLIR = {pos = 0, warm = 0}, DLIR = {pos = 0, warm = 0}}
-- Same Night TV action as the existing keyboard, joystick and clickable sensor controls.
BX.IRADS.TV_NIGHT = 393
dev:listen_command(BX.IRADS.TV_NIGHT)
function BX.tv_live()
	return BX.main_on and BX.ag_mode and eos_on and BX.IRADS.FLIR.pos >= 2
end

for c in pairs(BX.IRADS.CMD) do dev:listen_command(c) end
-- DLIR needs the Fantasmagoria pod on the jet (2026-11-24, user): it shows when a station on the STORES page
-- carries the "FAN POD" label (params F117_ST_S<i>_LBL from STORES/stores.lua, label number = position of
-- "FAN POD" in STORES_LABELS, read from stores_defs.lua in a private environment). Not fitted: the DLIR
-- lamp stays red and the pod never warms up. BX.IRADS.fan = fitted.
BX.IRADS.fan, BX.IRADS.FAN_LBL, BX.IRADS.lbl_h = false, false, {}
pcall(function()
	local f = loadfile(LockOn_Options.script_path .. "STORES/stores_defs.lua")
	local env = setmetatable({}, {__index = _G})
	setfenv(f, env)
	f()
	for i, e in ipairs(env.STORES_LABELS) do
		if e[2] == "FAN POD" then BX.IRADS.FAN_LBL = i end
	end
	BX.IRADS.ST_MAX = env.STORES_MAX
end)
-- Master mode (Su-25T avionics mode keys 1-8 = commands 105-112): the IRADS knobs (FLIR = TV pod,
-- DLIR = Fantasmagoria pod) only work in A/G mode (111). Leaving A/G turns both knobs to OFF.
BX.ag_mode = false
for c = 105, 112 do dev:listen_command(c) end
dev:listen_command(BX.CMD_FANTASM)
-- DUMP/NORM switch (model arg 432 -> 949, click spot PNT_FUEL_DUMP): ripple amount,
-- spring-loaded to the centre. Down (NORM, 11405) = less, up (DUMP, 11406) = more; the
-- lever flicks to that side for RIPPLE_SW_TIME and returns to the centre.
-- Ripple amount = the Su-25T avionics' salvo size (Su-25T manual; the "salvo mode" key
-- LCtrl+V only pairs Vikhr missiles):
--   iCommandChangeRippleQuantity 281 (LCtrl+Space) cycles 1 -> 2 -> 4 -> ALL -> 1
-- Only 1 and 2 are used (user, 2026-11-18): the jet's two stations release one bomb
-- each per press whatever the setting, so 4 / ALL add nothing. The avionics only step
-- forward, so "less" from 2 is three steps round (2 -> 4 -> ALL -> 1), and a keyboard
-- LCtrl+Space that lands on 4 is stepped on to 1 at once (1 -> 2 -> 1 ...). The switch
-- stops at 1 and at 2. The amount is assumed to start at 1; LCtrl+Space presses are
-- counted so it stays in step. Shown on the STORES page (F117_RIPPLE_QTY, 0 = 1, 1 = 2).
BX.CMD_RIPPLE_LESS, BX.CMD_RIPPLE_MORE = 11405, 11406
BX.CMD_RIPPLE_QTY = 281
BX.RIPPLE_QTY_COUNT = 4                            -- avionics positions 0..3 = 1 / 2 / 4 / ALL
BX.RIPPLE_QTY_MAX   = 1                            -- highest one used: 2
BX.RIPPLE_SW_TIME = 0.3                            -- s the lever stays out before springing back
-- Toggle under the up-front panel above the centre screen (2026-11-21, user): TV pod "return to
-- centre" = the sim's Target Designator To Center (iCommandPlaneRadarCenter 92, RCtrl+I). Click
-- command 11416 (SYSTEMS/clickable.lua). Spring-loaded: the lever (model arg 835) flicks for SW_TIME
-- on a click or on RCtrl+I and springs back.
BX.POD_C = {CMD = 11416, KEY = 92, SW_TIME = 0.3, t = 0}
BX.TV_OVERLAY_CMD = 11409
BX.tv_clean = false
dev:listen_command(BX.TV_OVERLAY_CMD)
dev:listen_command(BX.POD_C.CMD)
dev:listen_command(BX.POD_C.KEY)
-- PARK BRAKE switch (2026-11-21, user): left front panel below LDG LT (model arg 836, click 11417 via
-- SYSTEMS/clickable.lua). ON holds the wheel brakes: the sim's Wheel Brake On (74, as holding W) is
-- sent on switching ON, again every REPEAT s, and at once after any Wheel Brake Off (75, releasing W)
-- or toe-brake axis movement; OFF sends 75. Spawning on the ground: the switch starts ON and the
-- brakes are held from the first frame; spawning in the air: OFF.
BX.PARK = {CMD = 11417, ON_CMD = 74, OFF_CMD = 75, REPEAT = 0.5, t = 0, on = false, started = false}
dev:listen_command(BX.PARK.CMD)
dev:listen_command(BX.PARK.OFF_CMD)
function BX.park_set(on)
	BX.PARK.on = on
	BX.PARK.t = BX.PARK.REPEAT
	pcall(dispatch_action, nil, on and BX.PARK.ON_CMD or BX.PARK.OFF_CMD)
end
BX.ripple_qty, BX.ripple_sw, BX.ripple_sw_t = 0, 0, 0
BX.qty_echo, BX.qty_echo_t = 0, 0                  -- our own size presses still to come back
dev:listen_command(BX.CMD_RIPPLE_LESS)
dev:listen_command(BX.CMD_RIPPLE_MORE)
dev:listen_command(BX.CMD_RIPPLE_QTY)
for c in pairs(BX.RELEASE_ON) do dev:listen_command(c) end
for c in pairs(BX.RELEASE_OFF) do dev:listen_command(c) end
for _, c in ipairs({BX.CMD_CAUTION_RESET, BX.CMD_LAMP_TEST, BX.CMD_LT_FLOOD, BX.CMD_LT_CONSOLE, BX.CMD_LT_INST}) do
	dev:listen_command(c)
end
for c in pairs(BX.LT_STEP) do dev:listen_command(c) end

for _, c in ipairs({CMD_EXT_PWR, CMD_MASTER_L, CMD_MASTER_R,
                    311, 312, 313, 314, ENGINES_START, ENGINES_STOP,
                    CMD_MASTER_ARM, CMD_DAY_NIGHT, CMD_LASER, CMD_EOS,
                    CMD_TAXI_LDG_SW, CMD_NAV_LIGHTS, CMD_GEAR_LIGHT,
                    CMD_ANTICOL_SW, BX.CMD_NAV_SW}) do
	dev:listen_command(c)
end

-- Commands we send ourselves come back to this device as well - possibly a
-- frame later, not while dispatch_action runs. Each send expects one echo,
-- which is ignored if it arrives within ECHO_WINDOW seconds.
local ECHO_WINDOW = 0.5
local echo = {}                        -- command -> seconds left to expect its echo

local function send_cmd(c)
	echo[c] = ECHO_WINDOW
	pcall(dispatch_action, nil, c)
end

local function is_own_echo(c)
	if echo[c] then
		echo[c] = nil
		return true
	end
	return false
end

-- the sim's electric power (toggle command CMD_POWER_ON_OFF) must be on while the battery switch is on OR a
-- generator carries the jet OR ground power is connected with EXT PWR at NORM (without it the engines do not spool
-- up): toggle it whenever it differs (BX.sim_pwr = the state we believe the sim is in)
function BX.sim_power_sync(battery, gen, ground)
	local want = (battery or gen or ground) and true or false
	if BX.sim_pwr == nil then BX.sim_pwr = battery
	elseif BX.sim_pwr ~= want then
		BX.sim_pwr = want
		send_cmd(CMD_POWER_ON_OFF)
	end
end


-- KY-58 panel, right console (2026-11-22, user): MODE knob = RWR/SPO power, P = off, C = on (the
-- sim's RWR/SPO Mode Select, 286, toggles it); VOLUME knob = RWR/SPO sound volume (409 down / 410 up,
-- one per knob step). Clicks 11418 (to P) / 11419 (to C) / 11434 (volume down) / 11435 (up) via
-- SYSTEMS/clickable.lua; model args 837 / 838 (F117_KY_MODE / F117_KY_VOL). The SPO is on at the
-- start (knob at C). Pressing the keybinds turns the knobs too. The sim does not report its volume,
-- so the VOLUME knob starts in the middle and counts steps from there.
-- F117_RWR_OFF = 1 blanks the RWR scope (RWR/rwr.lua) while the knob is at P.
BX.KY = {CMD_P = 11418, CMD_C = 11419, CMD_VDN = 11434, CMD_VUP = 11435,
         KEY_MODE = 286, KEY_VDN = 409, KEY_VUP = 410, on = true, vol = 0.5, STEP = 0.1}
for _, c in ipairs({11418, 11419, 11434, 11435, 286, 409, 410}) do dev:listen_command(c) end
-- volume knob position one step up / down, kept on whole steps (no float drift at the ends)
function BX.ky_vol_step(up)
	local K = BX.KY
	local n = math.floor(K.vol / K.STEP + 0.5) + (up and 1 or -1)
	return math.max(0, math.min(1, n * K.STEP))
end
-- true when the command was the KY-58 panel's (handled here)
function BX.ky_command(command, value)
	local K = BX.KY
	if command == K.CMD_P or command == K.CMD_C then
		if (value or 1) == 0 then return true end
		local want = (command == K.CMD_C)
		if want ~= K.on then
			K.on = want
			send_cmd(K.KEY_MODE)
		end
	elseif command == K.CMD_VDN or command == K.CMD_VUP then
		if (value or 1) == 0 then return true end
		local up = (command == K.CMD_VUP)
		local v = BX.ky_vol_step(up)
		if math.abs(v - K.vol) > 1e-6 then
			K.vol = v
			send_cmd(up and K.KEY_VUP or K.KEY_VDN)
		end
	elseif command == K.KEY_MODE then
		if not is_own_echo(command) then K.on = not K.on end          -- keybind: the knob follows
	elseif command == K.KEY_VDN or command == K.KEY_VUP then
		if not is_own_echo(command) then
			K.vol = BX.ky_vol_step(command == K.KEY_VUP)
		end
	else
		return false
	end
	return true
end

-- IRADS knobs (BX.IRADS): the sim's pod follows the knob (IR / IR-LSR = on)
function BX.irads_on(pod)
	if pod == "FLIR" then return eos_on end
	return BX.ics_on
end
function BX.irads_ready(pod)
	return BX.IRADS[pod].warm >= BX.IRADS.WARM_S
end
function BX.irads_apply(pod)
	local want = BX.IRADS[pod].pos >= 2
	if want ~= BX.irads_on(pod) then
		if pod == "FLIR" then eos_on = want; send_cmd(CMD_EOS)
		else BX.ics_on = want; send_cmd(BX.CMD_FANTASM) end
	end
end
function BX.irads_turn(pod, step)
	local I = BX.IRADS[pod]
	local want = math.max(0, math.min(3, I.pos + step))
	if want >= 2 and I.pos < 2 and not (BX.irads_ready(pod) and BX.ag_mode) then
		want = 1                                       -- not warm yet / not A/G: the knob stops at STBY
	end
	if want == I.pos then return end
	if log and log.write then
		pcall(log.write, "F117", log.INFO, string.format("F117 IRADS %s knob %d -> %d (t=%.1f s)", pod, I.pos, want, BX.IRADS.t or 0))
	end
	I.pos = want
	BX.irads_apply(pod)
end
-- keyboard toggle of the sim's pod (87 / 86, not our own): the knob follows when it is allowed
function BX.irads_key(pod, cmd)
	local I = BX.IRADS[pod]
	if not BX.ag_mode then return end                  -- the avionics ignore the key outside A/G
	if BX.irads_on(pod) then                           -- it was on, now off: knob back to STBY
		if pod == "FLIR" then eos_on = false else BX.ics_on = false end
		I.pos = 1
	elseif I.pos >= 1 and BX.irads_ready(pod) then     -- warm: on, knob to the operating position
		if pod == "FLIR" then eos_on = true else BX.ics_on = true end
		I.pos = (pod == "FLIR") and 2 or 3
	else
		send_cmd(cmd)                                  -- cold / knob OFF: switch it straight back off
	end
end
-- act on the clicks collected since the last frame (called from update)
function BX.irads_flush()
	for _, pod in ipairs({"FLIR", "DLIR"}) do
		local I = BX.IRADS[pod]
		local net = I.net or 0
		I.net = nil
		if net < 0 then BX.irads_turn(pod, -1) elseif net > 0 then BX.irads_turn(pod, 1) end
	end
end
-- true when the command was an IRADS knob click
function BX.irads_command(command, value)
	local c = BX.IRADS.CMD[command]
	if not c then return false end
	-- the first INIT_S seconds are ignored: the knobs must start at OFF (DCS may deliver the click spots'
	-- initial values as commands when the cockpit loads, which turned both knobs to STBY)
	-- DCS also fires the left AND right click commands of both knobs together every ~0.3 s (seen in dcs.log:
	-- "knob 1 -> 0" and "knob 0 -> 1" at the same millisecond); at OFF the left one does nothing and the right
	-- one moved the knob to STBY. A real click is one command, so the commands are only collected here and
	-- acted on in the next update (BX.irads_flush): left + right together = ignored.
	if (value or 1) ~= 0 then
		local I = BX.IRADS[c[1]]
		I.net = (I.net or 0) + c[2]                -- left -1, right +1: a pair cancels, a click on top of it counts
	end
	return true
end

local function set_master(side, on)
	if master[side] == on then return end
	if on and not BX.APU.ready then           -- engine start needs the APU: the switch does not move
		BX.apu_say("APU NOT READY - BATTERY ON, APU ON, WAIT FOR THE GREEN ENGINE LIGHT")
		return
	end
	master[side] = on
	send_cmd(on and ENG_START[side] or ENG_STOP[side])
end

-- A sim start key without the APU: take the start back, but ONLY for an engine that is not running. A throttle
-- whose idle buttons send "engine start" must not shut down running engines (2026-11-30: both stopped after
-- landing, APU off). true = at least one start was taken back.
function BX.eng_start_gate(command)
	if BX.APU.ready then return false end
	local blocked = false
	for _, side in ipairs({"L", "R"}) do
		if command == ENGINES_START or command == ENG_START[side] then
			if read(side == "L" and "getEngineLeftRPM" or "getEngineRightRPM") < GEN_ONLINE_RPM then
				blocked = true
				master[side] = false
				send_cmd(ENG_STOP[side])
			else
				master[side] = true
			end
		end
	end
	if blocked then BX.apu_say("APU NOT READY - BATTERY ON, APU ON, WAIT FOR THE GREEN ENGINE LIGHT") end
	return blocked
end

local function on_ground()
	return read("getWOW_LeftMainLandingGear") > 0 or read("getWOW_RightMainLandingGear") > 0
		or read("getWOW_NoseLandingGear") > 0
end

-- Switches that show the COMMANDED position at once (not the part's position): canopy (71),
-- flaps (72 toggle, 145 on, 146 off), air refuel door (155 toggle). BX.cmd_sw[k] = 0 / 1.
BX.CMD_SW = {[71] = {"canopy"}, [72] = {"flap"}, [145] = {"flap", 1}, [146] = {"flap", 0}, [155] = {"ar"}}
BX.cmd_sw, BX.cmd_still, BX.cmd_last = {}, {}, {}
for c in pairs(BX.CMD_SW) do dev:listen_command(c) end

-- master mode changed (mode keys 1-8 = 105-112, or a mode-panel button)
function BX.set_mode(command)
	BX.MP.mode = command
	local was = BX.ag_mode
	BX.ag_mode = (command == 111)
	if was and not BX.ag_mode then                     -- left A/G: the pods go off, the knobs back to STBY (still warm)
		eos_on = false
		BX.ics_on = false
		for _, pod in ipairs({"FLIR", "DLIR"}) do
			if BX.IRADS[pod].pos >= 2 then BX.IRADS[pod].pos = 1 end
		end
	end
end

function SetCommand(command, value)
	if command >= BX.SIM_MARK and command <= BX.SIM_TEST then
		BX.sim_shortcut(command, value)
		return
	end
	if command == BX.TV_OVERLAY_CMD then
		if (value or 1) ~= 0 then BX.tv_clean = not BX.tv_clean end
		return
	end
	-- Observe the toggle once on press. Do not send another action to the simulator.
	if command == BX.IRADS.TV_NIGHT then
		if (value or 1) ~= 0 and BX.tv_live() then
			BX.IRADS.FLIR.night = not BX.IRADS.FLIR.night
		end
		return
	end
	local csw = BX.CMD_SW[command]
	if csw then
		local k = csw[1]
		if csw[2] then BX.cmd_sw[k] = csw[2] else BX.cmd_sw[k] = 1 - (BX.cmd_sw[k] or 0) end
		BX.cmd_still[k] = 0
		return
	end
	if BX.ky_command(command, value) then return end    -- KY-58 MODE / VOLUME knobs (RWR/SPO)
	if BX.irads_command(command, value) then return end -- IRADS FLIR / DLIR knobs
	if command == BX.FIRE.DN or command == BX.FIRE.UP then   -- Weapon Fire through the bay door interlock
		local F = BX.FIRE
		if command == F.DN then
			F.held, BX.release_held = true, true
			if BX.BAY_AUTO and BX.bay.knob == 1 and bomb_bay_target < 0.5 and not on_ground() then
				bomb_bay_target, BX.bay_auto = 1, true
			end
		else
			F.held, BX.release_held = false, false
			BX.bay_close_timer = BX.BAY_AUTO_CLOSE_S
			if F.sent then F.sent = false; pcall(dispatch_action, nil, 85) end
		end
		return
	end
	if command == 11984 or command == 11985 then       -- BAY DOOR knob: counted per frame in update()
		if (value or 1) ~= 0 then BX.bay.net = BX.bay.net + ((command == 11985) and 1 or -1) end
		return
	end
	if command == BX.PARK.CMD then                      -- PARK BRAKE switch: moves at once
		if (value or 1) ~= 0 then BX.park_set(not BX.PARK.on) end
		return
	end
	if command == BX.PARK.OFF_CMD then                  -- W released (or our own OFF): hold on if parked
		if BX.PARK.on then pcall(dispatch_action, nil, BX.PARK.ON_CMD) end
		return
	end
	if command == BX.POD_C.CMD or command == BX.POD_C.KEY then   -- pod return-to-centre toggle
		if (value or 1) ~= 0 then
			BX.POD_C.t = BX.POD_C.SW_TIME                  -- lever out at once
			if command == BX.POD_C.CMD then pcall(dispatch_action, nil, BX.POD_C.KEY) end
		end
		return
	end
	if command >= 105 and command <= 112 then         -- master mode keys / mode buttons
		BX.set_mode(command)
		return
	end
	-- gear keys: only used when the sim's gear handle parameter is unavailable
	if (command == Keys.PlaneGear or command == Keys.PlaneGearUp or command == Keys.PlaneGearDown)
	and gear_target ~= nil and gear_handle_0 == nil then
		local want
		if command == Keys.PlaneGear then want = 1 - gear_target
		elseif command == Keys.PlaneGearUp then want = 0
		else want = 1 end
		if not (want == 0 and on_ground()) then gear_target = want end
		return
	end
	if command == CMD_POWER_ON_OFF then
		if is_own_echo(command) then return end  -- our own, from the EXT PWR switch
		if elec_switch ~= nil then elec_switch = not elec_switch end   -- switch follows
		if BX.sim_pwr ~= nil then BX.sim_pwr = not BX.sim_pwr end      -- the sim toggled its own power
		return
	end
	if command == CMD_EXT_PWR then
		if elec_switch ~= nil and (value or 1) ~= 0 then
			if elec_switch or BX.BATT.s > 0 then elec_switch = not elec_switch end   -- a flat battery cannot be switched on (the sim's electric power follows: synced every frame in update)
		end
		return
	end
	if command == CMD_MASTER_ARM or command == CMD_DAY_NIGHT then
		if (value or 1) ~= 0 then
			if command == CMD_MASTER_ARM then
				laser_on = not laser_on
				send_cmd(CMD_LASER)
			end                                         -- (DAY/NIGHT 10979 = the old FLIR click, now 11511-11513)
		end
		return
	end
	if command == CMD_TAXI_LDG_SW or command == CMD_ANTICOL_SW or command == BX.CMD_NAV_SW then
		if (value or 1) ~= 0 then
			if command == BX.CMD_NAV_SW then            -- NAV LTS: the navigation lights
				nav_on = not nav_on
				send_cmd(CMD_NAV_LIGHTS)
			elseif command == CMD_ANTICOL_SW then       -- ALL EXT: formation + anti-collision lights
				BX.ext_on = not BX.ext_on
			else
				gear_light = (gear_light + 1) % 3
				send_cmd(CMD_GEAR_LIGHT)
			end
		end
		return
	end
	-- keyboard light commands: keep the knobs in step
	if command == CMD_NAV_LIGHTS or command == CMD_GEAR_LIGHT then
		if not is_own_echo(command) then
			if command == CMD_NAV_LIGHTS then nav_on = not nav_on
			else gear_light = (gear_light + 1) % 3 end
		end
		return
	end
	-- keyboard toggle of the Fantasmagoria pod: the DLIR knob follows (warm-up rules in BX.irads_key)
	if command == BX.CMD_FANTASM then
		if not is_own_echo(command) then BX.irads_key("DLIR", command) end
		return
	end
	-- DUMP/NORM switch: ripple amount one step up / down, lever springs back
	if command == BX.CMD_RIPPLE_LESS or command == BX.CMD_RIPPLE_MORE then
		if (value or 1) ~= 0 then
			local up = (command == BX.CMD_RIPPLE_MORE)
			BX.ripple_sw, BX.ripple_sw_t = up and 1 or -1, BX.RIPPLE_SW_TIME
			local want = math.max(0, math.min(BX.RIPPLE_QTY_MAX, BX.ripple_qty + (up and 1 or -1)))
			local n = (want - BX.ripple_qty) % BX.RIPPLE_QTY_COUNT
			for _ = 1, n do pcall(dispatch_action, nil, BX.CMD_RIPPLE_QTY) end
			BX.qty_echo, BX.qty_echo_t = BX.qty_echo + n, 0.5
			BX.ripple_qty = want
		end
		return
	end
	-- salvo size key (LCtrl+Space): count it unless it is one of ours coming back
	if command == BX.CMD_RIPPLE_QTY then
		if BX.qty_echo > 0 then
			BX.qty_echo = BX.qty_echo - 1
		else
			BX.ripple_qty = (BX.ripple_qty + 1) % BX.RIPPLE_QTY_COUNT
			if BX.ripple_qty > BX.RIPPLE_QTY_MAX then
				-- the key went past 2: step on round to 1
				local n = (0 - BX.ripple_qty) % BX.RIPPLE_QTY_COUNT
				for _ = 1, n do pcall(dispatch_action, nil, BX.CMD_RIPPLE_QTY) end
				BX.qty_echo, BX.qty_echo_t = BX.qty_echo + n, 0.5
				BX.ripple_qty = 0
			end
		end
		return
	end
	-- keyboard laser / ELINT toggles: keep the switches in step
	if command == CMD_LASER or command == CMD_EOS then
		if not is_own_echo(command) then
			if command == CMD_LASER then laser_on = not laser_on
			else BX.irads_key("FLIR", CMD_EOS) end
		end
		return
	end
	if command == BX.ILS.START_CMD then
		local khz = math.floor((value or 0) + 0.5)
		if not BX.ILS.start_done and khz >= 108000 and khz <= 111950 then
			BX.ILS.mhz, BX.ILS.tenth = math.floor(khz / 1000), math.floor(khz / 100) % 10
			BX.ILS.hund = (math.floor(khz / 10) % 10 >= 5) and 5 or 0
			BX.ILS.start_done = true
		end
		return
	end
	if command >= 11960 and command <= 11969 then
		BX.ils_cmd(command, value)
		return
	end
	if command == 13090 then BX.cdu_mark() return end
	if command == 11979 then BX.cdu_next() return end
	if (command >= 12000 and command <= 12025) or (command >= 12040 and command <= 12042) then
		BX.cdu_cmd(command, value)
		return
	end
	if command == BX.TCN.START_CMD then
		local ch = math.floor((value or 0) + 0.5)
		if not BX.TCN.start_done and ch >= 1 and ch <= 126 then
			BX.TCN.ch, BX.TCN.start_done = ch, true
		end
		return
	end
	if command >= BX.TCN.FUNC_UP and command <= BX.TCN.TEST then
		BX.tcn_cmd(command, value)
		return
	end
	if command == BX.APU.CMD then
		if (value or 1) ~= 0 then
			local a = BX.APU
			if a.on then
				a.on, a.ready, a.t = false, false, 0
				BX.apu_say("APU OFF")
			elseif elec_switch or BX.GND.ok or BX.gen_pwr then
				a.on, a.ready, a.t = true, false, 0
				BX.apu_say("APU STARTING - WAIT FOR THE GREEN ENGINE LIGHT")
			else
				BX.apu_say("NO POWER - SWITCH THE BATTERY ON FIRST")
			end
		end
		return
	end
	if command == BX.GND.CMD then
		if (value or 1) ~= 0 then BX.GND.sw = not BX.GND.sw; BX.GND.reset = 0 end
		return
	end
	if command == BX.GND.CMD_DN or command == BX.GND.CMD_UP then      -- EXT PWR clicks: OFF <-> NORM -> RESET
		if (value or 1) ~= 0 then
			local G = BX.GND
			if command == G.CMD_DN then
				if G.reset > 0 then G.reset = 0 else G.sw = false end
			elseif not G.sw then G.sw = true
			else G.reset = G.RESET_S end
		end
		return
	end
	if command == BX.GEN.CMD_L or command == BX.GEN.CMD_R then
		if (value or 1) ~= 0 then                            -- the switch always moves; the bus needs the battery
			local side = (command == BX.GEN.CMD_L) and "L" or "R"
			BX.GEN[side] = not BX.GEN[side]
		end
		return
	end
	if command == CMD_MASTER_L or command == CMD_MASTER_R then
		-- ENG MASTER: OFF -> ON starts that engine, ON -> OFF stops it
		if master and (value or 1) ~= 0 then
			local side = (command == CMD_MASTER_L) and "L" or "R"
			set_master(side, not master[side])
		end
		return
	end
	-- engine start / stop keys: keep the ENG MASTER switches in step
	if command >= ENGINES_START and command <= 314 then
		if is_own_echo(command) or not master then return end
		pcall(function() log.write("F117", log.INFO, string.format("F117 engine command %d (APU ready %s)", command, tostring(BX.APU.ready))) end)
		-- the sim's own start keys cannot be blocked from here: take the start back at once
		if BX.eng_start_gate(command) then return end
		if command == ENGINES_START then master.L, master.R = true, true
		elseif command == ENGINES_STOP then master.L, master.R = false, false
		elseif command == ENG_START.L then master.L = true
		elseif command == ENG_START.R then master.R = true
		elseif command == ENG_STOP.L then master.L = false
		elseif command == ENG_STOP.R then master.R = false end
		return
	end
	if command == CMD_HUD_COLOR or command == CMD_HUD_COLOR_PREV then
		if (value or 1) ~= 0 then
			-- HUD SYM knob: OFF / NIGHT / DAY / AUTO (BX.HUD_SYM_POS), read by HUD/hud.lua
			if command == CMD_HUD_COLOR and hud_color_pos < BX.HUD_SYM_POS - 1 then
				hud_color_pos = hud_color_pos + 1
			elseif command == CMD_HUD_COLOR_PREV and hud_color_pos > 0 then
				hud_color_pos = hud_color_pos - 1
			end
			hud_color_knob = hud_color_pos / (BX.HUD_SYM_POS - 1)   -- 0 OFF, 1/3 NIGHT, 2/3 DAY, 1 AUTO
		end
		return
	end
	if command == CMD_HUD_BRT_DOWN or command == CMD_HUD_BRT_UP then
		if (value or 1) ~= 0 then
			local up = (command == CMD_HUD_BRT_UP)
			-- (2026-11-20) the knob only sets the custom HUD's brightness (F117_HUD_BRT_KNOB ->
			-- HUD/hud.lua); the jet's own HUD stays at minimum (see BX.HUD_MIN below)
			hud_brt_knob = clamp(hud_brt_knob + (up and HUD_BRT_NOTCH or -HUD_BRT_NOTCH), 0, 1)
		end
		return
	end
	-- the sim's own HUD brightness up (any key / control): undone at once
	if command == HUD_BRT_UP then
		if BX.HUD_MIN.TEST_SHOW then return end
		if BX.HUD_MIN.echo > 0 then BX.HUD_MIN.echo = BX.HUD_MIN.echo - 1 return end
		for _ = 1, HUD_BRT_REPEAT * 2 do pcall(dispatch_action, nil, HUD_BRT_DOWN) end
		return
	end
	if command >= BX.MP.CMD0 and command <= BX.MP.CMD0 + 13 then   -- mode-select panel buttons
		if (value or 1) ~= 0 then
			local i = command - BX.MP.CMD0
			BX.MP.pressed[i] = BUTTON_PRESS_TIME   -- push the button in (see update)
			if BX.main_on and i == 3 then BX.cdu_edit() end
			local c = BX.MP.cmd[i]
			if c then
				pcall(dispatch_action, nil, c)
				if c >= 105 and c <= 112 then BX.set_mode(c) end
			end
		end
		return
	end
	-- everything on / off together: all on (BRT) if all were off, otherwise all off
	local function toggle_all_lights()
		local L = BX.lt
		local on = not (L.inst > 1 or L.console > 1 or L.flood > 1)
		for k in pairs(L) do L[k] = on and #BX.LT_LEVELS or 1 end
		return on
	end
	if BX.LT_CYCLE[command] then                        -- keybinds: one step brighter, BRT -> OFF
		if (value or 1) ~= 0 then
			local k = BX.LT_CYCLE[command]
			BX.lt[k] = BX.lt[k] % #BX.LT_LEVELS + 1
		end
		return
	end
	if BX.LT_STEP[command] then                         -- knob clicks: dimmer / brighter, no wrap
		if (value or 1) ~= 0 then
			local k, d = BX.LT_STEP[command][1], BX.LT_STEP[command][2]
			BX.lt[k] = math.max(1, math.min(#BX.LT_LEVELS, BX.lt[k] + d))
		end
		return
	end
	if command == BX.CMD_CAUTION_RESET then
		if (value or 1) ~= 0 then
			BX.master_caution = false
		end
		return
	end
	if command == BX.CMD_LAMP_TEST then
		if (value or 1) ~= 0 then
			BX.lamp_test = (BX.lamp_test + 1) % (BX.LAMP_COUNT + 1)
			if BX.lamp_test == 0 then
				say("LAMP TEST OFF")
			else
				say(string.format("LAMP TEST: LAMP %d OF %d", BX.lamp_test, BX.LAMP_COUNT), 5)
			end
		end
		return
	end
	if command == BX.CMD_PART_TEST then
		if (value or 1) ~= 0 then
			if BX.part_test > 0 then set_aircraft_draw_argument_value(BX.PART_TEST_ARGS[BX.part_test], 0) end
			BX.part_test = (BX.part_test + 1) % (#BX.PART_TEST_ARGS + 1)
			if BX.part_test == 0 then
				say("MODEL PART TEST OFF")
			else
				set_aircraft_draw_argument_value(BX.PART_TEST_ARGS[BX.part_test], 1)
				say(string.format("MODEL PART TEST: ARG %d (%d OF %d)", BX.PART_TEST_ARGS[BX.part_test], BX.part_test, #BX.PART_TEST_ARGS), 6)
			end
		end
		return
	end
	if BX.RELEASE_ON[command] or BX.RELEASE_OFF[command] then
		if BX.BAY_AUTO then
			if BX.RELEASE_ON[command] then
				BX.release_held = true
				if bomb_bay_target < 0.5 and not on_ground() and BX.bay.knob == 1 then
					bomb_bay_target, BX.bay_auto = 1, true
				end
			else
				BX.release_held = false
				BX.bay_close_timer = BX.BAY_AUTO_CLOSE_S
			end
		end
		return
	end
	if command == Keys.PlaneCockpitIllumination
	or command == Keys.PlaneCockpitIlluminationGauges
	or command == Keys.PlaneCockpitIlluminationPanels then
		if is_own_echo(command) then return end    -- our own, from the STORM FLOOD knob
		toggle_all_lights()
	elseif command == CMD_BOMB_BAY_TOGGLE then
		bomb_bay_target = (bomb_bay_target > 0.5) and 0 or 1
		BX.bay_auto = false; BX.bay.knob = 1
	elseif command == CMD_BOMB_BAY_OPEN then
		bomb_bay_target = 1
		BX.bay_auto = false; BX.bay.knob = 1
	elseif command == CMD_BOMB_BAY_CLOSE then
		bomb_bay_target = 0
		BX.bay_auto = false; BX.bay.knob = 1
	elseif BRAKE_AXES[command] then
		pcall(dispatch_action, nil, BRAKE_AXES[command], -(value or 0))
		if BX.PARK.on then pcall(dispatch_action, nil, BX.PARK.ON_CMD) end   -- parked: brakes stay on
	end
end

-------------------------------------------------------------------------------
-- per-frame update
-------------------------------------------------------------------------------
function update()
	-- DIAGNOSTIC (TRIM YAW lever, 2026-11-26): what the main cockpit sees - param and the drawn arg 1277. Globals only.
	if get_cockpit_draw_argument_value and log and log.write then
		F117_YDBG_P = get_param_handle("F117_TRIM_YAW"):get()
		F117_YDBG_A = get_cockpit_draw_argument_value(1277)
		F117_YDBG_K = string.format("%s / %.3f", tostring(F117_YDBG_P), F117_YDBG_A or -9)
		if F117_YDBG_K ~= F117_YDBG_LAST then
			log.write("F117", log.INFO, "TRIM YAW main-cockpit param / arg1277 = " .. F117_YDBG_K)
			F117_YDBG_LAST = F117_YDBG_K
		end
	end
	-------------------------------------------------------------------- flight
	local ias_kts = read("getIndicatedAirSpeed") * MS_TO_KTS
	local alt_ft  = read("getBarometricAltitude") * M_TO_FT
	local vvi_fpm = read("getVerticalVelocity") * M_TO_FT * 60
	local g       = read("getVerticalAcceleration")
	local aoa_deg = read("getAngleOfAttack") * RAD_TO_DEG
	local pitch   = read("getPitch") * RAD_TO_DEG
	local roll    = read("getRoll") * RAD_TO_DEG
	local hdg     = (read("getMagneticHeading") * RAD_TO_DEG) % 360
	local beta    = read("getAngleOfSlide") * RAD_TO_DEG
	local yawrate = read("getRateOfYaw") * RAD_TO_DEG

	set("F117_IAS_KTS",   ias_kts)
	-- AoA needle: without airflow the sensor jumps about, so it rests on 0 below 80 kt (as the HUD does,
	-- HUD/hud.lua AOA_MIN_IAS); lightly smoothed
	BX.aoa_needle = lag(BX.aoa_needle or 0, (ias_kts > 80) and aoa_deg or 0, 6)
	set("F117_AOA_UNITS", BX.aoa_needle)    -- 1 gauge unit = 1 degree AoA
	set("F117_G",         g)
	set("F117_VVI_FPM",   vvi_fpm)
	-- main power level (see pwr_level above); the ADI topples to a fixed tilt without power
	-- a running engine with its GEN switch ON powers the jet by itself: the battery switch is not needed then
	BX.gen_pwr = (BX.GEN.L and read("getEngineLeftRPM") >= GEN_ONLINE_RPM)
		or (BX.GEN.R and read("getEngineRightRPM") >= GEN_ONLINE_RPM) or false
	-- the sim's own electric power (its HUD / MFDs / systems) = battery switch OR generators OR ground power: toggle it when it differs
	if elec_switch ~= nil then
		if BX.batt_update(elec_switch, BX.gen_pwr or BX.GND.ok or BX.APU.ready) then elec_switch = false end   -- flat: the switch falls back to OFF
		BX.sim_power_sync(elec_switch, BX.gen_pwr, BX.GND.ok)
	end
	pwr_level = lag(pwr_level, (elec_switch == nil or elec_switch or BX.GND.ok or BX.gen_pwr) and 1 or 0, 3)
	set("F117_PITCH_DEG", pitch * pwr_level + (1 - pwr_level) * -25)
	set("F117_ROLL_DEG",  roll * pwr_level + (1 - pwr_level) * 30)
	set("F117_HDG_DEG",   hdg)
	-- Center TV repeats the cockpit instruments. Round first so north never displays as 360.
	set("F117_TV_HDG", math.floor(hdg + 0.5) % 360)
	set("F117_TV_ALT_FT", math.floor(alt_ft + 0.5))
	set("F117_SLIP",      clamp(beta / 8, -1, 1))
	set("F117_TURN",      clamp(yawrate / 6, -1, 1))   -- full deflection = 2x standard rate

	-- barometric altimeter: pointer = 1000 ft / rev, counter drums 10k/1k/100/10
	set("F117_ALT_PTR",  (math.max(alt_ft, 0) % 1000) / 1000)
	set("F117_ALT_D10K", drum(alt_ft, 10000, 10))
	set("F117_ALT_D1K",  drum(alt_ft, 1000, 10))
	set("F117_ALT_D100", drum(alt_ft, 100, 10))
	set("F117_ALT_D10",  drum(alt_ft, 10))

	-- standby altimeter
	set("F117_STBY_ALT_1K",  (math.max(alt_ft, 0) % 10000) / 10000)
	set("F117_STBY_ALT_10K", (math.max(alt_ft, 0) % 100000) / 100000)

	------------------------------------------------------------------- engines
	local rpm_l = read("getEngineLeftRPM")
	local rpm_r = read("getEngineRightRPM")
	local ftit_l = read("getEngineLeftTemperatureBeforeTurbine")
	local ftit_r = read("getEngineRightTemperatureBeforeTurbine")
	local ff_l = read("getEngineLeftFuelConsumption") * 3600 * KG_TO_LB   -- kg/s -> pph
	local ff_r = read("getEngineRightFuelConsumption") * 3600 * KG_TO_LB

	-- Single-engine fallback: if the sim reports no right engine at all, the right
	-- gauges copy the left. Only while the right engine should be running (R ENG
	-- MASTER on) and only until the sim has ever shown a right-engine reading -
	-- otherwise starting just the left engine moved the right gauges too.
	if rpm_r > 1 then right_engine_seen = true end
	if not right_engine_seen and (master == nil or master.R) then
		if rpm_r == 0 and rpm_l > 0 then rpm_r = rpm_l end
		if ftit_r == 0 and ftit_l > 0 then ftit_r = ftit_l end
		if ff_r == 0 and ff_l > 0 then ff_r = ff_l end
	end

	-- electrical power (screens)
	local gen_online = math.max(rpm_l, rpm_r) >= GEN_ONLINE_RPM
	if elec_switch == nil then
		-- first frame: hot / air start = everything on, cold start = all off
		elec_switch = gen_online
		master ={L = rpm_l >= GEN_ONLINE_RPM, R = rpm_r >= GEN_ONLINE_RPM}
		master_pos.L = master.L and 1 or 0
		master_pos.R = master.R and 1 or 0
		-- hot / air start: engines already run the generators, so the APU starts OFF
		-- (it is only needed to restart an engine: switch it on again first)
		BX.APU.on, BX.APU.ready, BX.APU.t = false, false, 0
		BX.GEN.L, BX.GEN.R = master.L, master.R           -- running engines: GEN switches already ON
		BX.GND.sw = master.L or master.R                  -- ... and EXT PWR at NORM
	end
	-- APU: spools up while it is on and the battery is on; the ENGINE button lamp blinks, then stays green
	do
		local a = BX.APU
		if a.on and not (elec_switch or BX.GND.ok or BX.gen_pwr) then a.on, a.ready, a.t = false, false, 0 end   -- no power: APU stops
		if a.on then
			a.t = math.min(a.t + update_time_step, a.SPOOL)
			if not a.ready and a.t >= a.SPOOL then
				a.ready = true
				BX.apu_say("APU READY - ENGINES CAN BE STARTED")
			end
		end
		local lamp = 0
		if a.ready then lamp = 1
		elseif a.on and math.floor(a.t * 2) % 2 == 0 then lamp = 1 end            -- blinks at 1 Hz while spooling
		set("F117_APU_SW", a.on and 1 or 0)
		set("F117_APU_LAMP", lamp)
		set("F117_APU_READY", a.ready and 1 or 0)        -- ENGINE page, STRT view
	end
	-- generators and main bus (BX.GEN, see above)
	do
		local g = BX.GEN
		g.ok_l = g.L and rpm_l >= GEN_ONLINE_RPM or false             -- no battery needed any more
		g.ok_r = g.R and rpm_r >= GEN_ONLINE_RPM or false
		if BX.GND.on and not on_ground() then BX.GND.on = false end    -- the ground crew disconnects it in the air
		BX.GND.ok = BX.GND.on and BX.GND.sw                              -- ground power connected AND EXT PWR at NORM
		local main = BX.GND.ok or g.ok_l or g.ok_r or (elec_switch and (not g.GATE or BX.APU.ready))
		if BX.GND.reset > 0 then BX.GND.reset = math.max(0, BX.GND.reset - update_time_step) end   -- RESET springs back to NORM
		set("F117_GND_PWR_SW", (BX.GND.sw and BX.GND.reset > 0) and 1 or (BX.GND.sw and 0.5 or 0))
		BX.main_on = main and true or false                              -- read by the mode panel / panel lettering below
		set("F117_MAIN_BUS", main and 1 or 0)
		set("F117_GEN_L_SW", g.L and 1 or 0)
		set("F117_GEN_R_SW", g.R and 1 or 0)
	end
	-- TACAN panel: state for the export bridge, the HUD and the model (drums, knobs, TEST lamp)
	do
		local T = BX.TCN
		set("F117_TCN_FUNC", T.func)
		set("F117_TCN_CH", T.ch)
		set("F117_TCN_Y", T.y and 1 or 0)
		set("F117_TCN_DG1", math.floor(T.ch / 100) / 10)             -- drum digits, digit / 10
		set("F117_TCN_DG2", (math.floor(T.ch / 10) % 10) / 10)
		set("F117_TCN_DG3", (T.ch % 10) / 10)
		set("F117_TCN_XY_DRUM", T.y and 1 or 0)
		set("F117_TCN_FUNC_KNOB", T.func / 4)
		set("F117_TCN_TENS_KNOB", math.floor(T.ch / 10) / 12)
		set("F117_TCN_ONES_KNOB", (T.ch % 10) / 9)
		set("F117_TCN_VOL_KNOB", T.vol)
		if T.test_t > 0 then T.test_t = T.test_t - update_time_step end
		set("F117_TCN_TEST_LAMP", (T.test_t > 0 and elec_switch) and 1 or 0)
		local I = BX.ILS
		local khz = BX.ils_khz()
		set("F117_ILS_PWR", I.pwr and 1 or 0)
		set("F117_ILS_FREQ", khz)
		set("F117_ILS_MHZ", khz / 1000)                               -- the same in MHz (MFD NAV page)
		local n = math.floor(khz / 10)                                  -- 10830: the five wheels "1 0 8 3 0"
		set("F117_ILS_DG1", (math.floor(n / 10000) % 10) / 10)
		set("F117_ILS_DG2", (math.floor(n / 1000) % 10) / 10)
		set("F117_ILS_DG3", (math.floor(n / 100) % 10) / 10)
		set("F117_ILS_DG4", (math.floor(n / 10) % 10) / 10)
		set("F117_ILS_DG5", (n % 10) / 10)
		set("F117_ILS_PWR_KNOB", I.pwr and 1 or 0)
		set("F117_ILS_VOL_KNOB", I.vol)
	end
	BX.cdu_poll_adv()
	BX.cdu_publish(set, update_time_step)
	BX.cdud_publish(set, {dt = update_time_step, batt = (elec_switch or BX.GND.ok or BX.gen_pwr) and true or false, hdg = hdg,
		tas = read("getTrueAirSpeed") * 1.94384, alt = alt_ft})
	-- forget echoes that never came back
	for c, t in pairs(echo) do
		t = t - update_time_step
		echo[c] = (t > 0) and t or nil
	end

	-- power follows the EXT PWR switch / keyboard power command
	set("F117_ELEC_POWER", (elec_switch or BX.GND.ok or BX.gen_pwr) and 1 or 0)

	-- engine panel switches
	set("F117_EXT_PWR_SW", elec_switch and 1 or 0)
	set("F117_MASTER_ARM_SW", laser_on and 1 or 0)
	set("F117_DAY_NIGHT_SW", 0)                                  -- no function: OFF
	set("F117_PODS_SW", eos_on and 1 or 0)                       -- TV pod is on (read by HUD/hud.lua)
	set("F117_ICS_SW", BX.ics_on and 1 or 0)                     -- Fantasmagoria pod is on
	-- IRADS knobs and status lamps (BX.IRADS): warm-up runs while the knob is at STBY or beyond with the main bus up
	do
		local W = BX.IRADS
		local batt = (elec_switch or BX.GND.ok or BX.gen_pwr) and true or false
		W.t = (W.t or 0) + update_time_step
		if W.FAN_LBL then                            -- is the Fantasmagoria pod on a station?
			local found = false
			for i = 1, W.ST_MAX or 4 do
				local h = W.lbl_h[i]
				if not h then h = get_param_handle(string.format("F117_ST_S%d_LBL", i)); W.lbl_h[i] = h end
				if h:get() == W.FAN_LBL then found = true end
			end
			W.fan = found
		end
		if W.t < W.INIT_S then                       -- start-up: both knobs held at OFF, clicks dropped
			W.FLIR.pos, W.FLIR.warm, W.DLIR.pos, W.DLIR.warm = 0, 0, 0, 0
			W.FLIR.keep, W.DLIR.keep = false, false
			W.FLIR.net, W.DLIR.net = nil, nil
		else
			BX.irads_flush()
		end
		for pod, knob_arg in pairs({FLIR = "F117_FLIR_KNOB", DLIR = "F117_DLIR_KNOB"}) do
			local I = W[pod]
			local fitted = (pod == "FLIR") or W.fan
			-- warm-up is a progress bar: the seconds spent at STBY (or beyond) add up over several visits and are
			-- kept while the knob is at OFF; lost when the engines stop (running -> stopped) or the pod is removed
			if (I.eng_was and not gen_online) or not fitted then I.warm = 0 end
			I.eng_was = gen_online
			if I.pos > 0 and (I.pos_prev or 0) == 0 then I.skip_red = I.warm > 0 end   -- coming back to a part-warmed pod: no red phase
			I.pos_prev = I.pos
			if I.pos == 0 or not fitted then
				I.t = 0
			elseif BX.main_on then
				I.warm = math.min(I.warm + update_time_step, W.WARM_S)
				I.t = (I.t or 0) + update_time_step
			end
			if I.skip_red then I.t = math.max(I.t or 0, W.RED_S) end
			-- OFF: all lamps dark. STBY: red for RED_S seconds (power-up), then yellow while warming, green when ready
			local green = I.pos > 0 and I.warm >= W.WARM_S
			local yellow = I.pos > 0 and not green and (I.t or 0) >= W.RED_S
			local red = I.pos > 0 and not green and not yellow
			if not fitted then green, yellow, red = false, false, I.pos > 0 end   -- no Fantasmagoria pod: dark at OFF, steady red from STBY on
			local nm = "F117_" .. pod .. "_LAMP_"
			set(knob_arg, I.pos / 3)
			set(nm .. "R", (batt and red) and 1 or 0)
			set(nm .. "Y", (batt and yellow) and 1 or 0)
			set(nm .. "G", (batt and green) and 1 or 0)
			-- Reflect the existing FLIR controls. The two small corner labels leave the video center clear.
			if pod == "FLIR" then
				local powered = batt and BX.main_on
				local standby = powered and I.pos == 1
				local live = powered and BX.tv_live()
				if not powered or I.pos == 0 then I.night = false end
				set("F117_TV_CLEAN", BX.tv_clean and 1 or 0)
				set("F117_TV_OFF", powered and I.pos == 0 and 1 or 0)
				set("F117_TV_STBY", standby and 1 or 0)
				set("F117_TV_IR", live and I.pos == 2 and 1 or 0)
				set("F117_TV_IR_LSR", live and I.pos == 3 and 1 or 0)
				set("F117_TV_NIGHT", live and I.night and 1 or 0)
				set("F117_TV_WARM_SEC", standby and not green and math.ceil(W.WARM_S - I.warm) or 0)
				set("F117_TV_READY", standby and green and 1 or 0)
			end
		end
	end
	-- DUMP/NORM ripple switch: out to one side briefly, then back to the centre
	if BX.ripple_sw_t > 0 then
		BX.ripple_sw_t = BX.ripple_sw_t - update_time_step
		if BX.ripple_sw_t <= 0 then BX.ripple_sw = 0 end
	end
	set("F117_RIPPLE_SW", BX.ripple_sw)
	-- PARK BRAKE: on the ground at the start -> ON; while ON the brakes are re-applied every REPEAT s
	local PK = BX.PARK
	if not PK.started then
		PK.started = true
		BX.park_set(read("getRadarAltitude") < 5 and math.abs(read("getIndicatedAirSpeed")) < 15)
	elseif PK.on then
		PK.t = PK.t - update_time_step
		if PK.t <= 0 then PK.t = PK.REPEAT; pcall(dispatch_action, nil, PK.ON_CMD) end
	end
	set("F117_PARK_BRAKE_SW", PK.on and 1 or 0)
	set("F117_KY_MODE", BX.KY.on and 1 or 0)                    -- KY-58 MODE knob: P / C
	set("F117_KY_VOL", BX.KY.vol)                               -- KY-58 VOLUME knob
	set("F117_RWR_OFF", BX.KY.on and 0 or 1)                    -- RWR scope blank at P
	if BX.POD_C.t > 0 then BX.POD_C.t = BX.POD_C.t - update_time_step end
	set("F117_POD_CENTER_SW", BX.POD_C.t > 0 and 1 or 0)
	set("F117_RIPPLE_QTY", BX.ripple_qty)                        -- STORES page: 1 / 2 / 4 / ALL
	if BX.qty_echo > 0 then                                      -- echoes that never came back
		BX.qty_echo_t = BX.qty_echo_t - update_time_step
		if BX.qty_echo_t <= 0 then BX.qty_echo = 0 end
	end
	set("F117_EXT_LT_POS", 0)                                    -- not used: OFF
	set("F117_TAXI_LDG_SW", ({[0] = 0, -1, 1})[gear_light])      -- OFF / TAXI / LDG

	set("F117_EXT_LT_FORM", 0)                                   -- not used: OFF
	set("F117_ANTICOL_SW", BX.ext_on and 1 or 0)                 -- ALL EXT switch
	set("F117_NAV_LT_SW", nav_on and 1 or 0)                     -- NAV LTS switch

	-- external model lights (need electrical power)
	local pw = elec_switch or BX.gen_pwr
	anticol_clock = (anticol_clock + update_time_step) % ANTICOL_PERIOD
	local function light(arg, on) set_aircraft_draw_argument_value(arg, (pw and on) and 1 or 0) end
	light(EXT_LIGHT.NAV,     nav_on)
	light(EXT_LIGHT.FORM,    BX.ext_on)
	-- the taxi light sits on the nose gear and the landing lights on the main gear:
	-- they only shine with that gear down (the switch can stay on through retraction)
	local nose_down = (GEAR[1].pos or 1) > 0.9
	local main_down = (GEAR[2].pos or 1) > 0.9 and (GEAR[3].pos or 1) > 0.9
	light(EXT_LIGHT.TAXI,    gear_light == 1 and nose_down)
	light(EXT_LIGHT.LANDING, gear_light == 2 and main_down)
	light(EXT_LIGHT.ANTICOL, BX.ext_on and anticol_clock < ANTICOL_ON_TIME)
	for _, side in ipairs({"L", "R"}) do
		local target = master[side] and 1 or 0
		local step = update_time_step / MASTER_TIME
		local p = master_pos[side]
		if p < target then p = math.min(target, p + step) elseif p > target then p = math.max(target, p - step) end
		master_pos[side] = p
		set("F117_ENG_MASTER_" .. side, p)
	end
	set("F117_RPM_L", rpm_l)
	set("F117_RPM_R", rpm_r)
	set("F117_RPM_L_D100", drum(rpm_l, 100, 1))
	set("F117_RPM_L_D10",  drum(rpm_l, 10, 1))
	set("F117_RPM_L_D1",   drum(rpm_l, 1))
	set("F117_RPM_R_D100", drum(rpm_r, 100, 1))
	set("F117_RPM_R_D10",  drum(rpm_r, 10, 1))
	set("F117_RPM_R_D1",   drum(rpm_r, 1))

	set("F117_FTIT_L", ftit_l)
	set("F117_FTIT_R", ftit_r)
	-- thousands drum on this gauge only shows 0 or 1 (frame 1.0 = "1")
	set("F117_FTIT_L_D1000", clamp(drum(ftit_l, 1000, 10) * 10, 0, 1))
	set("F117_FTIT_L_D100",  drum(ftit_l, 100, 10))
	set("F117_FTIT_L_D10",   drum(ftit_l, 10))
	set("F117_FTIT_R_D1000", clamp(drum(ftit_r, 1000, 10) * 10, 0, 1))
	set("F117_FTIT_R_D100",  drum(ftit_r, 100, 10))
	set("F117_FTIT_R_D10",   drum(ftit_r, 10))

	set("F117_FF_L", ff_l)
	set("F117_FF_R", ff_r)
	set("F117_FF_L_D10K", drum(ff_l, 10000, 100))
	set("F117_FF_L_D1K",  drum(ff_l, 1000, 100))
	set("F117_FF_L_D100", drum(ff_l, 100))
	set("F117_FF_R_D10K", drum(ff_r, 10000, 100))
	set("F117_FF_R_D1K",  drum(ff_r, 1000, 100))
	set("F117_FF_R_D100", drum(ff_r, 100))

	-- nozzles (non-afterburning engines: open at idle, closing towards MIL)
	local function nozzle(rpm)
		if rpm < 30 then return 100 end
		return clamp(100 - (rpm - 68) / (100 - 68) * 100, 0, 100)
	end
	noz_l = lag(noz_l, nozzle(rpm_l), 1.5)
	noz_r = lag(noz_r, nozzle(rpm_r), 1.5)
	set("F117_NOZ_L", noz_l)
	set("F117_NOZ_R", noz_r)

	-- oil and hydraulic pressure (derived from engine RPM)
	local function oil(rpm)
		if rpm < 5 then return 0 end
		return clamp(10 + rpm * 0.5, 0, 65)
	end
	local function hyd(rpm)
		return clamp(rpm / 45, 0, 1) * 3000
	end
	oil_l   = lag(oil_l, oil(rpm_l), 2)
	oil_r   = lag(oil_r, oil(rpm_r), 2)
	hyd_pc1 = lag(hyd_pc1, hyd(rpm_l), 3)
	hyd_pc2 = lag(hyd_pc2, hyd(rpm_r), 3)
	hyd_utl = lag(hyd_utl, math.max(hyd(rpm_l), hyd(rpm_r)), 3)
	set("F117_OIL_L", oil_l)
	set("F117_OIL_R", oil_r)
	set("F117_HYD_PC1", hyd_pc1)
	set("F117_HYD_PC2", hyd_pc2)
	set("F117_HYD_UTL", hyd_utl)

	---------------------------------------------------------------------- fuel
	local fuel_lbs = read("getTotalFuelWeight") * KG_TO_LB
	local side_lbs = fuel_lbs / 2
	set("F117_FUEL_INT_LBS", fuel_lbs)
	set("F117_FUEL_TOT_D10K", drum(fuel_lbs, 10000, 100))
	set("F117_FUEL_TOT_D1K",  drum(fuel_lbs, 1000, 100))
	set("F117_FUEL_TOT_D100", drum(fuel_lbs, 100))
	set("F117_FUEL_L_D1K",  drum(side_lbs, 1000, 100))
	set("F117_FUEL_L_D100", drum(side_lbs, 100))
	set("F117_FUEL_R_D1K",  drum(side_lbs, 1000, 100))
	set("F117_FUEL_R_D100", drum(side_lbs, 100))

	------------------------------------------------------------ caution lights
	set("F117_LT_BINGO",    (fuel_lbs < BX.bingo_lbs()) and 1 or 0)
	set("F117_LT_FUEL_LOW", (fuel_lbs < FUEL_LOW_LBS) and 1 or 0)
	-- GEN OUT: engine below generator speed, or (soft gate) its GEN switch OFF
	local gen_out_l = rpm_l < GEN_ONLINE_RPM or (BX.GEN.GATE and not BX.GEN.L)
	local gen_out_r = rpm_r < GEN_ONLINE_RPM or (BX.GEN.GATE and not BX.GEN.R)
	set("F117_LT_L_GEN",    gen_out_l and 1 or 0)
	set("F117_LT_R_GEN",    gen_out_r and 1 or 0)
	set("F117_LT_OIL",      (math.min(oil_l, oil_r) < 10) and 1 or 0)

	-- cautions (need main power), master caution, cockpit lamps
	local airborne = not on_ground()
	local mach     = read("getMachNumber")
	local canopy   = get_aircraft_draw_argument_value(38)
	local active = {
		gen_out_l,                                                     -- 1 L GEN OUT
		gen_out_r,                                                     -- 2 R GEN OUT
		math.min(oil_l, oil_r) < 10,                                   -- 3 OIL PRESS
		math.min(hyd_pc1, hyd_pc2) < 1500,                             -- 4 HYD PRESS
		fuel_lbs < FUEL_LOW_LBS,                                       -- 5 FUEL LOW
		fuel_lbs < BX.bingo_lbs(),                                     -- 6 BINGO FUEL
		mach > BX.LIMIT_MACH,                                             -- 7 OVERSPEED
		g > BX.LIMIT_G_POS or g < BX.LIMIT_G_NEG,                            -- 8 OVER G
		airborne and aoa_deg > BX.LIMIT_AOA_DEG,                          -- 9 HIGH AOA
		airborne and gear_target == 0 and ias_kts < 180
			and read("getRadarAltitude") < 300 and vvi_fpm < 0,        -- 10 GEAR UP (low, slow, descending)
		bomb_bay_pos > 0.5 and not BX.bay_auto and airborne and ias_kts > 450,  -- 11 BAY OPEN (left open at speed)
		type(canopy) == "number" and canopy > 0.1 and math.max(rpm_l, rpm_r) > 60,  -- 12 CANOPY
	}
	local have_power = (elec_switch == nil or elec_switch or BX.GND.ok or BX.gen_pwr)
	local any = false
	for i = 1, BX.CAUTION_COUNT do
		local on = have_power and active[i] or false
		if on and not BX.caution_was[i] then
			BX.master_caution = true
			if i == 7 then say("OVERSPEED - MACH " .. BX.LIMIT_MACH .. " LIMIT", 3)
			elseif i == 8 then say("OVER G", 3)
			elseif i == 10 then say("LANDING GEAR", 3) end
		end
		BX.caution_was[i] = on
		any = any or on
		set("F117_CAUT_" .. i, on and 1 or 0)
	end
	if not any then BX.master_caution = false end
	set("F117_CAUT_ANY", any and 1 or 0)
	set("F117_MASTER_CAUTION", (BX.master_caution and have_power) and 1 or 0)
	local lamp_for = {}
	for i, lamp in pairs(BX.CAUTION_LAMPS) do
		if BX.caution_was[i] then lamp_for[lamp] = true end
	end
	if BX.master_caution then lamp_for[BX.MASTER_CAUTION_LAMP] = true end
	for n = 1, BX.LAMP_COUNT do
		local lit = lamp_for[n]
		if BX.lamp_test > 0 then lit = (n == BX.lamp_test) end
		set("F117_LAMP_" .. n, lit and 1 or 0)
	end
	-- Caution / advisory panel, right console (2026-11-24; 4 columns x 10 rows, cell = 10 * column + row,
	-- model args 1220 + cell, Tools/cockpit_build/build_caution_lamps.py). Legends, column by column:
	--  0: L GEN, L FUEL LOW, L FUEL PRESS, SNGL FCS, HYD, ADC, L EGT, ECS, IR HOT, L AMAD OIL
	--  1: R GEN, R FUEL LOW, R FUEL PRESS, L PLTY, PRI BRAKE, INS, L OIL, OXY LOW, NUCLEAR, R AMAD OIL
	--  2: L CONV, FUEL IND, -, R PLTY, ANTI SKID, AHRS, R OIL, ICING, APU OFF, START ENGD
	--  3: R CONV, PITOT, MACH WARN, A/P SNGLCH, NWS, EMER HYD ON, R EGT, ANTI ICE, X-FEED OPEN, AMAD UNCPL
	-- Only the legends the sim can tell about are wired; the rest stay dark. LT TEST lights every cell.
	do
		local cell = {}
		local fuel_low = fuel_lbs < FUEL_LOW_LBS
		cell[0], cell[10] = gen_out_l, gen_out_r
		cell[1], cell[11] = fuel_low, fuel_low
		cell[4] = math.min(hyd_pc1, hyd_pc2) < 1500
		cell[6], cell[36] = ftit_l > BX.EGT_WARN, ftit_r > BX.EGT_WARN
		cell[16], cell[26] = oil_l < 10, oil_r < 10
		cell[17] = BX.lox <= BX.OXY_LOW_L  -- OXY LOW, panel argument 1237
		cell[28] = (not BX.APU.on) and not airborne                    -- APU OFF (advisory, on the ground) ...
			and not (rpm_l >= GEN_ONLINE_RPM and rpm_r >= GEN_ONLINE_RPM)   -- ... not needed once both engines run
		cell[29] = (master ~= nil) and ((master.L and rpm_l > 1 and rpm_l < GEN_ONLINE_RPM)
			or (master.R and rpm_r > 1 and rpm_r < GEN_ONLINE_RPM))      -- START ENGD
		cell[32] = mach > BX.LIMIT_MACH                                -- MACH WARN
		for i = 0, 39 do
			local on = have_power and (cell[i] or BX.lamp_test > 0)
			set("F117_CAUT_CELL_" .. i, on and 1 or 0)
		end
	end

	------------------------------------------------------------ gear lights
	set("F117_GEAR_N", read("getNoseLandingGearDown"))
	set("F117_GEAR_L", read("getLeftMainLandingGearDown"))
	set("F117_GEAR_R", read("getRightMainLandingGearDown"))
	-- FLAP lamps (cockpit model args 42/43 -> 935/936; Backup/Cockpit_F-117A.EDM.before_flap_lamps):
	-- lit while the flaps are out (external model flap args 9/10), dark when they are up
	local flap = math.max(get_aircraft_draw_argument_value(9) or 0, get_aircraft_draw_argument_value(10) or 0)
	set("F117_FLAP_LAMP", (flap > 0.05) and 1 or 0)
	-- FLIGHT CONTROLS display above the flaps switch (FCS/indicator/page.lua; blank without battery power):
	-- line 1: 1 FLAPS UP / 2 FLAPS DOWN; line 2: 1 AIRBRAKE OFF / 2 AIRBRAKE ON
	do
		-- airbrake (the V-tails splay; same source as TAIL_SPLAY_ARG below): ON once it is open more than 5 %
		local brake = read("getSpeedBrakePos")
		if type(brake) ~= "number" or brake <= 0 then
			local a21 = get_aircraft_draw_argument_value(21)
			brake = type(a21) == "number" and a21 or 0
		end
		-- 16 characters per line. Priority messages replace the default text (warnings flash on 1 s / off 1 s):
		--  line 1: 3 MACH LIMIT, 4 FUEL LOW (flash against the FLAPS text);
		--  line 2: 3 PARK BRAKE ON, 4 BAY DOORS OPEN (replace the AIRBRAKE text)
		BX.fcs_t = (BX.fcs_t or 0) + update_time_step
		local flash = (BX.fcs_t % 1.0) < 0.5
		local l1 = (flap > 0.05) and 2 or (airborne and 0 or 1)       -- airborne: only FLAPS DOWN; on the ground UP/DOWN
		if flash then
			if mach > BX.LIMIT_MACH then l1 = 3
			elseif fuel_lbs < FUEL_LOW_LBS then l1 = 4
			elseif elec_switch and BX.BATT.s < BX.BATT.LOW_S and not (BX.gen_pwr or BX.GND.ok or BX.APU.ready) then l1 = 5 end
		end
		local adv, ready = BX.fcs_advice(rpm_l, rpm_r, airborne)
		local l2 = (brake > 0.05) and 2 or 0                           -- blank while the airbrake is in
		if ready and not airborne and read("getTrueAirSpeed") < 2 then l2 = 15 end   -- READY TO TAXI until it rolls
		local bay = math.max(get_aircraft_draw_argument_value(900) or 0, get_aircraft_draw_argument_value(901) or 0)
		if bay > 0.05 then l2 = 4 end
		if BX.PARK.on then l2 = 3 end
		if adv > 0 then l2 = adv end                                   -- cold-start advice beats everything on line 2
		local pw = (elec_switch or BX.GND.ok or BX.gen_pwr) and true or false
		set("F117_FCS_PWR", pw and 1 or 0)                                    -- unlit dots visible
		set("F117_FCS_L1", pw and l1 or 0)
		set("F117_FCS_L2", pw and l2 or 0)
	end

	---------------------------------------------------------------- controls
	-- Throttle levers (model args 104/105 -> 721/722): -0.1 = OFF detent, 0 = idle,
	-- 1 = MAX. A lever sits in OFF while its engine is off (ENG MASTER OFF) and
	-- follows the throttle input from idle up once that engine is running; it
	-- travels there smoothly instead of jumping.
	local thr_l = read("getThrottleLeftPosition")
	local thr_r = read("getThrottleRightPosition")
	if thr_l > 1.5 then thr_l = thr_l / 100 end
	if thr_r > 1.5 then thr_r = thr_r / 100 end
	local run_l = master == nil or master.L
	local run_r = master == nil or master.R
	-- single-throttle input: the right lever copies the left only while the
	-- right engine runs and the sim reports no separate right throttle
	if thr_r == 0 and thr_l > 0 and run_r and not right_engine_seen then thr_r = thr_l end
	local target_l = run_l and clamp(thr_l, 0, 1) or THR_OFF
	local target_r = run_r and clamp(thr_r, 0, 1) or THR_OFF
	local step = THR_RATE * update_time_step
	thr_pos.L = thr_pos.L + clamp(target_l - thr_pos.L, -step, step)
	thr_pos.R = thr_pos.R + clamp(target_r - thr_pos.R, -step, step)
	set("F117_THR_L", thr_pos.L)
	set("F117_THR_R", thr_pos.R)

	-- afterburner inhibit (see AB_BLOCK above)
	if BX.AB_BLOCK and BX.AB_MAX < 1 and not BX.ab.disabled then
		local a28, a29 = get_aircraft_draw_argument_value(28), get_aircraft_draw_argument_value(29)
		local burning = math.max(type(a28) == "number" and a28 or 0, type(a29) == "number" and a29 or 0)
			> math.max(0.02, BX.AB_MAX)
		local pos = clamp(math.max(thr_l, thr_r), 0, 1)
		if BX.ab.wait > 0 then
			BX.ab.wait = BX.ab.wait - update_time_step
			if BX.ab.wait <= 0 and BX.ab.target then
				-- did the throttle go where it was sent?
				if math.abs(pos - BX.ab.target) <= 0.15 then
					BX.ab.tries = 0
				else
					BX.ab.tries = BX.ab.tries + 1
					if math.abs(pos - (1 - BX.ab.target)) <= 0.15 then BX.ab.sign = -BX.ab.sign end  -- axis runs the other way
					if BX.ab.tries >= 4 then
						BX.ab.disabled = true
						say("AFTERBURNER INHIBIT NOT AVAILABLE", 5)
					end
				end
				BX.ab.target = nil
			end
		elseif burning and pos > 0.3 then
			BX.ab.target = pos - BX.AB_STEP
			pcall(dispatch_action, nil, BX.CMD_THRUST_AXIS, BX.ab.sign * (1 - 2 * BX.ab.target))
			BX.ab.wait = BX.AB_WAIT
			if not BX.ab.told then
				BX.ab.told = true
				say(BX.AB_MAX > 0 and "AFTERBURNER LIMITED" or "AFTERBURNER INHIBITED", 3)
			end
		end
	end
	set("F117_STICK_PITCH", read("getStickPitchPosition") / 100)
	set("F117_STICK_ROLL",  read("getStickRollPosition") / 100)
	set("F117_RUDDER",      read("getRudderPosition") / 100)

	------------------------------------------------------------------- clock
	local t = get_absolute_model_time and get_absolute_model_time() or 0
	set("F117_CLOCK_H", (t / 3600) % 12)
	set("F117_CLOCK_M", (t / 60) % 60)

	------------------------------------------------------------ panel lights
	-- cockpit lighting needs electrical power (the knobs still move without it)
	do
		local L, V, M = BX.lt, BX.LT_LEVELS, BX.LT_MAX
		-- (2026-11-22: no longer scaled by pwr_level - on a cold start the jet has no generator power
		-- and the lights stayed dark, which looked like the knobs doing nothing; they run off the battery)
		-- (2026-11-24, user: the orange mode-select panel must only glow with the aircraft powered, like the
		-- MFDs) the panel lettering backlight (887, incl. the mode panel legends) needs the main bus
		set("F117_PANEL_LIGHTS", BX.main_on and V[L.console] * M.console or 0)   -- panel lettering backlight (887)
		set("F117_INST_LIGHTS",  V[L.inst] * M.inst)         -- instrument backlight (938)
		set("F117_FLOOD_LIGHTS", V[L.flood] * M.flood)       -- flood lights (839)
		-- DIAGNOSTIC (2026-11-22): true = the three lights pulse 0..1 every 6 s whatever the knobs say.
		-- If the cockpit pulses, the model is fine and the knob / command path is at fault; if not, the model.
		if BX.LT_TEST then
			local p = 0.5 + 0.5 * math.sin(t * 2 * math.pi / 6)
			set("F117_PANEL_LIGHTS", p)
			set("F117_INST_LIGHTS", p)
			set("F117_FLOOD_LIGHTS", p)
		end
		set("F117_LT_KNOB_INST",    V[L.inst])                           -- knobs: OFF 0 .. BRT 1
		set("F117_LT_KNOB_CONSOLE", V[L.console])
		set("F117_LT_KNOB_FLOOD",   V[L.flood])
	end
	set("F117_AUX_INST_KNOB", 0)     -- AUX INST knob: no function, it stays at OFF
	-- Airbrake: the V-tails splay outward (about 10 degrees each) as the speed brake
	-- opens. External model Shapes/F-117.edm: the tails' toe-out (Bone.034/035) was on
	-- the flap args 9/10 and is now on private arg 965 (wing flaps keep 9/10;
	-- Backup/F-117.edm.before_tail_airbrake). Speed brake position = sensor value, or the
	-- sim's standard speed brake arg 21 if the sensor is unavailable.
	local brake = read("getSpeedBrakePos")
	if type(brake) ~= "number" or brake <= 0 then
		local a21 = get_aircraft_draw_argument_value(21)
		brake = type(a21) == "number" and a21 or 0
	end
	set_aircraft_draw_argument_value(TAIL_SPLAY_ARG, clamp(brake, 0, 1))
	set("F117_HUD_BRT_KNOB", hud_brt_knob)
	-- the jet's own HUD to minimum brightness, once, shortly after the start
	-- ("HUD brightness down" is a held control in DCS: one command per frame for FOR seconds)
	if not BX.HUD_MIN.done then
		BX.HUD_MIN.t = BX.HUD_MIN.t + update_time_step
		if BX.HUD_MIN.t >= BX.HUD_MIN.AT then
			pcall(dispatch_action, nil, BX.HUD_MIN.DOWN)
			if BX.HUD_MIN.t >= BX.HUD_MIN.AT + BX.HUD_MIN.FOR then BX.HUD_MIN.done = true end
		end
	end
	set("F117_HUD_COLOR_KNOB", hud_color_knob)
	set("F117_HUD_SYM", hud_color_pos + 1)         -- 1 OFF, 2 NIGHT, 3 DAY, 4 AUTO (HUD/hud.lua; 0 = not set yet)
	-- mode-select panel: buttons in while pressed, then back out; the active mode's legend lit
	do
		local mp = BX.MP
		BX.mp_update(set, update_time_step)
		local alt_on = (mp.alt_sw:get() or 0) > 0.5
		set("F117_AV_MODE", mp.mode)                       -- avionics master mode (105 NAV, 111 A/G ...): NAV page
		local apm = math.floor((tonumber(mp.ap_mode:get()) or 0) + 0.5)
		local spd_on = (tonumber(mp.ap_spd:get()) or 0) > 0.5
		for i = 0, 13 do
			local t = mp.pressed[i] or 0
			set(mp.btn[i], t > 0 and 1 or 0)
			mp.pressed[i] = (t > 0) and (t - update_time_step) or nil
			local lit = (mp.lamp_mode[i] ~= nil and mp.lamp_mode[i] == mp.mode) or (i == mp.ALT and alt_on)
				or (mp.ap_lamp[i] ~= nil and mp.ap_lamp[i] == apm) or (i == mp.SPD and spd_on)
			lit = lit or (i == 3 and BX.CDU.edit)
			set(mp.lamp[i], (lit and BX.main_on) and 1 or 0)
		end
	end

	--------------------------------------------- external model engine args
	-- copy engine fan animation from args 325/324 to the model's 407/408
	local propeller_L = get_aircraft_draw_argument_value(325)
	local propeller_R = get_aircraft_draw_argument_value(324)
	if propeller_L then
		set_aircraft_draw_argument_value(407, propeller_L)
	end
	if propeller_R then
		set_aircraft_draw_argument_value(408, propeller_R)
	end

	--------------------------------------------------------- bomb bay doors
	-- automatic doors: close a few seconds after the release button is let go
	if BX.bay_auto and not BX.release_held then
		BX.bay_close_timer = BX.bay_close_timer - update_time_step
		if BX.bay_close_timer <= 0 then
			bomb_bay_target, BX.bay_auto = 0, false
		end
	end
	local B = BX.bay
	if B.net < 0 then B.knob = math.max(0, B.knob - 1) elseif B.net > 0 then B.knob = math.min(2, B.knob + 1) end
	B.net = 0
	local tL = (B.knob == 0) and 1 or ((B.knob == 1) and bomb_bay_target or 0)
	local tR = (B.knob == 2) and 1 or ((B.knob == 1) and bomb_bay_target or 0)
	local step = update_time_step / (BX.bay_auto and BX.BAY_AUTO_TIME_S or BOMB_BAY_TIME_S)
	B.L, B.R = BX.bay_move(B.L, tL, step), BX.bay_move(B.R, tR, step)
	if BX.FIRE.held and not BX.FIRE.sent and BX.fire_doors_ok() then
		BX.FIRE.sent = true
		pcall(dispatch_action, nil, 84)
	end
	bomb_bay_pos = math.max(B.L, B.R)                    -- "a door is open" for the STORES page and the cautions
	-- Shapes/F-117.edm (checked in the bone tree 2026-11-24): Bone.038 = Right_Missiles_Door on arg 900, Bone.039 = Left_Missiles_Door on
	-- arg 901, and the rack / linkage chain Bone.070-051-052-050 (carries both the MSL_ and MSR_ stations) on arg 902
	set_aircraft_draw_argument_value(BOMB_BAY_ARG, B.R)  -- right door
	set_aircraft_draw_argument_value(901, B.L)           -- left door
	-- the rack (one chain for both bays, it deploys at 0.6..1.0 of its arg, i.e. once the door is fully open) lowers only while BOTH doors are
	-- open: with max() the rack of the closed bay came down through its closed door (2026-11-24); a per-side rack needs bone nodes the model lacks
	set_aircraft_draw_argument_value(902, math.min(B.L, B.R))  -- shared rack
	set("F117_BAY_POS", bomb_bay_pos)    -- for the STORES page
	-- DOOR TRAP squares above the BAY DOOR knob (Tools/cockpit_build/build_irads.py, args 1266 L / 1267 R): green while that door is open
	local bpw = (elec_switch or BX.GND.ok or BX.gen_pwr) and true or false
	set("F117_BAY_LAMP_L", (B.L > 0.05 and bpw) and 1 or 0)
	set("F117_BAY_LAMP_R", (B.R > 0.05 and bpw) and 1 or 0)
	set("F117_BAY_KNOB", B.knob / 2)

	------------------------------------------------------------ landing gear
	if gear_target == nil then
		-- first frame: start from where the sim has the gear (at rest both
		-- writers agree, so the standard arg is reliable here)
		for _, leg in ipairs(GEAR) do
			local v = get_aircraft_draw_argument_value(leg.std)
			leg.pos = (type(v) == "number" and v > 0.5) and 1 or 0
		end
		gear_target = GEAR[1].pos
		local h = GEAR_HANDLE:get()
		if type(h) == "number" then
			gear_handle_0, gear_target_0 = h, gear_target
		end
		-- (lever direction is fixed below; calibrating it from arg 83 at spawn
		--  gave a different direction depending on how the mission started)
	elseif gear_handle_0 ~= nil then
		-- follow the sim's gear handle: same value as at spawn = same state
		local h = GEAR_HANDLE:get()
		if type(h) == "number" then
			if math.abs(h - gear_handle_0) < 0.5 then
				gear_target = gear_target_0
			else
				gear_target = 1 - gear_target_0
			end
		end
	end
	for _, leg in ipairs(GEAR) do
		local step = update_time_step / leg.time
		if leg.pos < gear_target then
			leg.pos = math.min(gear_target, leg.pos + step)
		elseif leg.pos > gear_target then
			leg.pos = math.max(gear_target, leg.pos - step)
		end
		set_aircraft_draw_argument_value(leg.arg, leg.pos)
	end

	-- cockpit gear lever: follows the handle (target), not the gear legs
	-- LEVER_DOWN_VALUE: arg 770 value that shows the lever DOWN. Fixed (no spawn
	-- calibration). Tested in-game: 1 showed the lever up with the gear down, so 0.
	local LEVER_DOWN_VALUE = 0
	local down_value = LEVER_DOWN_VALUE
	local lever_target = (gear_target == 1) and down_value or (1 - down_value)
	if lever_pos == nil then lever_pos = lever_target end
	local lstep = update_time_step / LEVER_TIME
	if lever_pos < lever_target then
		lever_pos = math.min(lever_target, lever_pos + lstep)
	elseif lever_pos > lever_target then
		lever_pos = math.max(lever_target, lever_pos - lstep)
	end
	set("F117_GEAR_LEVER", lever_pos)

	-- F-117 cockpit model gauges (see BX.f117_cockpit)
	BX.f117_cockpit(rpm_l, rpm_r, ftit_l, ftit_r, ff_l, ff_r, fuel_lbs, g, alt_ft)
end

need_to_be_closed = false
