-- F-117A clickable cockpit.
-- The UTILS device of the original is deliberately NOT included: it rewrites
-- files inside the DCS install folder and can force-close DCS.
dofile(LockOn_Options.script_path.."f117_alias.lua")
dofile(LockOn_Options.script_path.."devices.lua")
dofile(LockOn_Options.script_path.."supported.lua")
dofile(LockOn_Options.common_script_path.."tools.lua")

if supported == true then
MainPanel = {"ccMainPanel",LockOn_Options.script_path.."mainpanel_init.lua", {} }
creators = {}
creators[devices.CLICKABLE] = {"avLuaDevice", LockOn_Options.script_path.."SYSTEMS/clickable.lua"}
creators[devices.PNT_UPD]   = {"avLuaDevice", LockOn_Options.script_path.."SYSTEMS/PNT_update.lua"}
end
