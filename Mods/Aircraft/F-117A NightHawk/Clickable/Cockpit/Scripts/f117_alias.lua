-- F-117A: the cockpit model is the F-15C pit are made to treat the F-117A 
-- exactly like their F-15C setup.
-- Every copied script loads this file first; each script runs in its own Lua
-- state, so the guard only stops it wrapping twice inside one state.
if not F117_CLICKABLE_ALIAS then
	F117_CLICKABLE_ALIAS = true
	local real_get_aircraft_type = get_aircraft_type
	get_aircraft_type = function(...)
		local t = real_get_aircraft_type(...)
		if t == "F-117A" then return "F-15C" end
		return t
	end
end
