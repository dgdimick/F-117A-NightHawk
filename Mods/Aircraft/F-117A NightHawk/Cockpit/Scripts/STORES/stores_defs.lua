-------------------------------------------------------------------------------
-- F-117A STORES page - shared by the cockpit (STORES/stores.lua, page.lua)
-- and the export bridge (Scripts/F-117A_RWR_Export.lua). Plain Lua only.
-------------------------------------------------------------------------------
STORES_MAX       = 4             -- stations handled (the F-117A has 2 bays)
STORES_EXP_BASE  = 11200         -- export -> cockpit command numbers:
--   STORES_EXP_BASE              = number of stations (also a heartbeat)
--   STORES_EXP_BASE + 1          = selected station (0 = none)
--   STORES_EXP_BASE + 10*i + 1   = station i weapon label number (STORES_LABELS)
--   STORES_EXP_BASE + 10*i + 2   = station i weapon count
STORES_TIMEOUT   = 1.5           -- s without export data -> "NO DATA"

-- F15.dll (F-15C flight model) internal fuel, used as 100 %
STORES_FUEL_FULL_KG = 6103

-- weapon labels: {CLSID, label}. Label number = position in this list.
STORES_LABELS = {
	{"F117_GBU31",                             "GBU-31"},
	{"F117_GBU31_BLU_109",                     "GBU-31P"},
	{"F117_GBU38",                             "GBU-38"},
	{"{GBU-38}",                               "GBU-38"},
	{"{EF0A9419-01D6-473B-99A3-BEBDB923B14D}", "GBU-27"},
	{"{51F9AAE5-964F-4D21-83FB-502E3BFE5F8A}", "GBU-10"},
	{"{DB769D48-67D7-42ED-A2BE-108D566C8B1E}", "GBU-12"},
	{"{0D33DDAE-524F-4A4E-B5B8-621754FE3ADE}", "GBU-16"},
	{"{AB8B8299-F1CC-4359-89B5-2172E0CF4A5A}", "MK-84"},
	{"",                                       "BOMB"},     -- any other bomb
	{"",                                       "STORE"},    -- anything else
	-- (added later - keep the entries above in place, their numbers are used below)
	{"{34759BBC-AF1E-4AEE-A581-498FF7A6EBCE}", "GBU-24"},
	{"{BCE4E030-38E9-423E-98ED-24BE3DA87C32}", "MK-82"},
	{"{CBU-87}",                               "CBU-87"},
	{"{5335D97A-35A5-4643-9D9B-026C75961E52}", "CBU-97"},
	{"",                                       "KH-29T"},   -- Kh-29T removed (slot kept: label numbers are positions)
	{"{B06DD79A-F21E-4EB9-BD9D-AB3844618C93}", "AGM-88C"},
	{"F117_MK82x4",                            "MK-82"},
	{"{0519A264-0AB6-11d6-9193-00A0249B6F00}", "FAN POD"},  -- L-081 Fantasmagoria pod (was STORE)
}

-- MFD pages: number -> name. Both side MFDs can show every page: F117_MFD_PAGE_L / _R
-- (F117_MFD_PAGE = the left MFD, kept for the mode knob and the page keybinds).
MFD_PAGES = {[0] = "STORES", "FUEL", "ENGINE", "FLIGHT", "NAV", "CAUTION", "MAP", "RWR", "HUD", "STEER", "GRND RADAR", "MENU"}
MFD_PAGE_COUNT = 12
MFD_PAGE_MENU  = 11               -- the list of all the other pages (bottom middle button)
MFD_PAGE_RADAR = 10               -- ground radar (2026-11-30; GR_* below)
MFD_PAGE_STEER = 9                -- steerpoints keyed in on the CDU keypad (SYSTEM/ext_sys.lua BX.CDU), 2026-11-23
MFD_DIRECT_PAGES = 6             -- pages 0-5 have their own select command (10992-10997)
MFD_PAGE_RWR = 7
MFD_PAGE_HUD = 8                  -- a copy of the green HUD (HUD/indicator/page.lua), 2026-11-23
MFD_INIT_PAGE = {L = 0, R = 7}   -- left MFD starts on STORES, right MFD on RWR

-- MFD bezel push buttons (OSB), 20 per MFD, numbered as on F-16 / F/A-18 MFDs:
-- 1-5 top left->right, 6-10 right top->bottom, 11-15 bottom right->left, 16-20 left bottom->top.
-- Click commands: left MFD OSB n = MFD_OSB_CMD.L + n - 1, right MFD = MFD_OSB_CMD.R + n - 1.
MFD_OSB_CMD = {L = 11440, R = 11460}
-- button centres in screen units (x right, y up; measured on the cockpit model,
-- Tools/cockpit_build/build_mfd_buttons.py). The glass reaches about +-1.35.
MFD_OSB_XY = {
	{-0.75, 1.61}, {-0.38, 1.61}, {-0.01, 1.61}, {0.36, 1.61}, {0.73, 1.61},
	{1.59, 0.77}, {1.59, 0.39}, {1.59, 0.02}, {1.59, -0.35}, {1.59, -0.72},
	{0.80, -1.56}, {0.40, -1.56}, {0.00, -1.56}, {-0.40, -1.56}, {-0.81, -1.56},
	{-1.59, -0.72}, {-1.59, -0.35}, {-1.59, 0.02}, {-1.59, 0.39}, {-1.59, 0.77},
}
-- on every page the only page button is the bottom middle one (13): MENU. The pilot goes MENU -> a page
-- (MFD_MENU_LIST) -> MENU. OSB -> page it selects and its label (boxed while that page shows).
MFD_MENU = {
	[13] = {page = MFD_PAGE_MENU, text = "MENU"},
}
-- the MENU page: OSB -> page it selects and its name, written beside that button
MFD_MENU_LIST = {
	[20] = {page = 0, text = "STORES"},
	[19] = {page = 1, text = "FUEL"},
	[18] = {page = 2, text = "ENGINE"},
	[17] = {page = 3, text = "FLIGHT"},
	[16] = {page = 4, text = "NAV"},
	[15] = {page = 9, text = "STEER"},      -- bottom left
	[6]  = {page = 6, text = "MAP"},
	[7]  = {page = 7, text = "RWR"},
	[8]  = {page = 10, text = "GRND RADAR"},
	[9]  = {page = 8, text = "HUD"},
	[10] = {page = 5, text = "CAUTION"},
}
-- labels shown only on one page: page -> {OSB -> label} (STORES/stores.lua acts on the press)
MFD_PAGE_OSB = {
	[6] = {[4] = "RNG-", [5] = "RNG+", [20] = "RWY", [19] = "RTE", [18] = "TCN",      -- MAP (MAP_OSB below)
	       [6] = "WP+", [7] = "WP-", [8] = "HOME", [9] = "MARK", [10] = "DCLT"},
	[3] = {[6] = "RST"},                          -- FLIGHT: reset the AoA / G peaks
	[2] = {[20] = "TRND", [19] = "TIME", [18] = "LOG", [17] = "CRZ", [16] = "STRT", [1] = "SYS",   -- ENGINE (ENG_OSB)
	       [6] = "RST", [7] = "BUG+", [8] = "BUG-", [9] = "BIG"},
	[1] = {[1] = "JKR-", [2] = "JKR+", [4] = "BNG-", [5] = "BNG+", [6] = "RST"},  -- FUEL: joker, bingo, reset USED
	[10] = {[4] = "RNG-", [5] = "RNG+", [6] = "MTI"},   -- ground radar: range, moving targets only
	-- STORES (right column): next weapon (sim command 101), ripple amount 1 <-> 2 (the DUMP/NORM
	-- switch's 11405 / 11406, SYSTEM/ext_sys.lua), ripple interval (next step, sim command 282)
	[0] = {[6] = "WPN", [7] = "QTY", [8] = "INT"},
}
-- bingo fuel (lb), set on the FUEL page, shared by both MFDs: parameter F117_BINGO_LB (STORES/stores.lua);
-- SYSTEM/ext_sys.lua raises BINGO FUEL (caution and lamp) below it
BINGO_INIT_LB, BINGO_STEP_LB = 3000, 500
-- joker: an earlier fuel mark, set the same way (same steps and limits); no caution, shown on the FUEL page
JOKER_INIT_LB = 5000
-- FUEL page bar (screen units, number of segments)
FUEL_BAR_Y0, FUEL_BAR_Y1, FUEL_BAR_SEGS = -0.95, 0.85, 40
-- ENGINE page (STORES/engine.lua): dial scales and limit marks (an alert flashes above the limit), engine state
-- thresholds (% RPM), minimum pressures (psi), left / right differences flagged as SPLIT. The limits are the
-- mod's own figures: tune them here.
-- ENGINE page buttons and views (2026-12-01; STORES/engine.lua, indicator/engine_page.lua). Labels:
-- MFD_PAGE_OSB[2]; button 10 shows the fuel units.
MFD_PAGE_ENG = 2
ENG_OSB = {[20] = "TRND", [19] = "TIME", [18] = "LOG", [17] = "CRZ", [16] = "STRT", [1] = "SYS",
           [6] = "RST", [7] = "BUG+", [8] = "BUG-", [9] = "BIG", [10] = "UNIT"}
ENG_VIEWS = {TRND = 1, TIME = 2, LOG = 3, CRZ = 4, STRT = 5, SYS = 6, BIG = 7}
ENG_BUG_MIN   = 50               -- lowest RPM bug (%); one step below it switches the bug off
ENG_LOG_ROWS  = 8                -- exceedances kept
ENG_TREND_S, ENG_TREND_N = 4, 75                 -- a sample every 4 s, 75 of them: five minutes
ENG_TREND_BOX = {x0 = -0.72, x1 = 1.04}
ENG_TREND_GRAPHS = {{key = "RPM", now = "RPM_", title = "RPM %", y0 = 0.22, y1 = 0.78, span = 20, step = 5},
                    {key = "TIT", now = "TIT_", title = "FTIT C", y0 = -0.78, y1 = -0.22, span = 200, step = 50}}
-- main view: two columns
ENG_PER_SIDE  = 1
ENG_SIDE_NAME = {L = "L", R = "R"}
ENG_COLUMNS   = {{x = -0.55, side = "L", name = "L"}, {x = 0.55, side = "R", name = "R"}}
ENG_LAYOUT    = {R = 0.26, NAME_Y = 1.00, GEN_Y = 1.03, GEN_X = {L = -0.90, R = 0.90}, RPM_Y = 0.65, TIT_Y = 0.07,
                 VAL_DY = 0.14, VAL_K = 1, PK_DY = 0.25, PK_K = 0.75, BOX_HW = 0.17}
ENG_HAS_APU    = true            -- STRT view: APU and generator steps (SYSTEM/ext_sys.lua gates the start on the APU)
ENG_START_CUES = {[1] = "APU SWITCH ON", [2] = "WAIT FOR THE APU", [3] = "ENG MASTER L ON", [4] = "ENG MASTER R ON",
                  [5] = "ENGINE STARTING", [6] = "L GEN SWITCH ON", [7] = "R GEN SWITCH ON", [8] = "APU SWITCH OFF",
                  [9] = "START COMPLETE"}
ENG_RPM_TOP, ENG_RPM_LIMIT = 110, 102
ENG_TIT_TOP, ENG_TIT_LIMIT = 1200, 950
ENG_IDLE_MIN, ENG_IDLE_MAX, ENG_MIL_RPM = 55, 70, 97
ENG_OIL_MIN, ENG_HYD_MIN = 10, 1500
ENG_SPLIT_RPM, ENG_SPLIT_TIT, ENG_SPLIT_FF = 5, 50, 200
ENG_HAS_AB = false                -- afterburner state from the model args 28 / 29
ENG_OIL_PARAM = {L = "F117_OIL_L", R = "F117_OIL_R"}
ENG_HYD_PARAM = {L = "F117_HYD_PC1", R = "F117_HYD_PC2"}
ENG_HYD3_PARAM = "F117_HYD_UTL"
ENG_HYD_LABEL = "HYD PC"
ENG_NOZ_PARAM = {L = "F117_NOZ_L", R = "F117_NOZ_R"}
ENG_GEN_PARAM = {L = "F117_CAUT_1", R = "F117_CAUT_2"}
-- FLIGHT page (STORES/flight.lua). Dial ranges and limit marks (the same limits as the cautions in SYSTEM):
FLT_AOA_LO, FLT_AOA_HI, FLT_AOA_LIMIT = -5, 30, 20
FLT_G_LO, FLT_G_HI, FLT_G_LIMIT, FLT_G_NEG_LIMIT = -4, 8, 6.0, -3.0
-- scales in screen units per degree / knot / foot / degree of heading, tape label steps and sizes
FLT_PITCH_SCALE = 0.016
FLT_HDG_SCALE, FLT_HDG_HALF = 0.012, 42
FLT_SPD_STEP, FLT_SPD_SCALE = 20, 0.012
FLT_ALT_STEP, FLT_ALT_SCALE = 200, 0.0012
FLT_TAPE_HALF, FLT_TAPE_GAP = 0.46, 0.115
FLT_VS_TOP, FLT_VS_HALF = 6000, 0.42             -- ft / min at the end of the bar, its half height
-- NAV page (STORES/nav.lua): destination data from the export bridge, approach display
NAV_DEST_BASE = 11380                -- export -> cockpit, 11380..11389
NAV_HAS_ILS   = true                -- ILS / TACAN: radio lines on the page, ILS approach needles
NAV_AIM_BACK  = 900                  -- m: the estimated glidepath meets the ground this far short of the runway centre
NAV_LOC_FS, NAV_GS_FS = 2.5, 0.7     -- degrees at full needle deflection: across, up / down
NAV_NAME_LEN  = 17                   -- airfield line: code, space, name
NAV_APP_HALF  = 0.40                 -- half size of the approach display (screen units)
-- NAV page buttons (2026-12-01; STORES/nav.lua). Labels show only in the modes where the button works
-- (STORES/indicator/nav_page.lua). NEXT / PREV: waypoint in ROUTE, airfield in RETURN / LANDING.
MFD_PAGE_NAV = 4
NAV_OSB = {[20] = "MODE", [19] = "INFO",
           [6] = "NEXT", [7] = "PREV", [8] = "RWY", [9] = "CRS+", [10] = "CRS-", [4] = "MIN-", [5] = "MIN+"}
NAV_CMD_MODE, NAV_CMD_NEXT, NAV_CMD_PREV = 105, 102, 1315      -- the sim's navigation mode / next / previous
NAV_CRS_STEP  = 5                    -- degrees per press
NAV_MIN_INIT, NAV_MIN_STEP, NAV_MIN_MAX = 200, 50, 1000      -- decision height, ft radar altitude (0 = off)
NAV_MIN_GROUND = 15                  -- ft: no MINIMUMS below this (on the runway)
-- approach speed shown = NAV_APP_KT * sqrt(weight / NAV_APP_REF_KG): this mod's own estimate, tune it here
NAV_APP_KT, NAV_APP_REF_KG, NAV_EMPTY_KG = 150, 14900, 13381
NAV_STORE_KG = {["GBU-31"] = 930, ["GBU-31P"] = 980, ["GBU-38"] = 250, ["GBU-27"] = 980, ["GBU-24"] = 1050,
                ["GBU-10"] = 930, ["GBU-12"] = 280, ["GBU-16"] = 500, ["MK-84"] = 900, ["MK-82"] = 240,
                ["CBU-87"] = 430, ["CBU-97"] = 420, ["AGM-88C"] = 360, ["FAN POD"] = 500}     -- kg each
NAV_STORE_KG_OTHER = 500
-- airfield details, export -> cockpit: NAV_INFO_BASE = 1 valid, 0 none (last); + 1 runway length (ft),
-- + 2 elevation (ft, -99999 unknown), + 3 / 4 tower VHF / UHF (kHz), + 5 TACAN channel, + 6 / 7 first ILS (kHz,
-- approach course), + 8 / 9 second ILS
NAV_INFO_BASE, NAV_INFO_N = 13300, 9
BINGO_MIN_LB, BINGO_MAX_LB   = 500, 13000
-- release presets on the STORES page: OSB -> ripple amount (F117_RIPPLE_QTY position) and release interval
-- (RIPPLE_INT_TEXT position), both set in one press (STORES/stores.lua MFDB.preset). n = the number published
-- in F117_STORES_PRESET while the settings match (the label is boxed), 0 = none.
STORES_PRESETS = {
	[20] = {n = 1, text = "SINGLE", qty = 0, int = 0},
	[19] = {n = 2, text = "PAIR", qty = 1, int = 0},
	[18] = {n = 3, text = "STICK", qty = 1, int = 2},
}
MFD_CMD_NEXT_WEAPON, MFD_CMD_RIPPLE_INT = 101, 282
MFD_CMD_RIPPLE_INT_DOWN = 308
-- release interval (the Su-25T avionics' release mode switch, Su-25T manual: SALVO = all at once,
-- then 0.1 / 0.2 / 0.3 / 0.4 s between weapons). The sim does not report it, so STORES/stores.lua
-- steps the switch down to SALVO at the start and counts every step (INT button, V / LShift+V).
-- (2026-11-22, user: only 0 / 0.1 / 0.2, and "0" instead of SALVO.) The avionics switch still has
-- 5 positions (RIPPLE_INT_SIM_MAX = 0.4); the page and the keys stop at RIPPLE_INT_MAX = 0.2.
RIPPLE_INT_TEXT = {[0] = "0", "0.1", "0.2"}
RIPPLE_INT_MAX  = 2
RIPPLE_INT_SIM_MAX = 4
MFD_CMD_RIPPLE_LESS, MFD_CMD_RIPPLE_MORE = 11405, 11406

-- controls above each MFD (STORES/stores.lua): BRT and CONT rockers, mode knob.
-- Commands: MFD_CTL_CMD[side] + 0 BRT up, 1 BRT down, 2 CONT up, 3 CONT down,
-- 4 knob clockwise, 5 knob anticlockwise.
MFD_CTL_CMD = {L = 11480, R = 11490}
-- mode knob, anticlockwise -> clockwise: OFF, NITE, AUTO, DAY, EO.
-- NITE sets the brightness to its minimum, DAY to its maximum; OFF blanks the screen.
MFD_MODES = {[0] = "OFF", "NITE", "AUTO", "DAY", "EO"}
MFD_MODE_INIT = 2                -- AUTO
MFD_BRT_MIN, MFD_BRT_STEP = 0.15, 0.1
MFD_CONT_STEP = 0.1
MFD_HAZE_MAX = 0.6               -- background glow at contrast 0 (fraction of the brightness)

-- NAV page: route from the export bridge (LoGetRoute)
NAV_MAX      = 6                 -- waypoints listed
NAV_EXP_BASE = 11300             -- export -> cockpit command numbers:
--   NAV_EXP_BASE             = number of waypoints sent (also a heartbeat)
--   NAV_EXP_BASE + 2 / + 3   = avionics navigation mode (LoGetNavigationInfo): master 1 NAV 2 BVR 3 CAC 4 LNG 5 A2G 0 OFF,
--                              NAV submode 1 ROUTE (waypoints) 2 ARRIVAL (enroute to a runway) 3 LANDING (the runway) 0 OFF
--   NAV_EXP_BASE + 1         = number of the waypoint being flown to (0 = none)
--   NAV_EXP_BASE + 10*i + 1  = row i waypoint number
--   NAV_EXP_BASE + 10*i + 2  = row i bearing, degrees true
--   NAV_EXP_BASE + 10*i + 3  = row i distance, nautical miles x 10
--   NAV_EXP_BASE + 10*i + 4  = row i metres to the right of the nose  (MAP page)
--   NAV_EXP_BASE + 10*i + 5  = row i metres ahead of the nose         (MAP page)

-- MAP page: moving map, nose up. Runways from the export bridge:
MAP_RWY_MAX  = 8                 -- nearest runways shown
MAP_EXP_BASE = 11500
--   MAP_EXP_BASE             = number of runways sent (also a heartbeat)
--   MAP_EXP_BASE + 10*i + 1  = runway i metres to the right of the nose
--   MAP_EXP_BASE + 10*i + 2  = runway i metres ahead of the nose
--   MAP_EXP_BASE + 10*i + 3  = runway i direction relative to the nose, radians clockwise
--                              (MAP_NO_DIRECTION = airfield with unknown runway direction)
MAP_NO_DIRECTION = 99
--   MAP_EXP_BASE + 10*i + 3 + k = character k of runway i's airfield label
--                              (position in MAP_NAME_CHARS, 0 = blank)
MAP_NAME_LEN   = 4               -- characters in an airfield label (at most 6)
MAP_NAME_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
MAP_NAME_ICAO  = true            -- true: ICAO code where the map has one; false: always from the name

-- TACAN homing (2026-11-23, user): Scripts/F-117A_RWR_Export.lua reads the panel state from the cockpit
-- parameters F117_TCN_FUNC (0 OFF, 1 REC, 2 T/R, 3 A/A REC, 4 A/A T/R), F117_TCN_CH (1..126),
-- F117_TCN_Y (0 = X, 1 = Y) and F117_ELEC_POWER, looks the station up in Scripts/F-117A_tacan_db.lua
-- (the terrains' TACAN / VORTAC beacons) and sends, to HUD/hud.lua:
TCN_EXP_BASE = 11900
--   TCN_EXP_BASE     = 0 no signal, 1 bearing only (REC), 2 bearing + distance (T/R) (sent last)
--   TCN_EXP_BASE + 1 = bearing of the station relative to the nose, radians clockwise (-pi..pi)
--   TCN_EXP_BASE + 2 = slant range, nautical miles
--   TCN_EXP_BASE + 3 = station number in the database (for the callsign)
--   TCN_EXP_BASE + 4 = channel of the closest airfield TACAN, sent all the time; the panel starts on it (ext_sys.lua)
-- ILS (2026-11-23, user): Scripts/F-117A_RWR_Export.lua reads F117_ILS_PWR / F117_ILS_FREQ (kHz) from the
-- cockpit parameters, looks the station up in Scripts/F-117A_ils_db.lua and sends, to HUD/hud.lua:
ILS_EXP_BASE = 11910
--   ILS_EXP_BASE     = 0 no station, 1 station in range (bearing / range only), 2 + localizer beam,
--                      3 + glideslope beam (sent last)
--   ILS_EXP_BASE + 1 = bearing of the ILS (glideslope, else localizer) off the nose, radians clockwise
--   ILS_EXP_BASE + 2 = distance to it, nautical miles
--   ILS_EXP_BASE + 3 = localizer deviation, degrees, + = the jet is right of the centreline
--   ILS_EXP_BASE + 4 = glideslope error, degrees, + = above the 3 degree path
--   ILS_EXP_BASE + 6 = frequency (kHz) of the closest ILS, sent all the time: the panel starts on it
-- ELINT pod direction for the autopilot's POD TRACK mode (AUTOPILOT/autopilot.lua,
-- which has the same numbers written in). From the pod's locked target / point.
POD_EXP_BASE = 11600
--   POD_EXP_BASE     = 1: pod has a lock, the values below are valid; 0: no lock
--                      (sent last: also "this update is complete")
--   POD_EXP_BASE + 1 = bearing of the locked target relative to the nose, radians
--                      clockwise (-pi..pi)
--   POD_EXP_BASE + 2 = distance to the locked target, metres

-- Fantasmagoria (L-081) anti-radar pod on the HUD (2026-11-21; Su-25T manual "Antiradar Missile
-- Delivery" / SEAD HUD): radars inside its +-30 deg scan zone are shown as diamonds with a type code;
-- the ARM cursor is slewed over one with the target designator keys and locked with Lock (Enter).
-- Export bridge -> cockpit (HUD/hud.lua):
ETS_EXP_BASE = 11700
--   ETS_EXP_BASE             = number of radars sent (also a heartbeat)
--   ETS_EXP_BASE + 10*i + 1  = radar i bearing off the nose (rad, clockwise)
--   ETS_EXP_BASE + 10*i + 2  = radar i elevation above the horizon (rad)
--   ETS_EXP_BASE + 10*i + 3  = radar i HUD code number (position in ETS_CODES, 0 = none)
--   ETS_EXP_BASE + 10*i + 4  = radar i distance (km)
--   ETS_EXP_BASE + 10*i + 5  = radar i unit id (for keeping a lock on it)
ETS_MAX      = 6
ETS_SCAN_DEG = 30
-- The jet's own (Su-25T avionics) cursor and lock, which are what arm and fire the missile
-- (LoGetSightingSystemInfo / LoGetLockedTargetInformation). The HUD shows these, not a copy.
ETS_TDC_BASE = 11790
-- Terrain ahead for the radar altitude hold (AUTOPILOT/autopilot.lua keeps its own copy of these
-- numbers): the jet's height above the ground where it will be in RALT_AHEAD_T seconds, flying on
-- as it is now (LoGetAltitude along LoGetVectorVelocity).
RALT_EXP_BASE = 11800
RALT_AHEAD_T  = {1, 2, 3, 4, 6, 8, 10, 12, 15}
--   RALT_EXP_BASE + k = height above the ground (m) RALT_AHEAD_T[k] s ahead
--   RALT_EXP_BASE     = number of samples (sent last: "update complete")
--   ETS_TDC_BASE      = 0 no data, 1 cursor only, 2 cursor + lock (last: "update complete")
--   ETS_TDC_BASE + 1  = cursor x (avionics units, -1..1 = the scan zone's half width)
--   ETS_TDC_BASE + 2  = cursor y (avionics units)
--   ETS_TDC_BASE + 3  = rad per x unit (scale.azimuth)
--   ETS_TDC_BASE + 4  = rad per y unit (half the scan zone height) - GUESS, check in flight
--   ETS_TDC_BASE + 5  = locked target unit id
--   ETS_TDC_BASE + 6  = locked target distance (km)
--   ETS_TDC_BASE + 7  = launch authorized (1 / 0)
--   ETS_TDC_BASE + 8  = elevation of cursor y = 0 (rad from the nose: top of the scan zone)
-- HUD codes (Su-25T manual table "SAM or Ship / Radar designation / HUD designation"), matched
-- against the radar unit's DCS type name (lower case, plain substring). No match: diamond only.
ETS_CODES = {
	{"patriot", "P"}, {"hawk sr", "H50"}, {"hawk tr", "H46"}, {"hawk cwar", "H50"},
	{"roland radar", "G"}, {"roland ads", "R"},
	{"64h6e", "BB"}, {"40b6md", "CS"}, {"40b6m tr", "FL"},
	{"9s18m1", "9S18"}, {"tunguska", "S19"}, {"2s6", "S19"},
	{"p-19", "FLF"}, {"snr s-125", "SA3"},
	{"vinson", "SS"}, {"ticonderog", "SM2"}, {"perry", "SM2"},
	{"kuznecow", "SN9"}, {"neustrash", "SN9"}, {"moscow", "SN6"}, {"albatros", "SA8"}, {"rezky", "SA8"},
}
function ets_code_number(type_name)
	local n = string.lower(tostring(type_name or ""))
	for i, e in ipairs(ETS_CODES) do
		if string.find(n, e[1], 1, true) then return i end
	end
	return 0
end

-- Short label for an airfield: its ICAO code, otherwise made from its name -
-- the words' initials when that gives three or more characters ("Tonopah Test Range"
-- -> TTR, "Nellis AFB" -> NAFB), else the first letters of the name ("Kutaisi" -> KUTA).
function map_airfield_label(code, name)
	code = tostring(code or ""):upper():gsub("[^A-Z0-9]", "")
	if MAP_NAME_ICAO and #code >= 3 and #code <= MAP_NAME_LEN then return code end
	local words = {}
	for w in tostring(name or ""):gsub("[^A-Za-z0-9]", " "):gmatch("%S+") do words[#words + 1] = w end
	local acr = ""
	for _, w in ipairs(words) do
		-- short all-capitals words (AFB, AB) are kept whole
		if #words > 1 and #w <= 3 and w == w:upper() and w:find("%a") then acr = acr .. w
		else acr = acr .. w:sub(1, 1) end
	end
	if #acr < 3 then acr = table.concat(words) end
	if acr == "" then acr = code end
	return acr:upper():sub(1, MAP_NAME_LEN)
end
-- MAP page (STORES/map.lua, STORES/indicator/map_page.lua; rebuilt 2026-12-01)
MFD_PAGE_MAP      = 6
MAP_PREFIX        = "F117_"
MAP_HAS_CDU       = true          -- true: steerpoints from the CDU, MARK stores one; false: the bridge's mark points
MAP_HAS_TCN_RADIO = true          -- true: the tuned TACAN's bearing / range in the bottom right corner
-- bezel buttons that act on the MAP page (labels: MFD_PAGE_OSB; 1 and 2 show their setting instead)
MAP_OSB = {[1] = "ORIENT", [2] = "CENTRE", [4] = "RNG-", [5] = "RNG+", [20] = "RWY", [19] = "RTE", [18] = "TCN",
           [6] = "WP+", [7] = "WP-", [8] = "HOME", [9] = "MARK", [10] = "DCLT"}
MAP_RANGES_NM  = {2.5, 5, 10, 20, 40, 80, 160}    -- aircraft symbol to the compass ring
MAP_RANGE_INIT = 5                                 -- 40 nm
MAP_CMD_RANGE_DOWN, MAP_CMD_RANGE_UP = 11402, 11403          -- keybinds
MAP_LEG_DOTS   = 5                                 -- dots drawn along each route leg
-- screen units: the ring's radius, how far from the aircraft symbols show (centred), the symbol's height and
-- ring radius with the aircraft low (DEP), and the part of the glass the map may use
MAP_SPAN, MAP_SHOW_R       = 0.95, 1.12
MAP_DEP_Y0, MAP_DEP_SPAN   = -0.60, 1.35
MAP_VIEW_X, MAP_VIEW_TOP, MAP_VIEW_BOTTOM = 1.06, 0.955, -1.12
MAP_ROT_SIGN   = -1                                -- -1: the display turns counter-clockwise for positive values
MAP_SEG_LEN    = 0.06                              -- lines are built from pieces this long
MAP_LINE_SEGS  = 50                                -- pieces for the course line and for the home line
MAP_HALF_DOTS  = 24                                -- dots of the half-range ring
MAP_TTG_MIN_KT = 50                                -- no time to go below this ground speed
MAP_MARK_WAIT, MAP_MARK_SHOW = 2.0, 4.0            -- s: wait for the answer, show the message
-- steerpoints / mark points: squares with their numbers
SP_MAP_EXP_BASE = 12100          -- export -> cockpit command numbers:
--   SP_MAP_EXP_BASE            = which are set, bit i-1 = number i (also a heartbeat)
--   SP_MAP_EXP_BASE + 2*i - 1  = point i metres to the right of the nose
--   SP_MAP_EXP_BASE + 2*i      = point i metres ahead of the nose
SP_MAP_N       = 20
SP_MAP_HALF    = 0.03            -- half size of a square (screen units)
SP_MAP_SEGS    = 160             -- line pieces shared by the legs between steerpoints
MAP_MARK_ACK   = SP_MAP_EXP_BASE + 2 * SP_MAP_N + 1          -- export -> cockpit (B-1B): number of the new mark point
MAP_CMD_MARK   = 13090           -- cockpit (F-117A): MARK to SYSTEM/ext_sys.lua, which has the same number written in
-- TACAN stations on the map (export bridge, from the mod's station database): MAP_TCN_BASE = number sent (last),
-- then for station i: + 3*i - 2 metres right of the nose, + 3*i - 1 ahead, + 3*i channel
MAP_TCN_BASE   = 13100
MAP_TCN_MAX    = 8
-- MAP_EXP_BASE + 1 = the heading the runways were worked out with (rad), + 2 ground speed (kt),
-- + 3 wind from (deg true), + 4 wind speed (kt)

-- GRDR page: simulated ground radar (2026-11-30). The export bridge scans the sim's ground units and ships
-- (LoGetWorldObjects) with a sweeping beam, terrain masking and position noise; every contact is the same
-- unidentified blip. Forward sector, nose up, own aircraft at the bottom.
GR_RANGES_NM  = {5, 10, 20, 40}   -- own aircraft to the outer arc
GR_RANGE_INIT = 2                 -- 10 nm
GR_SECTOR_DEG = 60                -- scan: this far either side of the nose
GR_MAX        = 48                -- contacts shown (the freshest, then the nearest)
GR_Y0, GR_R   = -0.80, 1.30       -- page: own aircraft's height and the outer arc's radius (screen units)
GR_EXP_BASE   = 12500             -- export -> cockpit command numbers:
--   GR_EXP_BASE                  = number of contacts (sent last: "update complete", also a heartbeat)
--   GR_EXP_BASE + 1              = sweep angle off the nose (rad, clockwise)
--   GR_EXP_BASE + 2              = 1 scanning, 2 the server does not allow object export
--   GR_EXP_BASE + 3              = TV pod reticle: 0 none, 1 the pod's point now, 2 the last point it had
--   GR_EXP_BASE + 4 / + 5        = that point right of / ahead of the nose, as a fraction of the range
--   GR_EXP_BASE + 10 + 3*(i-1)   = contact i right of the nose (fraction of the range), + 1 ahead,
--                                  + 2 brightness 3 (just swept) .. 1 (fading)

-- cautions (F117_CAUT_<n> = 1 while active; SYSTEM/ext_sys.lua): number -> text
CAUTIONS = {"L GEN OUT", "R GEN OUT", "OIL PRESS", "HYD PRESS", "FUEL LOW", "BINGO FUEL",
            "OVERSPEED", "OVER G", "HIGH AOA", "GEAR UP", "BAY OPEN", "CANOPY"}
STORES_LABEL_BOMB  = 10
STORES_LABEL_STORE = 11

-- label number for a station (CLSID string, DCS weapon type level2 or nil)
-- Name patterns for CLSIDs that do not match exactly (2026-11-22: a GBU-38 showed as BOMB). Checked
-- in order against the lower-case CLSID with every non-alphanumeric stripped ("f117gbu38"); the
-- label is by name (first entry with that name in STORES_LABELS).
STORES_CLSID_PATTERNS = {
	{"gbu31.*blu", "GBU-31P"}, {"gbu31", "GBU-31"}, {"gbu38", "GBU-38"}, {"gbu27", "GBU-27"},
	{"gbu24", "GBU-24"}, {"gbu16", "GBU-16"}, {"gbu12", "GBU-12"}, {"gbu10", "GBU-10"},
	{"cbu87", "CBU-87"}, {"cbu97", "CBU-97"}, {"mk82", "MK-82"}, {"mk84", "MK-84"},
}
function stores_label_number(clsid, level2)
	clsid = tostring(clsid or "")
	if clsid ~= "" then
		for i, e in ipairs(STORES_LABELS) do
			if e[1] ~= "" and e[1] == clsid then return i end
		end
		-- same CLSID in another case / with other braces
		local low = clsid:lower():gsub("[{}]", "")
		for i, e in ipairs(STORES_LABELS) do
			if e[1] ~= "" and e[1]:lower():gsub("[{}]", "") == low then return i end
		end
		local flat = clsid:lower():gsub("[^%w]", "")
		for _, p in ipairs(STORES_CLSID_PATTERNS) do
			if flat:find(p[1]) then
				for i, e in ipairs(STORES_LABELS) do
					if e[2] == p[2] then return i end
				end
			end
		end
	end
	if level2 == 5 then return STORES_LABEL_BOMB end
	return STORES_LABEL_STORE
end
