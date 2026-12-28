-------------------------------------------------------------------------------
-- MFD ENGINE page - the elements. dofile'd by STORES/indicator/page.lua with ENG_UI = {pg = the page's root,
-- name, finish, lines, polyline, fcreate, fnumber, LW, CW, LABEL_K}. Figures are parameters set by
-- STORES/engine.lua. The same file in the B-1B and F-117A mods (stores_defs.lua ENG_* differ: ENG_COLUMNS gives
-- the main view's dial columns, two or four). Drawn in screen units; the side button labels take the glass
-- beyond about x = +-1.18.
-------------------------------------------------------------------------------
local U = ENG_UI
local pg, LW, CW = U.pg, U.LW, U.CW
local lines, polyline, fcreate, fnumber = U.lines, U.polyline, U.fcreate, U.fnumber
local PX = MAP_PREFIX
local MS = GetScale()
local function P(n) return PX .. "ENG_" .. n end
local SIDES = {"L", "R"}

local function node(parent, x, y, params, controllers)
	local e = CreateElement "ceSimple"
	e.name = U.name("eng")
	e.init_pos = {x, y}
	return U.finish(e, parent, params, controllers)
end
local function gate(n, lo, hi, parent)
	return node(parent or pg, 0, 0, {P(n)}, {{"parameter_in_range", 0, lo, hi}})
end
local function when(n, v, parent) return gate(n, v - 0.5, v + 0.5, parent) end
local function on(n, parent) return gate(n, 0.5, 1.5, parent) end
local function str(s, x, y, parent, k, al) return fcreate(s, x, y, al or "C", parent or pg, nil, nil, k) end
local function num(fmt, n, x, y, parent, k, al) return fnumber(fmt, P(n), x, y, al or "C", parent or pg, k) end
local function frame(x0, y0, x1, y1, parent, w)
	return lines(polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true), w or LW, parent or pg, nil, nil, true)
end
-- a flashing box while the parameter is 1
local function box(x, y, hw, hh, n, parent) frame(x - hw, y - hh, x + hw, y + hh, on(n, parent)) end
local function ray(x, y, deg, r0, r1)             -- radial segment, degrees clockwise from the top
	local s, c = math.sin(math.rad(deg)), math.cos(math.rad(deg))
	return {x + r0 * s, y + r0 * c, x + r1 * s, y + r1 * c}
end
local function turning(parent, x, y, parm, segs, w)
	local e = node(parent, x, y, {parm}, {{"rotate_using_parameter", 0, 1}})
	lines(segs, w, e, nil, nil, true)
end
local STATES = {[0] = "OFF", "START", "STOP", "IDLE", "RUN", "MIL", "AB"}
local function state_word(side, x, y, parent, k)
	for v, s in pairs(STATES) do str(s, x, y, when("STATE_" .. side, v, parent), k) end
end
-- "FF PPH" / "FF KGH" and the like: one text per unit
local function by_unit(lb, kg, x, y, parent, al, k)
	str(lb, x, y, when("KG", 0, parent), k, al)
	str(kg, x, y, when("KG", 1, parent), k, al)
end

---------------------------------------------------------------- titles
for v, title in pairs({[0] = "ENGINE", "ENGINE TREND", "ENGINE TIMES", "ENGINE LOG", "ENGINE CRUISE",
                       "ENGINE START", "ENGINE SYSTEMS", "ENGINE"}) do
	str(title, 0, 1.15, when("VIEW", v))
end

---------------------------------------------------------------- main view: dials and three rows
do
	local t = when("VIEW", 0)
	local C = ENG_LAYOUT
	local R = C.R
	local many = ENG_PER_SIDE > 1
	for side, gx in pairs(C.GEN_X) do
		str("GEN OUT", gx, C.GEN_Y, on("A_GEN_" .. side, t))
		box(gx, C.GEN_Y, 0.27, 0.058, "A_GEN_" .. side, t)
	end
	for _, col in ipairs(ENG_COLUMNS) do
		local x, side = col.x, col.side
		str(col.name, x, C.NAME_Y, t)
		for _, d in ipairs({{y = C.RPM_Y, n = "RPM", top = ENG_RPM_TOP, limit = ENG_RPM_LIMIT},
		                    {y = C.TIT_Y, n = "TIT", top = ENG_TIT_TOP, limit = ENG_TIT_LIMIT}}) do
			local arc, ticks = {}, {}
			for k = 0, 29 do
				local a, b = -135 + k * 9, -135 + (k + 1) * 9
				arc[#arc + 1] = {x + R * math.sin(math.rad(a)), d.y + R * math.cos(math.rad(a)),
				                 x + R * math.sin(math.rad(b)), d.y + R * math.cos(math.rad(b))}
			end
			for k = 0, 4 do ticks[#ticks + 1] = ray(x, d.y, -135 + k * 67.5, R * 0.85, R) end
			lines(arc, LW * 0.8, t, nil, nil, true)
			lines(ticks, LW * 0.8, t, nil, nil, true)
			lines({ray(x, d.y, -135 + 270 * d.limit / d.top, R * 0.79, R * 1.13)}, LW * 2.1, t, nil, nil, true)
			turning(t, x, d.y, P(d.n .. "A_" .. side), {{0, 0, 0, R * 0.91}}, LW * 1.25)
			turning(t, x, d.y, P("PK" .. d.n .. "A_" .. side), {{0, R * 1.02, 0, R * 1.14}}, LW * 0.8)
			if d.n == "RPM" then                           -- the bug: a V outside the dial
				turning(gate("BUG", 0.5, 1000, t), x, d.y, P("BUGA"),
					{{0, R * 1.03, -0.035, R * 1.03 + 0.06}, {0, R * 1.03, 0.035, R * 1.03 + 0.06},
					 {-0.035, R * 1.03 + 0.06, 0.035, R * 1.03 + 0.06}}, LW * 0.8)
			end
			num("%.0f", d.n .. "_" .. side, x, d.y - C.VAL_DY, t, C.VAL_K)
			num("PK %.0f", "PK" .. d.n .. "_" .. side, x, d.y - C.PK_DY, t, C.PK_K)
			box(x, d.y - C.VAL_DY, C.BOX_HW, 0.058, "A_" .. d.n .. "_" .. side, t)
		end
		num("%.0f", (many and "FFE_" or "FF_") .. side, x, -0.40, t)
		num("%.0f", "OIL_" .. side, x, -0.55, t)
		box(x, -0.55, C.BOX_HW + 0.03, 0.058, "A_OIL_" .. side, t)
		state_word(side, x, -0.70, t)
	end
	str("RPM %", 0, C.RPM_Y, t)
	num("BUG %.0f", "BUG", 0, C.RPM_Y - 0.14, gate("BUG", 0.5, 1000, t), 0.8)
	str("FTIT C", 0, C.TIT_Y, t)
	by_unit("FF PPH", "FF KGH", 0, -0.40, t)
	str("OIL PSI", 0, -0.55, t)
	str("STATE", 0, -0.70, t)
	num("TOTAL FF %.0f", "TOTFF", 0.27, -0.85, t, nil, "R")
	by_unit("PPH", "KGH", 0.33, -0.85, t, "L")
	-- the hydraulic rows are on SYS: a pressure low says so here
	local h = on("A_HYDANY", t)
	str("HYD PRESS", 0, -0.975, h)
	frame(-0.36, -1.030, 0.36, -0.920, h)
	str("SPLIT", -0.40, -1.10, on("SPLIT", t))
	for _, s in ipairs({{"RPM", "RPM", -0.12}, {"TIT", "FTIT", 0.14}, {"FF", "FF", 0.36}}) do
		str(s[2], s[3], -1.10, on("SPLIT_" .. s[1], t))
	end
end

-- the two-column views: left / right (B-1B: engines 1-2 / 3-4)
local function side_heads(t, xl, xr, y)
	str(ENG_SIDE_NAME.L, xl, y, t)
	str(ENG_SIDE_NAME.R, xr, y, t)
end

---------------------------------------------------------------- BIG: large figures
do
	local t = when("VIEW", ENG_VIEWS.BIG)
	local X = {L = -0.58, R = 0.58}
	side_heads(t, X.L, X.R, 0.90)
	for _, side in ipairs(SIDES) do
		local x = X[side]
		for _, r in ipairs({{0.55, "RPM_", "A_RPM_"}, {0.05, "TIT_", "A_TIT_"}, {-0.45, "FF_"}}) do
			num("%.0f", r[2] .. side, x, r[1], t, 2.2)
			if r[3] then box(x, r[1], 0.40, 0.14, r[3] .. side, t) end
		end
		state_word(side, x, -0.75, t, 1.2)
	end
	str("RPM", 0, 0.55, t)
	num("BUG %.0f", "BUG", 0, 0.40, gate("BUG", 0.5, 1000, t), 0.8)
	str("FTIT", 0, 0.05, t)
	by_unit("PPH", "KGH", 0, -0.45, t)
	num("TOTAL FF %.0f", "TOTFF", 0.27, -0.98, t, nil, "R")
	by_unit("PPH", "KGH", 0.33, -0.98, t, "L")
end

---------------------------------------------------------------- TRND: the last minutes of RPM and temperature
do
	local t = when("VIEW", ENG_VIEWS.TRND)
	local W = ENG_TREND_BOX
	for _, g in ipairs(ENG_TREND_GRAPHS) do
		frame(W.x0 - 0.04, g.y0 - 0.04, W.x1 + 0.04, g.y1 + 0.04, t, LW * 0.5)
		str(g.title, W.x0 - 0.04, g.y1 + 0.13, t, 0.85, "L")
		-- the present values, and the scale at the left
		num(ENG_SIDE_NAME.L .. " %.0f", g.now .. "L", 0.20, g.y1 + 0.13, t, 0.85, "L")
		num(ENG_SIDE_NAME.R .. " %.0f", g.now .. "R", 0.66, g.y1 + 0.13, t, 0.85, "L")
		num("%.0f", "TR_" .. g.key .. "_HI", W.x0 - 0.07, g.y1, t, 0.75, "R")
		num("%.0f", "TR_" .. g.key .. "_LO", W.x0 - 0.07, g.y0, t, 0.75, "R")
		for i = 1, ENG_TREND_N do
			for _, side in ipairs(SIDES) do
				local p = P(string.format("TR_%s%s%d_", g.key, side, i))
				local s = node(t, 0, 0, {p .. "X", p .. "Y", p .. "V"}, {
					{"move_left_right_using_parameter", 0, MS},
					{"move_up_down_using_parameter",    1, MS},
					{"parameter_in_range",              2, 0.5, 1.5},
				})
				if side == "L" then lines({{-0.011, 0, 0.011, 0}}, 0.022, s, nil, nil, true)        -- a square
				else lines({{-0.018, -0.018, 0.018, 0.018}, {-0.018, 0.018, 0.018, -0.018}}, LW * 0.5, s, nil, nil, true) end
			end
		end
	end
	local y = -0.97
	-- (one line: the two marks and the time the graphs cover)
	lines({{-0.60, y, -0.55, y}}, 0.05, t, nil, nil, true)
	str(ENG_SIDE_NAME.L, -0.50, y, t, 0.85, "L")
	lines({{0.10, y - 0.03, 0.16, y + 0.03}, {0.10, y + 0.03, 0.16, y - 0.03}}, LW * 0.8, t, nil, nil, true)
	str(ENG_SIDE_NAME.R, 0.21, y, t, 0.85, "L")
	str(string.format("%.0f MIN", ENG_TREND_N * ENG_TREND_S / 60), 0.82, y, t, 0.85)
end

---------------------------------------------------------------- TIME: run times
do
	local t = when("VIEW", ENG_VIEWS.TIME)
	local X = {L = 0.22, R = 0.82}
	side_heads(t, X.L, X.R, 0.80)
	local rows = {{"RUNNING", "RUN"}, {"AT MIL", "MIL"}}
	if ENG_HAS_AB then rows[#rows + 1] = {"AFTERBURNER", "AB"} end
	rows[#rows + 1] = {"OVER RPM", "ORPM"}
	rows[#rows + 1] = {"OVER FTIT", "OTIT"}
	for i, r in ipairs(rows) do
		local y = 0.55 - (i - 1) * 0.24
		str(r[1], -1.05, y, t, nil, "L")
		for _, side in ipairs(SIDES) do
			local x = X[side]
			num("%.0f", "T_" .. r[2] .. "_" .. side .. "_M", x - 0.5 * CW, y, t, nil, "R")
			str(":", x, y, t)
			num("%02.0f", "T_" .. r[2] .. "_" .. side .. "_S", x + 0.5 * CW, y, t, nil, "L")
		end
	end
	str("MIN : SEC", 0, -0.85, t, 0.8)
end

---------------------------------------------------------------- LOG: exceedances, newest first
do
	local t = when("VIEW", ENG_VIEWS.LOG)
	str("NO EXCEEDANCES", 0, 0.20, when("LOG_N", 0, t))
	local any = gate("LOG_N", 0.5, 1000, t)
	for _, h in ipairs({{"TIME", -0.62}, {"ENG", -0.18}, {"WHAT", 0.30}, {"WORST", 0.90}}) do
		str(h[1], h[2], 0.82, any, 0.85)
	end
	for i = 1, ENG_LOG_ROWS do
		local y = 0.60 - (i - 1) * 0.19
		local p = "LOG" .. i
		local row = on(p .. "_ON", t)
		num("%.0f", p .. "_M", -0.62 - 0.5 * CW, y, row, nil, "R")
		str(":", -0.62, y, row)
		num("%02.0f", p .. "_S", -0.62 + 0.5 * CW, y, row, nil, "L")
		str(ENG_SIDE_NAME.L, -0.18, y, when(p .. "_SIDE", 1, row))
		str(ENG_SIDE_NAME.R, -0.18, y, when(p .. "_SIDE", 2, row))
		for k, s in ipairs({"RPM", "FTIT", "LOW OIL", "LOW HYD"}) do str(s, 0.30, y, when(p .. "_KIND", k, row)) end
		num("%.0f", p .. "_VAL", 1.05, y, row, nil, "R")
		str("*", 1.11, y, on(p .. "_NOW", row))
	end
	str("* STILL ACTIVE", 0, -1.00, any, 0.8)
end

---------------------------------------------------------------- CRZ: economy
do
	local t = when("VIEW", ENG_VIEWS.CRZ)
	local XL, XV, XU = -0.95, 0.45, 0.53
	local function row(y, label, parent) str(label, XL, y, parent, nil, "L") end
	row(0.75, "FUEL", t)
	num("%.0f", "CRZ_TOT", XV, 0.75, t, nil, "R")
	by_unit("LB", "KG", XU, 0.75, t, "L")
	row(0.52, "FLOW", t)
	num("%.0f", "TOTFF", XV, 0.52, t, nil, "R")
	by_unit("PPH", "KGH", XU, 0.52, t, "L")
	for i, side in ipairs(SIDES) do
		local y = 0.52 - i * 0.19
		str("  " .. ENG_SIDE_NAME[side], XL, y, t, nil, "L")
		num("%.0f", "FF_" .. side, XV, y, t, nil, "R")
	end
	local eco = on("CRZ_ECO_V", t)
	by_unit("NM/1000 LB", "NM/1000 KG", XL, -0.14, eco, "L")
	num("%.1f", "CRZ_ECO", XV, -0.14, eco, nil, "R")
	local rng = on("CRZ_RNG_V", t)
	row(-0.37, "RANGE", rng)
	num("%.0f", "CRZ_RNG", XV, -0.37, rng, nil, "R")
	str("NM", XU, -0.37, rng, nil, "L")
	local ttb = on("CRZ_TTB_V", t)
	row(-0.60, "TO BINGO", ttb)
	num("%.0f", "CRZ_TTB", XV, -0.60, ttb, nil, "R")
	str("MIN", XU, -0.60, ttb, nil, "L")
	str("RANGE AND TIME NEED FLYING SPEED", 0, -0.90, when("CRZ_RNG_V", 0, t), 0.75)
end

---------------------------------------------------------------- STRT: start-up
do
	local t = when("VIEW", ENG_VIEWS.STRT)
	local X = {L = -0.58, R = 0.58}
	side_heads(t, X.L, X.R, 0.90)
	for _, side in ipairs(SIDES) do
		local x = X[side]
		num("%.0f", "RPM_" .. side, x, 0.60, t, 2.2)
		box(x, 0.60, 0.40, 0.14, "A_RPM_" .. side, t)
		num("%.0f", "TIT_" .. side, x, 0.18, t, 1.6)
		box(x, 0.18, 0.34, 0.11, "A_TIT_" .. side, t)
		num("OIL %.0f", "OIL_" .. side, x, -0.12, t)
		state_word(side, x, -0.34, t, 1.2)
	end
	str("RPM", 0, 0.60, t)
	str("FTIT", 0, 0.18, t)
	str("NEXT", 0, -0.66, t, 0.85)
	for k, s in pairs(ENG_START_CUES) do str(s, 0, -0.84, when("CUE", k, t)) end
	frame(-1.05, -0.94, 1.05, -0.74, t, LW * 0.6)
end

---------------------------------------------------------------- SYS: hydraulics, oil, nozzles, generators
do
	local t = when("VIEW", ENG_VIEWS.SYS)
	local X = {L = 0.22, R = 0.82}
	side_heads(t, X.L, X.R, 0.80)
	local rows = {{ENG_HYD_LABEL, "HYD_", "A_HYD_"}, {"OIL PSI", "OIL_", "A_OIL_"}, {"NOZ %", "NOZ_"}}
	for i, r in ipairs(rows) do
		local y = 0.52 - (i - 1) * 0.26
		str(r[1], -1.05, y, t, nil, "L")
		for _, side in ipairs(SIDES) do
			num("%.0f", r[2] .. side, X[side], y, t)
			if r[3] then box(X[side], y, 0.22, 0.062, r[3] .. side, t) end
		end
	end
	str("GENERATOR", -1.05, -0.26, t, nil, "L")
	for _, side in ipairs(SIDES) do
		str("ON", X[side], -0.26, when("GEN_" .. side, 1, t))
		str("OUT", X[side], -0.26, when("GEN_" .. side, 0, t))
		box(X[side], -0.26, 0.22, 0.062, "A_GEN_" .. side, t)
	end
	if ENG_HYD3_PARAM then
		str("HYD UTL", -1.05, -0.52, t, nil, "L")
		num("%.0f", "HYD3", X.L, -0.52, t)
	end
	str("PRESSURES AND NOZZLES ARE ESTIMATES", 0, -0.90, t, 0.75)
end

---------------------------------------------------------------- the units button, and a box round the open view's
do
	local K, VSTEP = U.LABEL_K, 0.080
	for osb, what in pairs(ENG_OSB) do
		local bx, by = MFD_OSB_XY[osb][1], MFD_OSB_XY[osb][2]
		local top = math.abs(by) > 1.35
		local x = top and bx or ((bx > 0) and 1.24 or -1.24)
		if what == "UNIT" then
			for v, word in pairs({[0] = "LB", "KG"}) do
				for i = 1, #word do str(word:sub(i, i), x, by + VSTEP / 2 - (i - 1) * VSTEP, when("KG", v), K) end
			end
		elseif ENG_VIEWS[what] then
			local g = when("VIEW", ENG_VIEWS[what])
			local label = MFD_PAGE_OSB[MFD_PAGE_ENG][osb]
			if top then
				local hw = #label * CW * K / 2 + 0.02
				frame(x - hw, 1.185, x + hw, 1.295, g)
			else
				local half = (#label - 1) * VSTEP / 2
				frame(x - CW * K / 2 - 0.02, by - half - 0.050, x + CW * K / 2 + 0.02, by + half + 0.050, g)
			end
		end
	end
end
