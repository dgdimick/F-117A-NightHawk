-------------------------------------------------------------------------------
-- F-117A NightHawk - controls diagnostics (optional)
--
-- The actual controls fix lives in the mod's Options/optionsDb.lua, which DCS
-- loads in its GUI state (where the aircraft's input layer is built).
-- This hook only writes the active input layer stack to dcs.log once per
-- spawn in the F-117A, to help confirm the fix. It changes nothing.
--
-- INSTALL (optional): copy this file to  Saved Games\DCS\Scripts\Hooks\
-------------------------------------------------------------------------------
local F117_UNIT_TYPE = "F-117A"

local logged     = false
local next_check = 0

local function log(msg)
	pcall(function() net.log("[F-117A ControlsHook] " .. msg) end)
end

local function check()
	if logged then return end
	local ok, unit_type = pcall(DCS.getPlayerUnitType)
	if not ok or unit_type ~= F117_UNIT_TYPE then return end

	local okI, Input = pcall(require, "Input")
	if not okI or not Input or not Input.getLayerStack then return end
	local okS, stack = pcall(Input.getLayerStack)
	if not okS or type(stack) ~= "table" then return end

	local t = {}
	for _, v in ipairs(stack) do t[#t + 1] = tostring(v) end
	log("in F-117A, input layer stack: " .. table.concat(t, ", "))
	logged = true
end

local handler = {}

function handler.onSimulationStart()
	logged = false
	check()
end

function handler.onSimulationFrame()
	local ok, t = pcall(DCS.getRealTime)
	if ok and t then
		if t < next_check then return end
		next_check = t + 2
	end
	check()
end

function handler.onPlayerChangeSlot()
	logged = false
end

function handler.onSimulationStop()
	logged = false
end

DCS.setUserCallbacks(handler)
log("loaded (diagnostics only)")
