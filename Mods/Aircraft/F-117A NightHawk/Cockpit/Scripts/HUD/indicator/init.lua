-- F-117A custom HUD (green, F-15 style) on its own connectors F117-HUD-* (Cockpit_F-117A.EDM,
-- Tools/cockpit_build/fix_hud_connectors.py). Drawn like the MFD pages (a collimated version
-- showed nothing in DCS, 2026-11-20).
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")
indicator_type = indicator_types.COMMON
purposes       = {render_purpose.GENERAL, render_purpose.HUD_ONLY_VIEW}

page_subsets = {[1] = LockOn_Options.script_path .. "HUD/indicator/page.lua"}
pages        = {{1}}
init_pageID  = 1
