-- F-117A FLIGHT CONTROLS display (left console, the dark window above the flaps switch; 2026-11-24).
-- Two lines of text on the connectors F117-FCS-* (Cockpit_F-117A.EDM, Tools/cockpit_build/build_irads.py);
-- same drawing method as the green HUD (HUD/indicator/init.lua).
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")
indicator_type = indicator_types.COMMON
purposes       = {render_purpose.GENERAL}

page_subsets = {[1] = LockOn_Options.script_path .. "FCS/indicator/page.lua"}
pages        = {{1}}
init_pageID  = 1
