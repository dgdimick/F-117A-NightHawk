-------------------------------------------------------------------------------
-- MFD MAP page - the elements. dofile'd by STORES/indicator/page.lua with MAP_UI = {pg = the page's root,
-- name, finish, lines, polyline, fcreate, fnumber, shown_when, LW, CW, LABEL_K}. Positions and figures are
-- parameters set by STORES/map.lua. The same file in the B-1B and F-117A mods (MAP_PREFIX differs).
-- Drawn in screen units (not stretched), the same scale across and up.
-------------------------------------------------------------------------------
local U = MAP_UI
local pg, LW, CW = U.pg, U.LW, U.CW
local lines, polyline, fcreate, fnumber, shown_when = U.lines, U.polyline, U.fcreate, U.fnumber, U.shown_when
local PX = MAP_PREFIX
local MS = GetScale()

local function node(parent, params, controllers)
	local e = CreateElement "ceSimple"
	e.name = U.name("map")
	e.init_pos = {0, 0}
	return U.finish(e, parent, params, controllers)
end
local function gate(parm, lo, hi, parent)
	return node(parent or pg, {PX .. parm}, {{"parameter_in_range", 0, lo, hi}})
end
-- a symbol placed by <prefix>_X / _Y, shown while <prefix>_V is in lo..hi
local function slot(prefix, lo, hi)
	local p = PX .. prefix .. "_"
	return node(pg, {p .. "X", p .. "Y", p .. "V"}, {
		{"move_left_right_using_parameter", 0, MS},
		{"move_up_down_using_parameter",    1, MS},
		{"parameter_in_range",              2, lo or 0.5, hi or 1.5},
	})
end
local function turning(prefix)
	return {PX .. prefix .. "_A"}, {{"rotate_using_parameter", 0, 1}}
end
local function ngon(n, r, phase)
	local pts = {}
	for k = 0, n - 1 do
		local a = (phase or 0) + k * 2 * math.pi / n
		pts[#pts + 1] = {r * math.cos(a), r * math.sin(a)}
	end
	return polyline(pts, true)
end
local function box(x0, y0, x1, y1, parent, params, controllers, w)
	lines(polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true), w or LW, parent, params, controllers, true)
end
-- one string per character per position, chosen by <prefix><k> (MAP_NAME_CHARS position, 0 = blank)
local function name_chars(prefix, x_left, y, parent, k_size)
	local step = CW * k_size
	for k = 1, MAP_NAME_LEN do
		for n = 1, #MAP_NAME_CHARS do
			local p, c = shown_when(PX .. prefix .. k, n - 0.5, n + 0.5)
			fcreate(MAP_NAME_CHARS:sub(n, n), x_left + (k - 0.5) * step, y, "C", parent, p, c, k_size)
		end
	end
end

local K = 0.85                              -- size of the corner figures
local C = CW * K
local function str(s, x, y, align, parent, params, controllers) return fcreate(s, x, y, align, parent, params, controllers, K) end
local function num(fmt, parm, x, y, align, parent) return fnumber(fmt, PX .. parm, x, y, align, parent, K) end

---------------------------------------------------------------- compass rose and half-range ring
for k = 0, 35 do
	local s = slot("MAP_T" .. k)
	local d = (k % 3 == 0) and 0.014 or 0.008
	lines({{-d, 0, d, 0}}, LW * 1.2, s, nil, nil, true)
end
local ROSE_TEXT = {[0] = "N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"}
for k = 0, 11 do fcreate(ROSE_TEXT[k], 0, 0, "C", slot("MAP_L" .. k), nil, nil, 0.9) end
for k = 0, MAP_HALF_DOTS - 1 do
	lines({{-0.006, 0, 0.006, 0}}, LW * 0.8, slot("MAP_H" .. k), nil, nil, true)
end

---------------------------------------------------------------- own aircraft (turns in north-up)
do
	local s = slot("MAP_OWN")
	local p, c = turning("MAP_OWN")
	lines(polyline({{0, 0.06}, {0.045, -0.05}, {0, -0.02}, {-0.045, -0.05}}, true), LW, s, p, c, true)
	lines({{0, 0.06, 0, 0.14}}, LW * 0.75, s, p, c, true)
end

---------------------------------------------------------------- runways / airfields
for i = 1, MAP_RWY_MAX do
	local prefix = "MAP_R" .. i
	local s = slot(prefix, 0.5, 2.5)
	lines(polyline({{-0.018, -0.085}, {0.018, -0.085}, {0.018, 0.085}, {-0.018, 0.085}}, true), LW, s,
		{PX .. prefix .. "_A", PX .. prefix .. "_V"},
		{{"rotate_using_parameter", 0, 1}, {"parameter_in_range", 1, 0.5, 1.5}}, true)
	local p, c = shown_when(PX .. prefix .. "_V", 1.5, 2.5)
	lines(ngon(4, 0.04), LW, s, p, c, true)
	local NS = 0.75
	name_chars(prefix .. "_C", -(MAP_NAME_LEN * CW * NS) / 2, 0.135, s, NS)
end

---------------------------------------------------------------- route: waypoints (circle, last digit) and leg dots
for i = 1, NAV_MAX do
	local s = slot("MAP_W" .. i)
	lines(ngon(8, 0.03), LW, s, nil, nil, true)
	local g = gate("MAP_W" .. i .. "_LV", 0.5, 1.5, s)
	fnumber("%.0f", PX .. "MAP_W" .. i .. "_LD", 0.075, 0, "C", g, 0.8)
end
for i = 1, (NAV_MAX - 1) * MAP_LEG_DOTS do
	lines({{-0.008, 0, 0.008, 0}}, LW * 1.2, slot("MAP_D" .. i), nil, nil, true)
end

---------------------------------------------------------------- lines built from short pieces
local function pieces(prefix, count, w)
	for k = 1, count do
		local s = slot(prefix .. k)
		local p, c = turning(prefix .. k)
		-- (a little longer than the spacing, so the pieces join up)
		lines({{0, -MAP_SEG_LEN * 0.52, 0, MAP_SEG_LEN * 0.52}}, w, s, p, c, true)
	end
end
pieces("MAP_SL", SP_MAP_SEGS, LW * 0.6)          -- between steerpoints
pieces("MAP_CL", MAP_LINE_SEGS, LW * 1.35)       -- course to the selected point (heavy)
pieces("MAP_HL", MAP_LINE_SEGS, LW * 0.75)       -- to the home airfield (dashed)

---------------------------------------------------------------- steerpoints / mark points: square and number
for i = 1, SP_MAP_N do
	local prefix = "MAP_S" .. i
	local s = slot(prefix, 0.5, 2.5)
	local h = SP_MAP_HALF
	lines(polyline({{-h, -h}, {h, -h}, {h, h}, {-h, h}}, true), LW, s, nil, nil, true)
	local g = h * 1.7                           -- V = 2: the CDU's selected steerpoint
	local p, c = shown_when(PX .. prefix .. "_V", 1.5, 2.5)
	lines(polyline({{-g, -g}, {g, -g}, {g, g}, {-g, g}}, true), LW, s, p, c, true)
	local lv = gate(prefix .. "_LV", 0.5, 1.5, s)
	fnumber("%.0f", PX .. prefix .. "_N", -0.095, 0, "C", lv, 0.8)      -- left of the square (route numbers are right)
end

-- the selected point: a diamond round it
lines(ngon(4, 0.085), LW, slot("MAP_SEL"), nil, nil, true)
-- the home airfield: a circle round it
lines(ngon(12, 0.075), LW * 0.75, slot("MAP_HOMEM"), nil, nil, true)

---------------------------------------------------------------- TACAN stations: hexagon, channel below
for i = 1, MAP_TCN_MAX do
	local prefix = "MAP_TS" .. i
	local s = slot(prefix)
	lines(ngon(6, 0.045), LW * 0.8, s, nil, nil, true)
	lines({{-0.006, 0, 0.006, 0}}, LW, s, nil, nil, true)
	local lv = gate(prefix .. "_LV", 0.5, 1.5, s)
	fnumber("%.0fX", PX .. prefix .. "_CH", 0, -0.105, "C", lv, 0.7)
end

---------------------------------------------------------------- top: heading box, lubber mark, range
num("%03.0f", "MAP_HDG_NUM", 0, 1.07, "C", pg)
box(-0.13, 1.015, 0.13, 1.125, pg, nil, nil, LW * 0.7)
lines(polyline({{-0.035, 1.012}, {0.035, 1.012}, {0, 0.968}}, true), LW * 0.7, gate("MAP_NORTH", -0.5, 0.5), nil, nil, true)
do
	local whole, half = gate("MAP_RNG_HALF", -0.5, 0.5), gate("MAP_RNG_HALF", 0.5, 1.5)
	num("%.0f", "MAP_RNG", 1.15 - 2.5 * C, 1.07, "R", whole)
	num("%.1f", "MAP_RNG", 1.15 - 2.5 * C, 1.07, "R", half)
	str("NM", 1.15, 1.07, "R", pg)
end

---------------------------------------------------------------- top left: the selected point
do
	local x, y1, y2, y3 = -1.16, 1.07, 0.95, 0.83
	local any = gate("MAP_SEL_KIND", 0.5, 3.5)
	for kind, word in ipairs({"WP", "SP", "MK"}) do
		str(word, x, y1, "L", gate("MAP_SEL_KIND", kind - 0.5, kind + 0.5))
	end
	num("%.0f", "MAP_SEL_NUM", x + 3 * C, y1, "L", any)
	num("%03.0f", "MAP_SEL_BRG", x, y2, "L", any)
	num("%.1f", "MAP_SEL_NM", x + 4 * C, y2, "L", any)
	local timed = gate("MAP_SEL_TV", 0.5, 1.5, any)
	num("%.0f", "MAP_SEL_MIN", x + 2 * C, y3, "R", timed)
	str(":", x + 2.5 * C, y3, "C", timed)
	num("%02.0f", "MAP_SEL_SEC", x + 3 * C, y3, "L", timed)
	str("--:--", x, y3, "L", gate("MAP_SEL_TV", -0.5, 0.5, any))
end

---------------------------------------------------------------- bottom left: ground speed and wind
do
	local g = gate("MAP_AIR", 0.5, 1.5)
	str("GS", -1.16, -0.93, "L", g)    -- knots
	num("%.0f", "MAP_GS", -1.16 + 5 * C, -0.93, "L", g)
	str("WIND", -1.16, -1.06, "L", g)
	num("%03.0f", "MAP_WDIR", -1.16 + 5 * C, -1.06, "L", g)
	str("/", -1.16 + 8.5 * C, -1.06, "C", g)
	num("%.0f", "MAP_WKT", -1.16 + 9 * C, -1.06, "L", g)
end

---------------------------------------------------------------- bottom right: home airfield, tuned TACAN
do
	local g = gate("MAP_HOME", 0.5, 1.5)
	str("HOME", 1.16 - (MAP_NAME_LEN + 1) * C, -0.66, "R", g)
	name_chars("MAP_HOME_C", 1.16 - MAP_NAME_LEN * C, -0.66, g, K)
	num("%03.0f", "MAP_HOME_BRG", 1.16 - 6 * C, -0.79, "R", g)
	num("%.1f", "MAP_HOME_NM", 1.16, -0.79, "R", g)
end
if MAP_HAS_TCN_RADIO then
	-- while the TACAN receives (SYSTEM / HUD parameters, as on the NAV page)
	local g = gate("HUD_TCN_SIG", 0.5, 1.5, gate("MAP_DCLT", -0.5, 0.5))
	str("TCN", 1.16 - 13 * C, -0.93, "L", g)
	num("%03.0f", "HUD_TCN_BRG", 1.16 - 6 * C, -0.93, "R", g)
	num("%.1f", "NAV_TCN_NM", 1.16, -0.93, "R", gate("HUD_TCN_DME", 0.5, 1.5, g))
end

---------------------------------------------------------------- messages
str("NO MAP DATA", 0, -0.30, "C", gate("MAP_LINK", -0.5, 0.5))
do
	local ok, bad = gate("MAP_MARK_MSG", 0.5, 1.5), gate("MAP_MARK_MSG", 1.5, 2.5)
	str(MAP_HAS_CDU and "MARK SP" or "MARK MK", 0.10, -0.22, "R", ok)
	num("%.0f", "MAP_MARK_NUM", 0.18, -0.22, "L", ok)
	str("MARK FAILED", 0, -0.22, "C", bad)
end

---------------------------------------------------------------- buttons: orientation / centring show their setting,
-- the on / off ones are boxed while on (the labels themselves: MFD_PAGE_OSB, STORES/indicator/page.lua)
for osb, what in pairs(MAP_OSB) do
	local bx, by = MFD_OSB_XY[osb][1], MFD_OSB_XY[osb][2]
	if what == "ORIENT" or what == "CENTRE" then
		local parm = (what == "ORIENT") and "MAP_NORTH" or "MAP_DEP"
		local words = (what == "ORIENT") and {"H-UP", "N-UP"} or {"CEN", "DEP"}
		for k, word in ipairs(words) do
			str(word, bx, 1.24, "C", gate(parm, k - 1.5, k - 0.5))
		end
	elseif U.BOXED[what] then
		local x = (bx > 0) and 1.24 or -1.24
		local half = (#what - 1) * 0.080 / 2
		local p, c = shown_when(PX .. "MAP_BOX_" .. osb, 0.5, 1.5)
		box(x - CW * U.LABEL_K / 2 - 0.02, by - half - 0.055, x + CW * U.LABEL_K / 2 + 0.02, by + half + 0.055,
			pg, p, c)
	end
end
