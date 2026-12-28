-------------------------------------------------------------------------------
-- F-117A CDU displays (2026-11-24): 7-segment digits like a digital clock in the four dark windows above the
-- CDU keypad (right console). One indicator per window (device_init.lua; connectors F117-CDU<w>-*, 1 unit =
-- 10 mm): U = upper long row (8 cells), T = TO (3), L = lower long row (9), D = BIT/DEST (2).
-- The page files page_u / page_t / page_l / page_d set CDU_WINDOW and load this file. Every segment is lit by its own
-- parameter F117_CDUD_<w><cell><seg> (seg a..g, p = decimal point; SYSTEM/ext_sys.lua BX.CDUD); all unlit
-- segments show as a faint dark red while F117_CDUD_GHOST = 1.
-------------------------------------------------------------------------------
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetScale(FOV)

local WIN = CDU_WINDOW or "U"
local CELLS = {U = 8, T = 3, L = 9, D = 2}
local N = CELLS[WIN]
local PITCH = 0.80                 -- cell pitch (units, 8 mm)
local W, H, T = 0.58, 1.10, 0.13   -- digit width / height / segment thickness
local G = 0.025                    -- gap between segments
local SLANT = 0.09                 -- italic slant, like a clock face
local LIT, GHOST = {255, 50, 30, 255}, {0, 0, 0, 255}     -- red digits on a black background (user, 2026-11-24; the unlit segments were dark red)
local lit_mat, ghost_mat = MakeMaterial(nil, LIT), MakeMaterial(nil, GHOST)

local serial = 0
local function name(p) serial = serial + 1; return "f117_cdu_" .. p .. "_" .. serial end

-- polygon -> vertices / fan indices at cell offset cx
local function add_poly(verts, inds, pts, cx)
	local b = #verts
	for _, p in ipairs(pts) do verts[#verts + 1] = {cx + p[1] + SLANT * p[2], p[2]} end
	for i = 1, #pts - 2 do inds[#inds + 1] = b; inds[#inds + 1] = b + i; inds[#inds + 1] = b + i + 1 end
end
local function hbar(y, x0, x1)
	return {{x0, y}, {x0 + T / 2, y + T / 2}, {x1 - T / 2, y + T / 2}, {x1, y}, {x1 - T / 2, y - T / 2}, {x0 + T / 2, y - T / 2}}
end
local function vbar(x, y0, y1)
	return {{x, y1}, {x + T / 2, y1 - T / 2}, {x + T / 2, y0 + T / 2}, {x, y0}, {x - T / 2, y0 + T / 2}, {x - T / 2, y1 - T / 2}}
end
local xl, xr, yt, yb = -W / 2, W / 2, H / 2, -H / 2
local hx0, hx1 = xl + T * 0.55 + G, xr - T * 0.55 - G
local SEG = {
	a = hbar(yt - T / 2, hx0, hx1),
	g = hbar(0, hx0, hx1),
	d = hbar(yb + T / 2, hx0, hx1),
	f = vbar(xl + T / 2, G + T * 0.2, yt - T * 0.55 - G),
	b = vbar(xr - T / 2, G + T * 0.2, yt - T * 0.55 - G),
	e = vbar(xl + T / 2, yb + T * 0.55 + G, -G - T * 0.2),
	c = vbar(xr - T / 2, yb + T * 0.55 + G, -G - T * 0.2),
	p = {{xr + 0.10, yb - 0.04}, {xr + 0.22, yb - 0.04}, {xr + 0.22, yb + 0.08}, {xr + 0.10, yb + 0.08}},
}
local ORDER = {"a", "b", "c", "d", "e", "f", "g", "p"}

local function cell_x(i) return (i - (N + 1) / 2) * PITCH end

local function mesh(verts, inds, mat, params, controllers)
	local e = CreateElement "ceMeshPoly"
	e.name = name("seg"); e.primitivetype = "triangles"
	e.vertices, e.indices, e.material, e.init_pos = verts, inds, mat, {0, 0}
	e.element_params, e.controllers = params, controllers
	e.use_mipfilter = false
	Add(e)
end

-- unlit segments of every cell (one mesh), visible while the display has power
do
	local verts, inds = {}, {}
	for i = 1, N do
		for _, s in ipairs(ORDER) do add_poly(verts, inds, SEG[s], cell_x(i)) end
	end
	mesh(verts, inds, ghost_mat, {"F117_CDUD_GHOST"}, {{"parameter_in_range", 0, 0.5, 1.5}})
end
-- lit segments: one small mesh each, gated by its own parameter
for i = 1, N do
	for _, s in ipairs(ORDER) do
		local verts, inds = {}, {}
		add_poly(verts, inds, SEG[s], cell_x(i))
		mesh(verts, inds, lit_mat, {string.format("F117_CDUD_%s%d%s", WIN, i, s)}, {{"parameter_in_range", 0, 0.5, 1.5}})
	end
end