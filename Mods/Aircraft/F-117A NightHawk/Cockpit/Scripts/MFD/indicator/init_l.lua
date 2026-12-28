-- F-117A LEFT MFD: every MFD page (STORES/indicator/page.lua), page picked by F117_MFD_PAGE_L
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")
indicator_type = indicator_types.COMMON
purposes       = {render_purpose.GENERAL}

page_subsets = {[1] = LockOn_Options.script_path .. "MFD/indicator/page_l.lua"}
pages        = {{1}}
init_pageID  = 1
