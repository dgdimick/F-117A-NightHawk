-- F-117A RIGHT MFD: every MFD page (STORES/indicator/page.lua), page picked by F117_MFD_PAGE_R
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")
indicator_type = indicator_types.COMMON
purposes       = {render_purpose.GENERAL}

page_subsets = {[1] = LockOn_Options.script_path .. "MFD/indicator/page_r.lua"}
pages        = {{1}}
init_pageID  = 1
