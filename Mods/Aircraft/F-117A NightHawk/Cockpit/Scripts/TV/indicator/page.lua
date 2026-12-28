-- Center TV. Positive seconds show the countdown. At zero the FLIR green lamp takes over.
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetScale(FOV)

local face = {class = "ceUITTF", ttf = "DejaVuLGCSansMono-Bold.ttf", size = 22}
local amber = MakeFont(face, {255, 185, 40, 255})
local green = {0, 255, 60, 255}
local status = MakeFont(face, green)
local seconds, ready = "F117_TV_WARM_SEC", "F117_TV_READY"

-- Hide only this indicator. The native camera, power, timer and sensor modes keep running.
local function add_overlay(e)
	local index = #e.element_params
	e.element_params[index + 1] = "F117_TV_CLEAN"
	e.controllers[#e.controllers + 1] = {"parameter_in_range", index, -0.5, 0.5}
	Add(e)
end

local function label(id, font, y, size, param, caption, fmt, x, align, reading)
	local e = CreateElement "ceStringPoly"
	e.name = "F117_TV_" .. id
	e.material = font
	e.alignment = align or "CenterCenter"
	e.stringdefs = {size, size * 0.85, 0, 0}
	e.init_pos = {x or 0, y}
	e.element_params = {param, reading}
	e.controllers = {{"parameter_in_range", 0, 0.5, 99.5}}
	if fmt then
		e.formats = {fmt}
		e.controllers[2] = {"text_using_parameter", reading and 1 or 0, 0}
	else
		e.value = caption
	end
	add_overlay(e)
end

label("WARM", amber, 0.20, 0.008, seconds, "FLIR WARM UP")
label("COUNT", amber, -0.10, 0.014, seconds, nil, "00:%02.0f")
label("READY_TEXT", status, 0, 0.012, ready, "READY")

-- The mode names refer to the knob position, independent of laser firing and HUD brightness.
local function mode(id, caption)
	label(id .. "_LABEL", status, 0.80, 0.006, "F117_TV_" .. id, caption, nil, -0.86, "LeftCenter")
end
mode("OFF", "CAM OFF")
mode("STBY", "CAM STBY")
mode("IR", "CAM IR")
mode("IR_LSR", "CAM IR/LSR")
label("NIGHT_LABEL", status, 0.80, 0.006, "F117_TV_NIGHT", "NIGHT TV", nil, 0.86, "RightCenter")

-- Gate by bus power, not by the reading: zero and below-sea-level altitudes are valid.
-- Keep the heading below the camera row and the two lower corners clear of the crosshair.
local function instrument(id, format, reading, x, y, alignment)
	label(id, status, y, 0.0055, "F117_MAIN_BUS", nil, format, x, alignment, reading)
end
instrument("HEADING", "HDG %03.0f", "F117_TV_HDG", 0, 0.64, "CenterCenter")
instrument("AIRSPEED", "IAS %.0f KT", "F117_IAS_KTS", -0.86, -0.80, "LeftCenter")
instrument("ALTITUDE", "ALT %.0f FT", "F117_TV_ALT_FT", 0.86, -0.80, "RightCenter")

local lamp = CreateElement "ceMeshPoly"
lamp.name = "F117_TV_READY_LIGHT"
lamp.primitivetype = "triangles"
lamp.material = MakeMaterial(nil, green)
lamp.vertices = {{-0.06, -0.06}, {0.06, -0.06}, {0.06, 0.06}, {-0.06, 0.06}}
lamp.indices = {0, 1, 2, 0, 2, 3}
lamp.init_pos = {-0.51, 0}
lamp.element_params = {ready}
lamp.controllers = {{"parameter_in_range", 0, 0.5, 1.5}}
add_overlay(lamp)
