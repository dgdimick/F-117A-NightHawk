dofile(LockOn_Options.common_script_path.."tools.lua")
dofile(LockOn_Options.script_path.."devices.lua")

attributes = {
	"support_for_cws",	-- keeps the FC3/Su-25T avionics working when MainPanel is defined
}

-- Without this line mainpanel_init.lua is never loaded, so no needles move.
MainPanel = {"ccMainPanel", LockOn_Options.script_path.."mainpanel_init.lua"}

creators = {}

creators[devices.KNEEBOARD] = {"avKneeboard",LockOn_Options.common_script_path.."KNEEBOARD/device/init.lua"}
creators[devices.SYSTEM]	= {"avLuaDevice",LockOn_Options.script_path.."SYSTEM/init.lua"}
-- radar warning receiver (DCS generic RWR) + its scope on the TEWS screen
creators[devices.RWR]		= {"avSimpleRWR",LockOn_Options.script_path.."RWR/rwr.lua"}
-- F-117A's own autopilot (the F-15C flight model ignores the Su-25T autopilot)
creators[devices.AUTOPILOT]	= {"avLuaDevice",LockOn_Options.script_path.."AUTOPILOT/autopilot.lua"}
-- STORES page data (weapons via the export bridge, fuel, bomb bay doors)
creators[devices.STORES]	= {"avLuaDevice",LockOn_Options.script_path.."STORES/stores.lua"}
-- UHF radio on the F-15C radio panel; SRS reads it through SRS/autoload.lua
creators[devices.UHF_RADIO]	= {"avLuaDevice",LockOn_Options.script_path.."RADIO/radio.lua"}
-- custom green HUD: data device (the jet's own HUD is kept at minimum brightness, SYSTEM/ext_sys.lua)
creators[devices.HUD]		= {"avLuaDevice",LockOn_Options.script_path.."HUD/hud.lua"}
indicators = {}

-- RWR scope: F-117 cockpit = RIGHT MFD (TEWS-PLASHKA-* connectors placed there, 2026-11-19);
-- with the old F-15C pit it was the round TEWS screen right of the HUD control panel.
-- To nudge/resize it, add a second table after the connector list, e.g.
--   {TEWS_SCREEN, {sx_l = 0, sy_l = 0, sz_l = 0, sh = 0, sw = 0}}
local TEWS_SCREEN = {"TEWS-PLASHKA-CENTER", "TEWS-PLASHKA-DOWN", "TEWS-PLASHKA-RIGHT"}

-- STORES / MFD pages: F-117 cockpit = LEFT MFD (RADAR-PLASHKA-* connectors); F-15C pit = VSD.
-- (MFD-PLASHKA-* sits on the big centre display; ILS-PLASHKA-* keeps the F-15C HUD position.)
-- To nudge/resize it, add a second table after the connector list (see above).
-- (DOWN, like the RWR screen: with UP the page showed upside down)
local VSD_SCREEN = {"RADAR-PLASHKA-CENTER", "RADAR-PLASHKA-DOWN", "RADAR-PLASHKA-RIGHT"}

-- Both side MFDs show any page (STORES, FUEL, ENGINE, FLIGHT, NAV, CAUTION, MAP, RWR), picked
-- with the bezel buttons (STORES/stores.lua, 2026-11-19). The right MFD's connectors have the
-- left one's scale since then (Tools/cockpit_build/build_mfd_buttons.py).
-- Before: left = STORES/indicator/init.lua (STORES pages only), right = RWR/indicator/init.lua.
indicators[#indicators + 1]	= {"ccIndicator", LockOn_Options.script_path.."MFD/indicator/init_l.lua", nil, {VSD_SCREEN}}
indicators[#indicators + 1]	= {"ccIndicator", LockOn_Options.script_path.."MFD/indicator/init_r.lua", nil, {TEWS_SCREEN}}

-- Center TV, same DOWN/RIGHT convention as the side displays. Leave the native video in place.
local TV_SCREEN = {"MFD-PLASHKA-CENTER", "MFD-PLASHKA-DOWN", "MFD-PLASHKA-RIGHT"}
indicators[#indicators + 1] = {"ccIndicator", LockOn_Options.script_path.."TV/indicator/init.lua", nil, {TV_SCREEN}}

-- custom green HUD (HUD/indicator/page.lua) on its own connectors F117-HUD-* at the HUD glass
-- (2026-11-20). The jet's own HUD still draws on ILS-PLASHKA-*, which the cockpit model now
-- keeps out of sight behind the seat (Tools/cockpit_build/fix_hud_connectors.py).
local HUD_GLASS = {"F117-HUD-CENTER", "F117-HUD-DOWN", "F117-HUD-RIGHT"}
indicators[#indicators + 1]	= {"ccIndicator", LockOn_Options.script_path.."HUD/indicator/init.lua", nil, {HUD_GLASS}}

-- FLIGHT CONTROLS display (left console, the dark window above the flaps switch): two lines of text from
-- FCS/indicator/page.lua on the connectors F117-FCS-* (2026-11-24, Tools/cockpit_build/build_irads.py)
local FCS_GLASS = {"F117-FCS-CENTER", "F117-FCS-DOWN", "F117-FCS-RIGHT"}
indicators[#indicators + 1]	= {"ccIndicator", LockOn_Options.script_path.."FCS/indicator/init.lua", nil, {FCS_GLASS}}

-- CDU displays: four windows above the CDU keypad (right console), 7-segment digits (CDU/indicator, 2026-11-24)
for _, w in ipairs({"U", "T", "L", "D"}) do
	local glass = {"F117-CDU" .. w .. "-CENTER", "F117-CDU" .. w .. "-DOWN", "F117-CDU" .. w .. "-RIGHT"}
	indicators[#indicators + 1]	= {"ccIndicator", LockOn_Options.script_path.."CDU/indicator/init_" .. w:lower() .. ".lua", nil, {glass}}
end
indicators[#indicators + 1]	= {"ccKneeboard",LockOn_Options.common_script_path.."KNEEBOARD/indicator/init.lua",devices.KNEEBOARD,{{},{sx_l = -0.65,sz_l =  0.15,sy_l = -0.5,ry_l =  10, rz_l = 85 ,sw = 0.142 * 0.5 - 0.1,sh = 0.214 * 0.5 - 0.1},nil}}
---------------------------------------------