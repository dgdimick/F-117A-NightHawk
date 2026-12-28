-- F-117A CDU display window U (7-segment digits, 2026-11-24): connectors F117-CDUU-*
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")
indicator_type = indicator_types.COMMON
purposes       = {render_purpose.GENERAL}

page_subsets = {[1] = LockOn_Options.script_path .. "CDU/indicator/page_U.lua"}
pages        = {{1}}
init_pageID  = 1
