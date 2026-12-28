-------------------------------------------------------------------------------
-- F-117A FLIGHT CONTROLS display page (2026-11-24): two lines of LED dot-matrix text (5 x 7 dots per
-- character, like a Bodet LED clock; black text dots on a lit green dot background) in the dark window above the flaps switch on the left console.
-- Units: 1 unit = 10 mm on the panel (connector spacing, F117-FCS-*). The dot grid is 13 characters x 2 lines,
-- the background dots are green (only while the display has power). The lines are chosen by two
-- parameters from SYSTEM/ext_sys.lua (0 = blank, also without power):
--   F117_FCS_L1  1 FLAPS UP   2 FLAPS DOWN   3 MACH LIMIT   4 FUEL LOW  (3/4 flash)
--   F117_FCS_L2  1 AIRBRAKE OFF   2 AIRBRAKE ON   3 PARK BRAKE ON   4 BAY DOORS OPEN
--   F117_FCS_PWR 1 = powered (unlit dots visible)
-------------------------------------------------------------------------------
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")

SetScale(FOV)

local LIT    = {255, 45, 25, 255}       -- text dots: red (user, 2026-11-24; was black, white, green)
local UNLIT  = {0, 0, 0, 255}          -- background dots: black (was green)
local P      = 0.12          -- dot pitch (units, 1.2 mm)
local R      = 0.048         -- dot radius (background)
local R_LIT  = 0.058         -- text dot radius: a little larger so the black fully covers the green dot under it
local COLS   = 16            -- characters per line (was 13; the window has 3 more cells)
local CELL   = 6             -- dots per character cell (5 + 1 gap)
local lit_mat, unlit_mat = MakeMaterial(nil, LIT), MakeMaterial(nil, UNLIT)

-- 5 x 7 glyphs, rows top to bottom, '1' = lit
local GLYPH = {
	A = {"01110", "10001", "10001", "11111", "10001", "10001", "10001"},
	B = {"11110", "10001", "10001", "11110", "10001", "10001", "11110"},
	K = {"10001", "10010", "10100", "11000", "10100", "10010", "10001"},
	D = {"11110", "10001", "10001", "10001", "10001", "10001", "11110"},
	E = {"11111", "10000", "10000", "11110", "10000", "10000", "11111"},
	F = {"11111", "10000", "10000", "11110", "10000", "10000", "10000"},
	G = {"01110", "10001", "10000", "10111", "10001", "10001", "01111"},
	I = {"01110", "00100", "00100", "00100", "00100", "00100", "01110"},
	L = {"10000", "10000", "10000", "10000", "10000", "10000", "11111"},
	C = {"01110", "10001", "10000", "10000", "10000", "10001", "01110"},
	H = {"10001", "10001", "10001", "11111", "10001", "10001", "10001"},
	M = {"10001", "11011", "10101", "10101", "10001", "10001", "10001"},
	Y = {"10001", "10001", "01010", "00100", "00100", "00100", "00100"},
	V = {"10001", "10001", "10001", "10001", "10001", "01010", "00100"},
	X = {"10001", "10001", "01010", "00100", "01010", "10001", "10001"},
	N = {"10001", "11001", "10101", "10011", "10001", "10001", "10001"},
	O = {"01110", "10001", "10001", "10001", "10001", "10001", "01110"},
	P = {"11110", "10001", "10001", "11110", "10000", "10000", "10000"},
	R = {"11110", "10001", "10001", "11110", "10100", "10010", "10001"},
	S = {"01111", "10000", "10000", "01110", "00001", "00001", "11110"},
	T = {"11111", "00100", "00100", "00100", "00100", "00100", "00100"},
	U = {"10001", "10001", "10001", "10001", "10001", "10001", "01110"},
	W = {"10001", "10001", "10001", "10101", "10101", "10101", "01010"},
}

local serial = 0
local function name(p) serial = serial + 1; return "f117_fcs_" .. p .. "_" .. serial end

-- one mesh of round-ish dots (hexagons); each dot is {x, y} in units
local function dots(list, mat, params, controllers, rad)
	rad = rad or R
	local verts, inds = {}, {}
	for _, d in ipairs(list) do
		local b = #verts
		for k = 0, 5 do
			local a = k * math.pi / 3
			verts[b + k + 1] = {d[1] + rad * math.cos(a), d[2] + rad * math.sin(a)}
		end
		for k = 1, 4 do inds[#inds + 1] = b; inds[#inds + 1] = b + k; inds[#inds + 1] = b + k + 1 end
	end
	if #verts == 0 then return end
	local e = CreateElement "ceMeshPoly"
	e.name = name("dots"); e.primitivetype = "triangles"
	e.vertices, e.indices, e.material, e.init_pos = verts, inds, mat, {0, 0}
	e.element_params, e.controllers = params, controllers
	e.use_mipfilter = false
	Add(e)
	return e
end

-- dot position: line 0 / 1, character column, dot column 0-4, dot row 0-6 (top to bottom)
local W = COLS * CELL - 1
local SHIFT = CELL               -- whole grid moved one character cell to the left (user, 2026-11-25; the right end was cut off)
local function pos(line, ch, c, r)
	local gx, gy = ch * CELL + c, line * 9 + r                 -- global dot column / row (2 blank rows between lines)
	return {(gx - (W - 1) / 2 - SHIFT) * P, ((16 - 1) / 2 - gy) * P}
end

-- unlit dots (the whole grid), shown while the display has power
do
	local all = {}
	for line = 0, 1 do
		for ch = 0, COLS - 1 do
			for c = 0, 4 do for r = 0, 6 do all[#all + 1] = pos(line, ch, c, r) end end
		end
	end
	dots(all, unlit_mat, {"F117_FCS_PWR"}, {{"parameter_in_range", 0, 0.5, 1.5}})
end

-- one string, centred on the line, lit while `param` is within +-0.5 of `value`
local function line(str, ln, param, value)
	local list = {}
	local first = math.floor((COLS - #str) / 2)
	for i = 1, #str do
		local g = GLYPH[str:sub(i, i)]
		if g then
			for r = 1, 7 do
				for c = 1, 5 do
					if g[r]:sub(c, c) == "1" then list[#list + 1] = pos(ln, first + i - 1, c - 1, r - 1) end
				end
			end
		end
	end
	dots(list, lit_mat, {param}, {{"parameter_in_range", 0, value - 0.5, value + 0.5}}, R_LIT)
end

local L1 = {"FLAPS UP", "FLAPS DOWN", "MACH LIMIT", "FUEL LOW", "BATTERY LOW"}
local L2 = {[2] = "AIRBRAKE ON", [3] = "PARK BRAKE ON", [4] = "BAY DOORS OPEN",
	-- cold-start advice (ext_sys.lua BX.fcs_advice)
	[5] = "APU SWITCH ON", [6] = "APU SPOOLING UP", [7] = "START ENGINE", [8] = "ENGINE STARTING",
	[9] = "START L ENGINE", [10] = "START R ENGINE", [11] = "L GEN SWITCH ON", [12] = "R GEN SWITCH ON",
	[13] = "GEN SWITCHES ON", [14] = "APU SWITCH OFF", [15] = "READY TO TAXI"}
for v, s in ipairs(L1) do line(s, 0, "F117_FCS_L1", v) end
for v, s in pairs(L2) do line(s, 1, "F117_FCS_L2", v) end
