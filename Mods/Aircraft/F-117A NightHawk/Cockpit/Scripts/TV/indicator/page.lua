-- Center TV. Positive seconds show the countdown. At zero the FLIR green lamp takes over.
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetScale(FOV)

local face = {class = "ceUITTF", ttf = "DejaVuLGCSansMono-Bold.ttf", size = 22}
local amber = MakeFont(face, {255, 185, 40, 255})
local green = {0, 255, 60, 255}
local status = MakeFont(face, green)
local seconds, ready = "F117_TV_WARM_SEC", "F117_TV_READY"

local function label(id, font, y, size, param, caption, fmt, x, align)
	local e = CreateElement "ceStringPoly"
	e.name = "F117_TV_" .. id
	e.material = font
	e.alignment = align or "CenterCenter"
	e.stringdefs = {size, size * 0.85, 0, 0}
	e.init_pos = {x or 0, y}
	e.element_params = {param}
	e.controllers = {{"parameter_in_range", 0, 0.5, 99.5}}
	if fmt then
		e.formats = {fmt}
		e.controllers[2] = {"text_using_parameter", 0, 0}
	else
		e.value = caption
	end
	Add(e)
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

local lamp = CreateElement "ceMeshPoly"
lamp.name = "F117_TV_READY_LIGHT"
lamp.primitivetype = "triangles"
lamp.material = MakeMaterial(nil, green)
lamp.vertices = {{-0.06, -0.06}, {0.06, -0.06}, {0.06, 0.06}, {-0.06, 0.06}}
lamp.indices = {0, 1, 2, 0, 2, 3}
lamp.init_pos = {-0.51, 0}
lamp.element_params = {ready}
lamp.controllers = {{"parameter_in_range", 0, 0.5, 1.5}}
Add(lamp)
