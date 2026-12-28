-------------------------------------------------------------------------------
-- DCS loads the cockpit model named "Cockpit_" .. <unit type>, i.e.
-- Cockpit/Shape/Cockpit_F-117A.EDM.
--   false : F-117 cockpit model (since 2026-11-19, built in Blender from the
--           Downloads\F-117_cockpit OBJ; gauge args 700-779, canopy 181)
--   true  : the former F-15C cockpit. To go back, copy
--           Backup/Cockpit_F-117A.EDM.f15c_cockpit over Cockpit/Shape/Cockpit_F-117A.EDM,
--           set this to true and set shape_name in Clickable/.../mainpanel_init.lua
--           back to "F-117A-CLICKABLE".
-------------------------------------------------------------------------------
local USE_F15C_COCKPIT = false

shape_name = "Cockpit_F-117A"

is_EDM			   = true
new_model_format   = true
ambient_light    = {255,255,255}
ambient_color_day_texture    = {72, 100, 160}
ambient_color_night_texture  = {40, 60 ,150}
ambient_color_from_devices   = {50, 50, 40}
ambient_color_from_panels	 = {35, 25, 25}

dusk_border					 = 0.4
draw_pilot					 = false

external_model_canopy_arg	 = 38

use_external_views = false

day_texture_set_value   = 0.0
night_texture_set_value = 0.1

local controllers = LoRegisterPanelControls()
local RAD_TO_DEG = 57.2958

-- helper: a gauge driven by a parameter published from SYSTEM/ext_sys.lua
local function copy(t)
	local r = {}
	for i, v in ipairs(t) do r[i] = v end
	return r
end

-- The needles/drums/controls in Cockpit_F-117A.EDM were renumbered into 700-769
-- (original model: Backup/Cockpit_F-117A.EDM.original). The Su-25T avionics
-- (old = 54) animate args 0-601 every frame, which made the needles flicker;
-- 700-769 are used only by these gauges. Arg numbers in this file are the
-- ORIGINAL F-15C numbers; this table converts them. Args not in the table
-- (lamp glow 39-41, backlight 180, canopy 181) keep their original numbers.
local REMAP = {[6]=700, [7]=701, [8]=702, [9]=703, [10]=704, [11]=705, [12]=706, [14]=707,
	[16]=708, [17]=709, [18]=710, [19]=711, [22]=712, [24]=713, [25]=714, [30]=715, [31]=716,
	[32]=717, [71]=718, [74]=719, [81]=720, [104]=721, [105]=722, [107]=723, [108]=724,
	[109]=725, [110]=726, [111]=727, [112]=728, [113]=729, [148]=730, [207]=731, [212]=732,
	[219]=733, [220]=734, [225]=735, [260]=736, [261]=737, [262]=738, [263]=739, [264]=740,
	[265]=741, [266]=742, [500]=743, [520]=744, [521]=745, [522]=746, [523]=747, [524]=748,
	[525]=749, [526]=750, [527]=751, [528]=752, [529]=753, [530]=754, [531]=755, [532]=756,
	[533]=757, [534]=758, [535]=759, [536]=760, [537]=761, [538]=762, [539]=763, [540]=764,
	[541]=765, [542]=766, [543]=767, [544]=768, [545]=769}

local function param_gauge(arg, parameter, input, output)
	local g          = CreateGauge("parameter")
	g.arg_number     = REMAP[arg] or arg
	g.parameter_name = parameter
	g.input          = copy(input)
	g.output         = copy(output)
	return g
end

local ID = {0, 1}   -- identity mapping for values already scaled to 0..1

-- cockpit canopy follows the external model's canopy (arg 38), as in the F-15EX mod
CanopyPos							= CreateGauge("external_arg")
CanopyPos.external_arg				= 38
CanopyPos.arg_number				= 181
CanopyPos.input						= {0.0, 1.0}
CanopyPos.output					= {0.0, 1.0}

if USE_F15C_COCKPIT then
-------------------------------------------------------------------------------
-- F-15C COCKPIT
-- Arg numbers were read from the model; scale calibrations come from the
-- instrument face textures. If a needle turns the wrong way, flip the sign of
-- its output table (e.g. {-1, 1} -> {1, -1}).
-------------------------------------------------------------------------------

	------------------------------------------------------------ flight group
	-- Airspeed indicator (KNOTS x100)
	param_gauge(8,   "F117_IAS_KTS",
		{0, 50,    100,  150,  200,  300,  400,  500,  600,  700,  800,  900,  1000},
		{0, 0.065, 0.15, 0.23, 0.30, 0.45, 0.59, 0.68, 0.76, 0.85, 0.90, 0.95, 1.0})

	-- Angle of attack indicator (0..~42 units, 1 unit = 1 deg AoA)
	param_gauge(7,   "F117_AOA_UNITS", {0, 42.5}, {0, 1})

	-- Accelerometer (-5..+10 G)
	param_gauge(6,   "F117_G", {-5, 10}, {-0.5, 1})

	-- Vertical velocity indicator (non-linear face, +-6000 ft/min)
	param_gauge(24,  "F117_VVI_FPM",
		{-6000, -4000,  -2000,  -1000,  0, 1000,  2000,  4000,  6000},
		{-1,    -0.744, -0.506, -0.294, 0, 0.294, 0.506, 0.744, 1})

	-- ADI
	param_gauge(81,  "F117_PITCH_DEG", {-90, 90},   {-1, 1})	-- attitude sphere pitch
	param_gauge(30,  "F117_ROLL_DEG",  {-180, 180}, {-1, 1})	-- attitude sphere roll
	param_gauge(148, "F117_ROLL_DEG",  {-180, 180}, {-1, 1})	-- bank pointer
	param_gauge(31,  "F117_SLIP",      {-1, 1},     {-1, 1})	-- slip ball
	param_gauge(25,  "F117_TURN",      {-1, 1},     {-1, 1})	-- turn needle

	-- HSI compass card + standby compass (both on arg 32)
	-- Mirrored: with {0,1} the card showed east when flying west (tested in-game).
	param_gauge(32,  "F117_HDG_DEG", {0, 360}, {1, 0})

	-- Barometric altimeter: pointer + 10k/1k/100/10 ft counter drums
	param_gauge(10,  "F117_ALT_PTR",  ID, ID)
	param_gauge(11,  "F117_ALT_D10K", ID, ID)
	param_gauge(520, "F117_ALT_D1K",  ID, ID)
	param_gauge(521, "F117_ALT_D100", ID, ID)
	param_gauge(9,   "F117_ALT_D10",  ID, ID)

	-- Standby airspeed indicator
	param_gauge(522, "F117_IAS_KTS",
		{0, 60,    100,  150,  200,  300,   400,   500,  600,   700,   800},
		{0, 0.042, 0.25, 0.44, 0.59, 0.667, 0.756, 0.79, 0.833, 0.883, 0.936})

	-- Standby altimeter: pointer + drums
	param_gauge(523, "F117_ALT_PTR",      ID, ID)
	param_gauge(524, "F117_STBY_ALT_1K",  ID, ID)
	param_gauge(539, "F117_STBY_ALT_10K", ID, ID)

	-- Clock
	param_gauge(19,  "F117_CLOCK_H", {0, 12}, {0, 1})
	param_gauge(18,  "F117_CLOCK_M", {0, 60}, {0, 1})

	------------------------------------------------------------ engine group
	-- RPM (percent) pointers + counters
	param_gauge(16,  "F117_RPM_L", {0, 110}, {0, 0.977})
	param_gauge(17,  "F117_RPM_R", {0, 110}, {0, 0.977})
	param_gauge(525, "F117_RPM_L_D100", ID, ID)
	param_gauge(526, "F117_RPM_L_D10",  ID, ID)
	param_gauge(527, "F117_RPM_L_D1",   ID, ID)
	param_gauge(528, "F117_RPM_R_D100", ID, ID)
	param_gauge(529, "F117_RPM_R_D10",  ID, ID)
	param_gauge(530, "F117_RPM_R_D1",   ID, ID)

	-- FTIT (deg C) pointers + counters
	param_gauge(12,  "F117_FTIT_L", {0, 200, 1400}, {0, 0, 0.92})
	param_gauge(14,  "F117_FTIT_R", {0, 200, 1400}, {0, 0, 0.92})
	param_gauge(540, "F117_FTIT_L_D1000", ID, ID)
	param_gauge(541, "F117_FTIT_L_D100",  ID, ID)
	param_gauge(542, "F117_FTIT_L_D10",   ID, ID)
	param_gauge(543, "F117_FTIT_R_D1000", ID, ID)
	param_gauge(544, "F117_FTIT_R_D100",  ID, ID)
	param_gauge(545, "F117_FTIT_R_D10",   ID, ID)

	-- Fuel flow (pph) pointers + counters
	param_gauge(531, "F117_FF_L", {0, 100000}, {0, 0.953})
	param_gauge(532, "F117_FF_R", {0, 100000}, {0, 0.953})
	param_gauge(533, "F117_FF_L_D10K", ID, ID)
	param_gauge(534, "F117_FF_L_D1K",  ID, ID)
	param_gauge(535, "F117_FF_L_D100", ID, ID)
	param_gauge(536, "F117_FF_R_D10K", ID, ID)
	param_gauge(537, "F117_FF_R_D1K",  ID, ID)
	param_gauge(538, "F117_FF_R_D100", ID, ID)

	-- Nozzle position (percent)
	param_gauge(107, "F117_NOZ_L", {0, 100}, {0, 0.94})
	param_gauge(108, "F117_NOZ_R", {0, 100}, {0, 0.94})

	-- Hydraulic pressure (PC1 / PC2 / UTIL, psi) and oil pressure (L / R, psi)
	param_gauge(109, "F117_HYD_PC1", {0, 4000}, {0, 1})
	param_gauge(110, "F117_HYD_PC2", {0, 4000}, {0, 1})
	param_gauge(111, "F117_HYD_UTL", {0, 4000}, {0, 1})
	param_gauge(112, "F117_OIL_L",   {0, 100},  {0, 1})
	param_gauge(113, "F117_OIL_R",   {0, 100},  {0, 1})

	-------------------------------------------------------------- fuel group
	-- Internal fuel pointer (full scale ~13,455 lb)
	param_gauge(22,  "F117_FUEL_INT_LBS", {0, 13455}, {0, 1})
	-- TOTAL / LEFT / RIGHT counters
	param_gauge(260, "F117_FUEL_TOT_D10K", ID, ID)
	param_gauge(261, "F117_FUEL_TOT_D1K",  ID, ID)
	param_gauge(262, "F117_FUEL_TOT_D100", ID, ID)
	param_gauge(263, "F117_FUEL_L_D1K",    ID, ID)
	param_gauge(264, "F117_FUEL_L_D100",   ID, ID)
	param_gauge(265, "F117_FUEL_R_D1K",    ID, ID)
	param_gauge(266, "F117_FUEL_R_D100",   ID, ID)

	------------------------------------------------- caution / indicator lamps
	param_gauge(207, "F117_LT_L_GEN",    ID, ID)	-- L GEN OUT
	param_gauge(219, "F117_LT_R_GEN",    ID, ID)	-- R GEN OUT
	param_gauge(220, "F117_LT_OIL",      ID, ID)	-- OIL PRESS
	param_gauge(212, "F117_LT_FUEL_LOW", ID, ID)	-- FUEL LOW
	param_gauge(225, "F117_LT_BINGO",    ID, ID)	-- BINGO FUEL

	-- Landing gear down lights
	param_gauge(39,  "F117_GEAR_N", ID, ID)
	param_gauge(40,  "F117_GEAR_L", ID, ID)
	param_gauge(41,  "F117_GEAR_R", ID, ID)
	-- FLAP lamps (model args 42/43 -> 935/936): lit only while the flaps are down
	param_gauge(935, "F117_FLAP_LAMP", ID, ID)
	param_gauge(936, "F117_FLAP_LAMP", ID, ID)
	-- Landing gear handle. Cockpit model arg 83 was renumbered to 770 because the
	-- sim wrote 83 from two places (handle flickered); ext_sys.lua drives it now.
	param_gauge(770, "F117_GEAR_LEVER", {0, 1}, {0, 1})

	-- UHF radio panel (RADIO/radio.lua). Model args 334-339 / 348-355 were moved
	-- to 870-885 so nothing else drives them (Backup/Cockpit_F-117A.EDM.before_radio).
	param_gauge(870, "F117_UHF_KNOB_CHAN", ID, ID)
	param_gauge(871, "F117_UHF_KNOB_F1",   ID, ID)
	param_gauge(872, "F117_UHF_KNOB_F2",   ID, ID)
	param_gauge(873, "F117_UHF_KNOB_F3",   ID, ID)
	param_gauge(874, "F117_UHF_KNOB_VOL",  ID, ID)
	param_gauge(875, "F117_UHF_KNOB_MODE", ID, ID)
	param_gauge(878, "F117_UHF_CD1", ID, ID)     -- channel drums: tens, units
	param_gauge(879, "F117_UHF_CD2", ID, ID)
	for i = 1, 6 do                              -- frequency drums, left to right
		param_gauge(879 + i, "F117_UHF_FD" .. i, ID, ID)
	end
	-- CAS panel ALT HOLD / ATT HOLD switches (model args 421/422 -> 896/897,
	-- Backup/Cockpit_F-117A.EDM.before_cas_switches), driven by AUTOPILOT/autopilot.lua.
	-- The model swings each switch from -1 to +1. If ON / OFF look swapped, swap
	-- the two numbers in CAS_SW (OFF, ON).
	local CAS_SW = {-1, 1}
	param_gauge(896, "F117_AP_ALT_SW", {0, 1}, CAS_SW)
	param_gauge(897, "F117_AP_ATT_SW", {0, 1}, CAS_SW)
	-- (fire-extinguisher DISCHARGE switch: model arg 325 -> 898, not driven - stays at OFF)

	-- Engine panel (SYSTEM/ext_sys.lua; model args 369/498/499 -> 864/862/863,
	-- Backup/Cockpit_F-117A.EDM.before_engine_panel / .before_ext_pwr).
	-- (GEN switches, 364/365 -> 860/861, are not driven.)
	-- EXT PWR: the model swings -1 / 0 / +1 = OFF (aft) / NORM / RESET (forward),
	-- worked out from the model's geometry. EXT_PWR = {OFF, NORM}.
	local EXT_PWR = {-1, 0}
	param_gauge(864, "F117_EXT_PWR_SW", {0, 1}, EXT_PWR)

	-- MASTER ARM (model arg 124 -> 865): 0 = SAFE (lever down), 1 = ARM (lever up),
	-- from the model's geometry. Drives the laser ranger (SYSTEM/ext_sys.lua).
	param_gauge(865, "F117_MASTER_ARM_SW", {0, 1}, {0, 1})
	-- OFF/NIGHT/DAY knob (model arg 321 -> 866): 0 = OFF, 0.1 = NIGHT, 0.2 = DAY.
	-- No function since 2026-11-18 (held at OFF); the ELINT pod moved to PODS below.
	param_gauge(866, "F117_DAY_NIGHT_SW", {0, 1}, {0, 0.2})
	-- EW panel PODS / ICS switches (model args 437 -> 948, 436 -> 947;
	-- Backup/Cockpit_F-117A.EDM.before_ew_switches): -1 = STBY (aft), 0 = AUTO,
	-- +1 = forward (ON / MAN), same geometry as the LDG/TAXI switch.
	-- PODS = ELINT pod, ICS = Fantasmagoria pod (SYSTEM/ext_sys.lua); 0 = STBY, 1 = on.
	param_gauge(948, "F117_PODS_SW", {0, 1}, {-1, 1})
	param_gauge(947, "F117_ICS_SW",  {0, 1}, {-1, 1})
	-- DUMP/NORM switch (model arg 432 -> 949; Backup/Cockpit_F-117A.EDM.before_salvo_switch):
	-- ripple amount, spring-loaded: -1 = NORM (aft) = less, 0 = centre (rest),
	-- +1 = DUMP (forward) = more (SYSTEM/ext_sys.lua)
	param_gauge(949, "F117_RIPPLE_SW", {-1, 1}, {-1, 1})

	-- EXT LT panel knobs (model args 484 -> 867 POSITION, 485 -> 868 FORMATION;
	-- Backup/Cockpit_F-117A.EDM.before_ext_lights). Values are the knob positions:
	-- 0 = OFF, 0.1-0.5 = 1-5, 0.6 = BRT (0.7 = FLASH on POSITION). ext_sys.lua
	-- sets them directly.
	param_gauge(867, "F117_EXT_LT_POS",  ID, ID)
	param_gauge(868, "F117_EXT_LT_FORM", ID, ID)
	-- ANTI-COLLISION switch (model arg 451 -> 869; Backup/Cockpit_F-117A.EDM.before_anticol):
	-- -1 = OFF (aft), +1 = ON (forward), from the model's geometry
	param_gauge(869, "F117_ANTICOL_SW", {0, 1}, {-1, 1})
	-- LDG/TAXI LIGHT switch (model arg 428 -> 888; Backup/Cockpit_F-117A.EDM.before_taxi_switch):
	-- -1 = TAXI (aft), 0 = OFF, +1 = LDG (forward), from the model's geometry
	param_gauge(888, "F117_TAXI_LDG_SW", {-1, 1}, {-1, 1})	-- AUX INST knob (model arg 477 -> 886; Backup/Cockpit_F-117A.EDM.before_aux_inst):
	-- no function, held at 0 = OFF (SYSTEM/ext_sys.lua).
	param_gauge(886, "F117_AUX_INST_KNOB", ID, ID)
	-- A/G, ADI, VI push buttons pressed in (model args 505/506/507 -> 930/931/932;
	-- Backup/Cockpit_F-117A.EDM.before_mode_button_anim), driven by SYSTEM/ext_sys.lua
	param_gauge(930, "F117_BTN_AG",  ID, ID)
	param_gauge(931, "F117_BTN_ADI", ID, ID)
	param_gauge(932, "F117_BTN_VI",  ID, ID)
	-- HUD SYMBOL brightness knob (model arg 340 -> 933; Backup/Cockpit_F-117A.EDM.before_hud_brt_knob):
	-- 0 = OFF (fully counter-clockwise) .. 1 = full brightness, driven by SYSTEM/ext_sys.lua
	param_gauge(933, "F117_HUD_BRT_KNOB", ID, ID)
	-- STBY RTCL knob = HUD colour (model arg 341 -> 934; Backup/Cockpit_F-117A.EDM.before_hud_color_knob)
	param_gauge(934, "F117_HUD_COLOR_KNOB", ID, ID)
	-- ENG MASTER: 0 = off, guard down; 0.4 guard up; 0.6 switch on; 1 = on, guard down
	param_gauge(862, "F117_ENG_MASTER_L", ID, ID)
	param_gauge(863, "F117_ENG_MASTER_R", ID, ID)

	-- read by SRS (SRS/autoload.lua); not in the cockpit model
	param_gauge(890, "F117_UHF_SRS_ON",    ID, ID)
	param_gauge(891, "F117_UHF_SRS_MHZ",   ID, ID)
	param_gauge(892, "F117_UHF_SRS_KHZ",   ID, ID)
	param_gauge(893, "F117_UHF_SRS_GUARD", ID, ID)
	param_gauge(894, "F117_UHF_SRS_VOL",   ID, ID)
	param_gauge(895, "F117_UHF_SRS_CHAN",  ID, ID)

	-- Instrument / panel backlighting (Cockpit Illumination, RShift+L / AUX INST knob).
	-- The model's backlight materials were on arg 180, which DCS's own cockpit
	-- illumination also writes (it honours power, ours did not -> bright flicker
	-- with power off). Moved to private arg 887 (Backup/Cockpit_F-117A.EDM.before_backlight).
	param_gauge(887, "F117_PANEL_LIGHTS", ID, ID)
	-- Instrument backlight split off from the consoles: the two instrument-face
	-- materials (ILLUMINATION_TX1_G / TX2_G) moved 887 -> 938; 887 is now consoles only
	-- (Backup/Cockpit_F-117A.EDM.before_caution_lighting).
	param_gauge(938, "F117_INST_LIGHTS", ID, ID)
	-- F-117 cockpit model (2026-11-22, Tools/cockpit_build/build_lighting.py): 938 = gauge marking glow,
	-- 887 = panel lettering glow, 839 = the three flood lights (all 0 .. 1)
	param_gauge(839, "F117_FLOOD_LIGHTS", ID, ID)
	-- Interior lights knobs (model args 478 / 475 / 476 / 481 -> 939 / 940 / 941 / 942):
	-- FLT INST, L CONSOLE, R CONSOLE, STORM FLOOD. 0 = OFF .. 1 = BRT.
	param_gauge(939, "F117_LT_KNOB_INST",    ID, ID)
	param_gauge(940, "F117_LT_KNOB_CONSOLE", ID, ID)
	param_gauge(941, "F117_LT_KNOB_CONSOLE", ID, ID)
	param_gauge(942, "F117_LT_KNOB_FLOOD",   ID, ID)
	-- Controls left of the MFD screen (model args 326 / 343 / 344 -> 943 / 944 / 945;
	-- Backup/Cockpit_F-117A.EDM.before_vsd_controls), driven by STORES/stores.lua:
	-- CONT MAN/AUTO switch = next page, upper knob = page, lower BRT knob = brightness
	param_gauge(943, "F117_VSD_PAGE_SW",   ID, ID)
	param_gauge(944, "F117_VSD_PAGE_KNOB", ID, ID)
	param_gauge(945, "F117_VSD_BRT_KNOB",  ID, ID)
	-- Outer ring of the upper knob = MAP range. The ring was static geometry; it now hangs on the
	-- former EXT LT FORMATION knob node (unused, now fixed), moved to the knob's pivot, arg 946
	-- (Backup/Cockpit_F-117A.EDM.before_range_ring; scratchpad ring_knob.py). One eighth turn per step.
	param_gauge(946, "F117_VSD_RANGE_KNOB", ID, ID)
	-- Caution / warning lamps (materials): model args 242-257 -> 800-815 (lamps 1-16),
	-- 117 -> 816 (lamp 17), 126 -> 817 (lamp 18), 127 -> 818 (lamp 19).
	-- SYSTEM/ext_sys.lua decides which lamp shows what (CAUTION_LAMPS there).
	for i = 1, 19 do
		param_gauge(799 + i, "F117_LAMP_" .. i, ID, ID)
	end

	---------------------------------------------------------------- controls
	-- throttles: -0.1 = OFF detent, 0 = idle, 1 = MAX (SYSTEM/ext_sys.lua)
	param_gauge(104, "F117_THR_L", {-0.1, 1}, {-0.1, 1})	-- left throttle
	param_gauge(105, "F117_THR_R", {-0.1, 1}, {-0.1, 1})	-- right throttle
	-- confirmed in-game 2026-11-09: in this cockpit model 71 = fore/aft, 74 = left/right
	param_gauge(71,  "F117_STICK_PITCH", {-1, 1}, {-1, 1})	-- stick pitch (fore/aft)
	param_gauge(74,  "F117_STICK_ROLL",  {-1, 1}, {-1, 1})	-- stick roll (left/right)
	param_gauge(500, "F117_RUDDER",      {-1, 1}, {-1, 1})	-- rudder pedals

else
-------------------------------------------------------------------------------
-- F-117 COCKPIT (Cockpit_F-117A.EDM built 2026-11-19 from the F-117 OBJ in Blender;
-- build scripts and notes: memory "f117-new-cockpit"). Dial scales are baked into the
-- model's keyframes, so every gauge here is a plain linear value -> arg mapping:
-- arg = value / full-scale. Parameters come from SYSTEM/ext_sys.lua.
-------------------------------------------------------------------------------
	local function lin(arg, parameter, lo, hi, olo, ohi)
		local g          = CreateGauge("parameter")
		g.arg_number     = arg
		g.parameter_name = parameter
		g.input          = {lo, hi}
		g.output         = {olo or 0, ohi or 1}
		return g
	end
	------------------------------------------------------------ flight group
	lin(700, "F117_IAS_KTS",   0, 1000)                 -- airspeed (knots)
	lin(701, "F117_AOA_UNITS", -45, 45, -1, 1)          -- angle of attack (deg)
	lin(702, "F117_VVI_FPM",   -6000, 6000, -1, 1)      -- vertical velocity (ft/min)
	lin(703, "F117_G",         -10, 10, -1, 1)          -- accelerometer
	lin(704, "F117_G_MAX",     -10, 10, -1, 1)          --   max G hand
	lin(705, "F117_G_MIN",     -10, 10, -1, 1)          --   min G hand
	lin(706, "F117_BETA_DEG",  -20, 20, -1, 1)          -- BETA (sideslip) above the HUD
	lin(707, "F117_ROLL_DEG",  -180, 180, -1, 1)        -- ADI sphere roll
	lin(708, "F117_PITCH_DEG", -90, 90, -1, 1)          -- ADI sphere pitch
	lin(709, "F117_ROLL_DEG",  -180, 180, -1, 1)        -- standby attitude roll
	lin(710, "F117_PITCH_DEG", -90, 90, -1, 1)          -- standby attitude pitch drum
	lin(711, "F117_SLIP",      -1, 1, -1, 1)            -- standby attitude slip ball
	lin(712, "F117_SLIP",      -1, 1, -1, 1)            -- turn coordinator ball
	lin(713, "F117_TURN",      -1, 1, -1, 1)            -- turn needle
	lin(714, "F117_HDG_DEG",   0, 360)                  -- HSI compass card
	lin(715, "F117_ALT_PTR",   0, 1)                    -- altimeter pointer (1000 ft / turn)
	lin(716, "F117_ALT_D10K",  0, 1)                    -- altimeter drums 10,000 / 1,000 / 100 ft
	lin(717, "F117_ALT_D1K",   0, 1)
	lin(718, "F117_ALT_D100",  0, 1)
	lin(719, "F117_RALT_FT",   0, 5000)                 -- radar altimeter (ft)
	lin(720, "F117_CLOCK_H",   0, 12)                   -- clock
	lin(721, "F117_CLOCK_M",   0, 60)
	lin(722, "F117_CLOCK_S",   0, 60)
	lin(723, "F117_CABIN_KFT", 0, 50)                   -- cabin pressure altitude (x1000 ft)
	lin(724, "F117_LOX_L",     0, 5)                    -- liquid oxygen (litres)
	lin(726, "F117_HYD_PC1",   0, 4000)                 -- HYD SYS 1 (psi)
	lin(727, "F117_HYD_PC2",   0, 4000)                 -- HYD SYS 2
	------------------------------------------------------------ engine monitor (drum counters)
	-- arg 0..1 = digit 0..9.99; DG1 = units drum
	local function digits(arg0, prefix, n)
		for k = 1, n do lin(arg0 + k - 1, prefix .. k, 0, 1) end
	end
	digits(730, "F117_RPM_L_DG", 3)                     -- CORE RPM %
	digits(733, "F117_RPM_R_DG", 3)
	digits(736, "F117_FAN_L_DG", 3)                     -- FAN RPM %
	digits(739, "F117_FAN_R_DG", 3)
	digits(742, "F117_EGT_L_DG", 3)                     -- EGT deg C
	digits(745, "F117_EGT_R_DG", 3)
	digits(748, "F117_FF_L_DG", 5)                      -- fuel flow PPH
	digits(753, "F117_FF_R_DG", 5)
	------------------------------------------------------------ fuel quantity
	lin(758, "F117_FUEL_INT_LBS", 0, 25000)             -- pointer (x1000 lb scale 0-25)
	digits(759, "F117_FUEL_TOT_DG", 5)                  -- TOTAL LBS
	digits(764, "F117_FUEL_L_DG", 4)                    -- L
	digits(768, "F117_FUEL_R_DG", 4)                    -- R
	------------------------------------------------------------ lamps, controls
	lin(772, "F117_GEAR_DOWN_ALL", 0, 1)                -- LANDING GEAR LEFT/NOSE/RIGHT lamp (shown >= 0.9)
	lin(779, "F117_ELEC_POWER", 0, 1)                   -- ADI OFF flag (shown below 0.5)
	-- stick (also moves the stick click spots). Model: 774 = fore/aft (pitch), 775 = left/right (roll).
	-- In-game (2026-11-19) PITCH on 774 moved the stick sideways, so the values are crossed: ROLL -> 774, PITCH -> 775.
	-- If a direction is reversed, flip that line's last two numbers to 1, -1.
	lin(774, "F117_STICK_ROLL",  -1, 1, -1, 1)
	lin(775, "F117_STICK_PITCH", -1, 1, -1, 1)
	lin(776, "F117_THR_L", -0.1, 1, -0.1, 1)            -- throttles (-0.1 OFF, 0 idle, 1 MAX)
	lin(777, "F117_THR_R", -0.1, 1, -0.1, 1)
	lin(778, "F117_GEAR_LEVER", 0, 1)                   -- gear handle: 0 = down, 1 = up
	-- rudder pedals (rudder bar yaws +-15 deg). If they move the wrong way, change to -1, 1, 1, -1.
	lin(824, "F117_RUDDER", -1, 1, -1, 1)
	------------------------------------------------------------ moving switches / knobs (args 800-822,
	-- cut out of the cockpit shell by Tools/cockpit_build/build_switches.py)
	lin(800, "F117_EXT_PWR_SW",    0, 1)                -- BATTERY
	lin(801, "F117_ENG_MASTER_L",  0, 1)                -- L START
	lin(802, "F117_ENG_MASTER_R",  0, 1)                -- R START
	lin(803, "F117_MASTER_ARM_SW", 0, 1)                -- MASTER ARM
	lin(804, "F117_ANTICOL_SW",    0, 1)                -- ALL EXT lights (formation + anti-collision)
	lin(1192, "F117_NAV_LT_SW",    0, 1)                -- NAV LTS switch (navigation lights)
	-- TACAN panel (SYSTEM/ext_sys.lua BX.TCN; Tools/cockpit_build/build_tacan.py): function / channel knobs,
	-- X/Y drum, TEST lamp; the channel drums are digit quads shown by VISIBLE keys on 1201-1203 (digit / 10)
	lin(1195, "F117_TCN_FUNC_KNOB", 0, 1)
	lin(1196, "F117_TCN_TENS_KNOB", 0, 1)
	lin(1197, "F117_TCN_ONES_KNOB", 0, 1)
	lin(1198, "F117_TCN_VOL_KNOB",  0, 1)
	lin(1199, "F117_TCN_TEST_LAMP", 0, 1)
	lin(1200, "F117_TCN_XY_DRUM",   0, 1)
	lin(1201, "F117_TCN_DG1",       0, 1)
	lin(1202, "F117_TCN_DG2",       0, 1)
	lin(1203, "F117_TCN_DG3",       0, 1)
	-- ILS panel (SYSTEM/ext_sys.lua BX.ILS; Tools/cockpit_build/build_ils.py): PWR / VOL knobs, five frequency wheels
	lin(1204, "F117_ILS_PWR_KNOB", 0, 1)
	lin(1205, "F117_ILS_VOL_KNOB", 0, 1)
	-- CDU NAV knob (ext_sys.lua BX.CDU): 10 positions OFF STBY GND STD HDG AIR AUTO MAN DR AUX 1 AUX 2 = 0, 1/9 .. 1.
	-- Was arg 1215 and did not move in DCS (2026-11-23); remapped to 1134 (next to the mode panel lamps 1120-1133,
	-- which do work). Backup: Mod tools/F-117A/Backup/Cockpit_F-117A.EDM.before_cdu_knob_1134
	lin(1134, "F117_SP_KNOB", 0, 1)
	-- CDU keypad caps (Tools/cockpit_build/build_cdu_keys.py): key k on arg 845+k (k 0-6; 780-786 belong to the
	-- Clickable panel's stick / throttle gauges) / 780+k (k 7-19) / 841+k-20 (k 20-23); 1 = pushed in
	-- (SYSTEM/ext_sys.lua BX.CDU.kt)
	for k = 0, 23 do
		lin((k < 7) and (845 + k) or ((k < 20) and (780 + k) or (841 + k - 20)), "F117_CDU_KEY_" .. k, 0, 1)
	end
	lin(1210, "F117_ILS_DG1", 0, 1)
	lin(1211, "F117_ILS_DG2", 0, 1)
	lin(1212, "F117_ILS_DG3", 0, 1)
	lin(1213, "F117_ILS_DG4", 0, 1)
	lin(1214, "F117_ILS_DG5", 0, 1)
	lin(805, "F117_TAXI_LDG_SW",  -1, 1, -1, 1)         -- LDG LT: TAXI / OFF / LDG
	-- IRADS FLIR / DLIR knobs OFF / STBY / IR / IR-LSR = 0, 1/3, 2/3, 1 and the bottom status lamp of the three
	-- boxes beside each (red / yellow / green; SYSTEM/ext_sys.lua BX.IRADS, Tools/cockpit_build/build_irads.py)
	lin(806, "F117_DLIR_KNOB",     0, 1)                -- DLIR knob (Fantasmagoria pod)
	lin(810, "F117_FLIR_KNOB",     0, 1)                -- FLIR knob (built-in TV pod)
	lin(1260, "F117_FLIR_LAMP_R",  0, 1)
	lin(1261, "F117_FLIR_LAMP_Y",  0, 1)
	lin(1262, "F117_FLIR_LAMP_G",  0, 1)
	lin(1266, "F117_BAY_LAMP_L",   0, 1)                -- DOOR TRAP squares: green while the left / right bomb bay door is open
	lin(1267, "F117_BAY_LAMP_R",   0, 1)
	lin(1268, "F117_BAY_KNOB",     0, 1)                -- BAY DOOR knob: L OPEN / AUTO-CLOSE / R OPEN = 0 / 0.5 / 1
	-- TRIM panel (left console; Clickable/.../SYSTEMS/clickable.lua): BACK UP toggle 0 NORMAL / 1 BACK UP (= trim reset),
	-- YAW toggle and pitch / roll switch: param -1 rest / -0.5 one way / +1 other way (nothing at 0 - DCS slid the
	-- drawn switch to the far end at gauge output 0). Pitch +1 = forward (DN), roll +1 = right.
	lin(1269, "F117_TRIM_BK",      0, 1)
	lin(1277, "F117_TRIM_YAW",    -1, 1, -1, 1)   -- YAW toggle (arg moved off 1270): param -1 rest / -0.5 L / +1 R (nothing at 0)
	lin(1271, "F117_TRIM_P",      -1, 1, -1, 1)
	lin(1272, "F117_TRIM_R",      -1, 1, -1, 1)
	lin(1263, "F117_DLIR_LAMP_R",  0, 1)
	lin(1264, "F117_DLIR_LAMP_Y",  0, 1)
	lin(1265, "F117_DLIR_LAMP_G",  0, 1)
	lin(807, "F117_CANOPY_SW",     0, 1)                -- CANOPY switch (follows the canopy)
	lin(808, "F117_FLAP_SW",       0, 1)                -- FLIGHT CONTROLS switch (follows the flaps)
	lin(811, "F117_AR_DOOR",       0, 1)                -- A/R knob (refuelling door)
	-- DCU-20/A37 knob (arg 812): no function (2026-11-30), not driven, stays at its rest pose
	lin(813, "F117_HUD_BRT_KNOB",  0, 1)                -- HUD RTCL/SYM brightness
	lin(814, "F117_HUD_COLOR_KNOB", 0, 1)               -- HUD SYM (colour)
	lin(815, "F117_UHF_KNOB_CHAN", 0, 1)                -- UHF knobs
	lin(816, "F117_UHF_KNOB_F1",   0, 1)                -- tens knob
	lin(833, "F117_UHF_KNOB_HUND", 0, 1)                -- hundreds knob
	lin(834, "F117_UHF_KNOB_TNTH", 0, 1)                -- tenths knob (818 = hundredths knob)
	lin(836, "F117_PARK_BRAKE_SW", 0, 1)                -- PARK BRAKE: OFF (down) / ON (up)
	lin(835, "F117_POD_CENTER_SW", 0, 1)                -- TV pod return-to-centre toggle above the centre screen (sprung)
	lin(837, "F117_KY_MODE",       0, 1)                -- KY-58 MODE knob: P (RWR/SPO off) / C (on)
	lin(838, "F117_KY_VOL",        0, 1)                -- KY-58 VOLUME knob (RWR/SPO sound volume)
	lin(817, "F117_UHF_KNOB_F2",   0, 1)
	lin(818, "F117_UHF_KNOB_F3",   0, 1)
	lin(819, "F117_UHF_KNOB_VOL",  0, 1)
	lin(820, "F117_UHF_KNOB_MODE", 0, 1)
	lin(821, "F117_LT_KNOB_INST",    0, 1)              -- COCKPIT LTS INST knob (OFF 7:30 .. BRT 4:30)
	lin(840, "F117_LT_KNOB_CONSOLE", 0, 1)              -- COCKPIT LTS CONSOLE knob
	lin(822, "F117_LT_KNOB_FLOOD",   0, 1)              -- COCKPIT LTS FLOOD/STORM knob
	-- the lights themselves (Tools/cockpit_build/build_lighting.py; SYSTEM/ext_sys.lua BX.LT_MAX).
	-- Until 2026-11-22 these were only in the F-15C branch above, so the F-117 pit never lit up.
	lin(938, "F117_INST_LIGHTS",  0, 1)                 -- instrument backlight (gauge markings glow)
	lin(887, "F117_PANEL_LIGHTS", 0, 1)                 -- console / panel lettering glow
	lin(839, "F117_FLOOD_LIGHTS", 0, 1)                 -- three flood / storm lights
	-- UHF frequency / channel windows (RADIO/radio.lua; Tools/cockpit_build/build_uhf_digits.py):
	-- 100 MHz, 10 MHz, 1 MHz, 100 kHz, 10 kHz, 1 kHz, channel tens, channel units (0.1 per digit)
	for i = 1, 6 do lin(824 + i, "F117_UHF_DG" .. i, 0, 1) end
	lin(831, "F117_UHF_CHD1", 0, 1)
	lin(832, "F117_UHF_CHD2", 0, 1)
	-- mode-select panel under the HUD (Tools/cockpit_build/build_mode_panel.py; SYSTEM/ext_sys.lua BX.MP):
	-- push buttons 0-6 top row, 7-13 bottom row (1 = pushed in), legend lamps (lit >= 0.5)
	for i = 0, 13 do
		lin(1100 + i, "F117_MPB_" .. i, 0, 1)
		lin(1120 + i, "F117_LAMP_MP_" .. i, 0, 1)
	end
	-- MFD bezel push buttons OSB 1-20: left MFD args 1140-1159, right MFD 1160-1179
	-- (0 = out, 1 = pushed in; STORES/stores.lua)
	for n = 1, 20 do
		lin(1139 + n, "F117_OSB_L_" .. n, 0, 1)
		lin(1159 + n, "F117_OSB_R_" .. n, 0, 1)
	end
	-- APU switch (left console; 0 OFF, 1 ON) and the green APU READY lamp on the ENGINE DATA / EVENTS
	-- button (blinks while the APU spools up; SYSTEM/ext_sys.lua BX.APU, Tools/cockpit_build/build_apu_lamp.py)
	lin(1190, "F117_APU_SW",   0, 1)
	lin(1191, "F117_APU_LAMP", 0, 1)
	-- L / R GEN switches (0 OFF, 1 ON; SYSTEM/ext_sys.lua BX.GEN). Not animated in the cockpit model yet.
	lin(1206, "F117_GEN_L_SW", 0, 1)
	lin(1207, "F117_GEN_R_SW", 0, 1)
	-- EXT PWR switch (OFF / NORM; BX.GND, ground power only works at NORM)
	lin(1208, "F117_GND_PWR_SW", 0, 1)
	-- caution / advisory panel cells, right console: 4 columns x 10 rows, cell = 10 * column + row (ext_sys.lua)
	for i = 0, 39 do
		lin(1220 + i, "F117_CAUT_CELL_" .. i, 0, 1)
	end
	-- mode knob above each MFD: 0 OFF, 1 NITE, 2 AUTO, 3 DAY, 4 EO (left 1180, right 1181)
	lin(1180, "F117_MFD_MODE_L", 0, 4)
	lin(1181, "F117_MFD_MODE_R", 0, 4)
	-- read by SRS (SRS/autoload.lua); not in the cockpit model
	lin(890, "F117_UHF_SRS_ON",    0, 1)
	lin(891, "F117_UHF_SRS_MHZ",   0, 1)
	lin(892, "F117_UHF_SRS_KHZ",   0, 1)
	lin(893, "F117_UHF_SRS_GUARD", 0, 1)
	lin(894, "F117_UHF_SRS_VOL",   0, 1)
	lin(895, "F117_UHF_SRS_CHAN",  0, 1)
end

need_to_be_closed = false

--[[ available base_gauge controllers
 base_gauge_RadarAltitude, base_gauge_BarometricAltitude, base_gauge_AngleOfAttack,
 base_gauge_AngleOfSlide, base_gauge_VerticalVelocity, base_gauge_TrueAirSpeed,
 base_gauge_IndicatedAirSpeed, base_gauge_MachNumber, base_gauge_VerticalAcceleration,
 base_gauge_HorizontalAcceleration, base_gauge_LateralAcceleration, base_gauge_RateOfRoll,
 base_gauge_RateOfYaw, base_gauge_RateOfPitch, base_gauge_Roll, base_gauge_MagneticHeading,
 base_gauge_Pitch, base_gauge_Heading, base_gauge_EngineLeftFuelConsumption,
 base_gauge_EngineRightFuelConsumption, base_gauge_EngineLeftTemperatureBeforeTurbine,
 base_gauge_EngineRightTemperatureBeforeTurbine, base_gauge_EngineLeftRPM,
 base_gauge_EngineRightRPM, base_gauge_WOW_RightMainLandingGear,
 base_gauge_WOW_LeftMainLandingGear, base_gauge_WOW_NoseLandingGear,
 base_gauge_RightMainLandingGearDown, base_gauge_LeftMainLandingGearDown,
 base_gauge_NoseLandingGearDown, base_gauge_RightMainLandingGearUp,
 base_gauge_LeftMainLandingGearUp, base_gauge_NoseLandingGearUp,
 base_gauge_LandingGearHandlePos, base_gauge_StickRollPosition,
 base_gauge_StickPitchPosition, base_gauge_RudderPosition, base_gauge_ThrottleLeftPosition,
 base_gauge_ThrottleRightPosition, base_gauge_HelicopterCollective,
 base_gauge_HelicopterCorrection, base_gauge_CanopyPos, base_gauge_CanopyState,
 base_gauge_FlapsRetracted, base_gauge_SpeedBrakePos, base_gauge_FlapsPos,
 base_gauge_TotalFuelWeight
--]]
