-- F-117A RWR scope, drawn on the F-15C cockpit's TEWS screen
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")
indicator_type = indicator_types.COMMON
purposes       = {render_purpose.GENERAL}

page_subsets = {[1] = LockOn_Options.script_path .. "RWR/indicator/page.lua"}
pages        = {{1}}
init_pageID  = 1
