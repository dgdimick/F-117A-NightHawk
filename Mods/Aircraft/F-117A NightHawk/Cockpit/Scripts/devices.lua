local count = 0
local function counter()
	count = count + 1
	return count
end
-------DEVICE ID-------
devices = {}
devices["KNEEBOARD"]				= counter()--01
devices["SYSTEM"]					= counter()--02
devices["RWR"]						= counter()--03
devices["AUTOPILOT"]				= counter()--04
devices["STORES"]					= counter()--05
devices["UHF_RADIO"]				= counter()--06
devices["HUD"]						= counter()--07  custom HUD data (HUD/hud.lua)