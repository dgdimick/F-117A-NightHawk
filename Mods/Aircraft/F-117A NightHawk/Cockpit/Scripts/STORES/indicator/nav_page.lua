-------------------------------------------------------------------------------
-- MFD NAV page - the elements. dofile'd by STORES/indicator/page.lua with NAV_UI = {pg = the page's root,
-- name, finish, lines, polyline, fcreate, fnumber, LW, CW, LABEL_K}. Figures are parameters set by
-- STORES/nav.lua. The same file in the B-1B and F-117A mods (MAP_PREFIX differs).
-- Drawn in screen units, kept uncluttered: the mode, the destination, one line of steering figures and one cue
-- (something to do, else the turn). Below: ROUTE / OFF the route table, RETURN a list of steering and arrival
-- figures, LANDING an approach display; INFO replaces those two with the airfield's details. A radio's line
-- shows only while that radio is on. Figures that are not available are left out rather than dashed.
-- A bezel button is labelled only in the modes where it does something. The side labels take the glass beyond
-- about x = +-1.18, so the page stays inside +-1.14.
-------------------------------------------------------------------------------
local U = NAV_UI
local pg, LW, CW = U.pg, U.LW, U.CW
local lines, polyline, fcreate, fnumber = U.lines, U.polyline, U.fcreate, U.fnumber
local PX = MAP_PREFIX
local MS = GetScale()
local function P(n) return PX .. "NAVP_" .. n end

local function node(parent, x, y, params, controllers)
	local e = CreateElement "ceSimple"
	e.name = U.name("nv")
	e.init_pos = {x, y}
	return U.finish(e, parent, params, controllers)
end
local function gate(parm, lo, hi, parent)
	return node(parent or pg, 0, 0, {parm}, {{"parameter_in_range", 0, lo, hi}})
end
local function when(n, v, parent) return gate(P(n), v - 0.5, v + 0.5, parent) end
local function on(n, parent) return gate(P(n), 0.5, 1.5, parent) end
local function str(s, x, y, al, parent, k) return fcreate(s, x, y, al, parent or pg, nil, nil, k) end
local function num(fmt, n, x, y, al, parent, k) return fnumber(fmt, P(n), x, y, al, parent or pg, k) end
local function L(list, w, parent, params, controllers) return lines(list, w or LW, parent or pg, params, controllers, true) end
local function frame(x0, y0, x1, y1, parent, w)
	return L(polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true), w or LW * 0.8, parent)
end

---------------------------------------------------------------- header
for mode, title in pairs({[0] = "NAV", "ROUTE", "RETURN", "LANDING", "NAV OFF"}) do
	local g = when("MODE", mode)
	str(title, 0, 1.075, "C", g)
	local hw = #title * CW / 2 + 0.05
	frame(-hw, 1.015, hw, 1.135, g)
end
local way, field = when("KIND", 1), when("KIND", 2)
str("WP", -0.04, 0.93, "R", way)
num("%.0f", "WPNUM", 0.04, 0.93, "L", way)
str("AIRFIELD", 0, 0.93, "C", when("NAMED", 0, field))
-- the name, centred: the letters slide left by half a character for each letter (NAMELEN)
local named = node(field, 0, 0, {P("NAMELEN")}, {{"move_left_right_using_parameter", 0, -0.5 * CW * MS}})
for k = 1, NAV_NAME_LEN do
	for c = 1, #MAP_NAME_CHARS do
		local g = gate(P("C" .. k), c - 0.5, c + 0.5, named)
		str(MAP_NAME_CHARS:sub(c, c), (k - 0.5) * CW, 0.93, "C", g)
	end
end
str("NO DESTINATION", 0, 0.93, "C", when("KIND", 0))

local body = when("INFO", 0)                     -- everything INFO replaces
for _, mode in ipairs({{-0.5, 1.5}, {2.5, 4.5}}) do          -- (RETURN lists these below)
	local have = gate(P("KIND"), 0.5, 2.5, gate(P("MODE"), mode[1], mode[2], body))
	num("BRG %03.0f", "BRG", -0.68, 0.74, "C", have)
	num("%.1f NM", "DIST", 0, 0.74, "C", have)
	num("%.0f MIN", "MIN", 0.68, 0.74, "C", on("TV", have))
end
-- one cue: something to do, otherwise which way to turn
for k, s in pairs({[2] = "NO ACTIVE WAYPOINT", [4] = "SELECT LANDING MODE", [5] = "LOWER GEAR", [6] = "FLAPS DOWN",
                   [7] = "LINE UP", [8] = "TOO HIGH", [9] = "TOO LOW", [11] = "SELECT NAV: MODE",
                   [12] = "NO ROUTE DATA", [13] = "NO APPROACH DATA YET"}) do
	str(s, 0, 0.55, "C", when("HINT", k, body))
end
for _, k in ipairs({1, 3, 10}) do
	local g = when("HINT", k, body)
	num("<< TURN %.0f", "TURNDEG", 0, 0.55, "C", when("TURN", 1, g))
	num("TURN %.0f >>", "TURNDEG", 0, 0.55, "C", when("TURN", 2, g))
end
-- this one also shows over INFO
do
	local g = when("HINT", 16)
	str("MINIMUMS", 0, 0.55, "C", g, 1.3)
	local hw = 8 * CW * 1.3 / 2 + 0.05
	frame(-hw, 0.475, hw, 0.625, g, LW)
end

---------------------------------------------------------------- ROUTE (also OFF, and while the mode is unknown)
for _, mode in ipairs({{-0.5, 1.5}, {3.5, 4.5}}) do
	local t = gate(P("MODE"), mode[1], mode[2])
	local X = {-0.80, -0.40, 0.08, 0.50, 1.09}              -- right edges of the columns
	for i, h in ipairs({"WP", "BRG", "NM", "MIN", "FUEL LB"}) do str(h, X[i], 0.29, "R", t) end
	for i = 1, NAV_MAX do
		local y = 0.12 - (i - 1) * 0.15
		local row = on("ON" .. i, t)
		num("%.0f", "NUM" .. i, X[1], y, "R", row)
		num("%03.0f", "BRG" .. i, X[2], y, "R", row)
		num("%.1f", "NM" .. i, X[3], y, "R", row)
		local timed = on("TV" .. i, row)
		num("%.0f", "MIN" .. i, X[4], y, "R", timed)
		num("%.0f", "LB" .. i, X[5], y, "R", timed)
		frame(-1.13, y - 0.068, 1.13, y + 0.068, on("CUR" .. i, row))
	end
	local tot = on("TOT_V", t)
	str("TOTAL", -1.12, -0.76, "L", tot)
	num("%.1f", "TOT_NM", X[3], -0.76, "R", tot)
	num("%.0f", "TOT_MIN", X[4], -0.76, "R", on("TOT_TV", tot))
end

-- wind on the approach course: "HEAD 8  XWIND 3 R"
local function wind_line(y, parent)
	local g = on("WIND_V", parent)
	str("HEAD", -0.62, y, "L", when("TAIL", 0, g))
	str("TAIL", -0.62, y, "L", when("TAIL", 1, g))
	num("%.0f", "HEAD", -0.62 + 5 * CW, y, "L", g)
	str("XWIND", 0.04, y, "L", g)
	num("%.0f", "XWIND", 0.04 + 8 * CW, y, "R", g)
	str("L", 0.04 + 9 * CW, y, "L", when("XSIDE", 1, g))
	str("R", 0.04 + 9 * CW, y, "L", when("XSIDE", 2, g))
end

---------------------------------------------------------------- RETURN
do
	local t = when("MODE", 2, body)
	local XL, XV, XU = -0.85, 0.40, 0.50           -- labels, right edge of the values, units
	local function row(y, label, unit, parent)
		str(label, XL, y, "L", parent)
		if unit then str(unit, XU, y, "L", parent) end
	end
	local have = gate(P("KIND"), 0.5, 2.5, t)
	row(0.33, "BEARING", nil, have)
	num("%03.0f", "BRG", XV, 0.33, "R", have)
	row(0.15, "DISTANCE", "NM", have)
	num("%.1f", "DIST", XV, 0.15, "R", have)
	local timed = on("TV", have)
	row(-0.03, "TIME", "MIN", timed)
	num("%.0f", "MIN", XV, -0.03, "R", timed)
	row(-0.21, "FUEL THERE", "LB", timed)
	num("%.0f", "ARRLB", XV, -0.21, "R", timed)
	-- the runway's two ends, the one in use boxed; a course set by hand instead
	local auto = when("MAN", 0, on("RWY_V", t))
	row(-0.42, "RUNWAY", nil, auto)
	num("%03.0f", "RWY_A", XV - 5 * CW, -0.42, "R", auto)
	str("/", XV - 4 * CW, -0.42, "C", auto)
	num("%03.0f", "RWY_B", XV, -0.42, "R", auto)
	frame(XV - 8 * CW - 0.025, -0.487, XV - 5 * CW + 0.025, -0.353, when("RWY_SEL", 1, auto), LW)
	frame(XV - 3 * CW - 0.025, -0.487, XV + 0.025, -0.353, when("RWY_SEL", 2, auto), LW)
	local man = on("MAN", t)
	row(-0.42, "COURSE", "MAN", man)
	num("%03.0f", "CRS", XV, -0.42, "R", man)
	wind_line(-0.60, t)
end

---------------------------------------------------------------- LANDING
do
	local t = when("MODE", 3, body)
	local cy, H = -0.10, NAV_APP_HALF
	frame(-H - 0.05, cy - H - 0.05, H + 0.05, cy + H + 0.05, t)
	local marks = {}
	for _, f in ipairs({-1, -0.5, 0.5, 1}) do
		marks[#marks + 1] = {f * H, cy - 0.025, f * H, cy + 0.025}
		marks[#marks + 1] = {-0.025, cy + f * H, 0.025, cy + f * H}
	end
	L(marks, LW * 0.7, t)
	L(polyline({{-0.12, cy}, {-0.04, cy}, {0, cy - 0.04}, {0.04, cy}, {0.12, cy}}), LW, t)
	local lat = node(on("LAT_V", t), 0, cy, {P("LAT_X")}, {{"move_left_right_using_parameter", 0, MS}})
	L({{0, -H, 0, H}}, LW * 1.5, lat)
	local gsn = node(on("GS_V", t), 0, cy, {P("GS_Y")}, {{"move_up_down_using_parameter", 0, MS}})
	L({{-H, 0, H, 0}}, LW * 1.5, gsn)
	str("ILS", 0, -0.65, "C", when("SRC", 1, t))
	str("ESTIMATE", 0, -0.65, "C", when("SRC", 2, t))
	local XL, XR = -1.12, 1.12
	local crs = on("CRS_V", t)
	str("CRS", XL, 0.34, "L", crs)
	num("%03.0f", "CRS", XL, 0.21, "L", crs)
	str("MAN", XL + 3.5 * CW, 0.21, "L", on("MAN", crs))
	str("IAS", XL, 0.02, "L", t)
	num("%.0f", "IAS", XL, -0.11, "L", t)
	str("APP", XL, -0.26, "L", t)
	num("%.0f", "APP", XL, -0.39, "L", t)
	str("V/S", XL, -0.54, "L", t)
	num("%.0f", "VS", XL, -0.67, "L", t)
	str("RALT", XR, 0.34, "R", t)
	num("%.0f", "RALT", XR, 0.21, "R", t)
	str("MIN", XR, 0.02, "R", t)
	num("%.0f", "MINS", XR, -0.11, "R", gate(P("MINS"), 0.5, 100000, t))
	str("OFF", XR, -0.11, "R", gate(P("MINS"), -0.5, 0.5, t))
	str("GEAR", XR, -0.26, "R", t)
	str("FLAPS", XR, -0.54, "R", t)
	for _, s in ipairs({{"ST_GEAR", -0.39}, {"ST_FLAPS", -0.67}}) do
		for k, word in pairs({[0] = "UP", "MOVE", "DOWN"}) do
			str(word, XR, s[2], "R", gate(PX .. s[1], k - 0.5, k + 0.5, t))
		end
	end
	wind_line(-0.79, t)
end
-- RETURN shows the decision height too (LANDING has it beside the approach display)
do
	local t = when("MODE", 2, body)
	str("MINIMUMS", -0.85, -0.76, "L", t)
	num("%.0f", "MINS", 0.40, -0.76, "R", gate(P("MINS"), 0.5, 100000, t))
	str("FT", 0.50, -0.76, "L", gate(P("MINS"), 0.5, 100000, t))
	str("OFF", 0.40, -0.76, "R", gate(P("MINS"), -0.5, 0.5, t))
end

---------------------------------------------------------------- INFO: the airfield
do
	local t = on("INFO")
	local XL, XV, XU = -0.90, 0.52, 0.60
	str("NO AIRFIELD DATA", 0, 0.15, "C", when("I_OK", 0, t))
	local function row(y, label, unit, parent)
		str(label, XL, y, "L", parent)
		if unit then str(unit, XU, y, "L", parent) end
	end
	local rw = on("RWY_V", t)
	row(0.36, "RUNWAY", nil, rw)
	num("%03.0f", "RWY_A", XV - 4 * CW, 0.36, "R", rw)
	str("/", XV - 3.5 * CW, 0.36, "C", rw)
	num("%03.0f", "RWY_B", XV, 0.36, "R", rw)
	for _, r in ipairs({{0.19, "LENGTH", "I_LEN", "%.0f", "FT"}, {0.02, "ELEVATION", "I_ELEV", "%.0f", "FT"},
	                    {-0.15, "TOWER VHF", "I_VHF", "%.3f"}, {-0.32, "TOWER UHF", "I_UHF", "%.3f"},
	                    {-0.49, "TACAN", "I_TCN", "%.0fX"}}) do
		local g = on(r[3] .. "_V", t)
		row(r[1], r[2], r[5], g)
		num(r[4], r[3], XV, r[1], "R", g)
	end
	for i = 1, 2 do                              -- each ILS with its approach course
		local y = -0.66 - (i - 1) * 0.15
		local g = on("I_ILS" .. i .. "_V", t)
		str("ILS", XL, y, "L", g)
		num("%03.0f", "I_ILS" .. i .. "_CRS", XL + 7 * CW, y, "R", g)
		num("%.2f", "I_ILS" .. i, XV, y, "R", g)
	end
end

---------------------------------------------------------------- radios (a line only while that radio is on)
if NAV_HAS_ILS then
	local function g(parm, lo, hi, parent) return gate(PX .. parm, lo, hi, parent) end
	local radios = when("INFO", 0)
	local y = -0.94
	local t = g("HUD_TCN_ON", 0.5, 1.5, radios)
	str("TACAN", -1.12, y, "L", t)
	fnumber("%03.0f", PX .. "TCN_CH", -0.66, y, "L", t)
	str("X", -0.43, y, "L", g("TCN_Y", -0.5, 0.5, t))
	str("Y", -0.43, y, "L", g("TCN_Y", 0.5, 1.5, t))
	str("NO SIGNAL", -0.20, y, "L", g("HUD_TCN_SIG", -0.5, 0.5, t))
	local sig = g("HUD_TCN_SIG", 0.5, 1.5, t)
	fnumber("BRG %03.0f", PX .. "HUD_TCN_BRG", -0.20, y, "L", sig)
	fnumber("%.1f NM", PX .. "NAV_TCN_NM", 1.12, y, "R", g("HUD_TCN_DME", 0.5, 1.5, sig))
	y = -1.07
	t = g("HUD_ILS_ON", 0.5, 1.5, radios)
	str("ILS", -1.12, y, "L", t)
	fnumber("%06.2f", PX .. "ILS_MHZ", -0.74, y, "L", t)
	str("NO SIGNAL", -0.20, y, "L", g("HUD_ILS_SIG", -0.5, 0.5, t))
	sig = g("HUD_ILS_SIG", 0.5, 1.5, t)
	str("IN RANGE", -0.20, y, "L", g("HUD_ILS_LOC", -0.5, 0.5, sig))
	str("ON BEAM", -0.20, y, "L", g("HUD_ILS_LOC", 0.5, 1.5, sig))
	fnumber("%.1f NM", PX .. "NAV_ILS_NM", 1.12, y, "R", g("HUD_ILS_DME", 0.5, 1.5, sig))
	str("SPD HOLD", 1.12, 1.075, "R", g("AP_SPD", 0.5, 1.5))
end

---------------------------------------------------------------- button labels, each only where it works
do
	local K, VSTEP = U.LABEL_K, 0.080
	local ROUTE, ARRIVE = {0.5, 1.5}, {1.5, 3.5}
	local function label(word, osb, parent, boxed)
		local bx, by = MFD_OSB_XY[osb][1], MFD_OSB_XY[osb][2]
		if math.abs(by) > 1.35 then                  -- top row: written across
			str(word, bx, (by > 0) and 1.24 or -1.24, "C", parent, K)
			return
		end
		local x = (bx > 0) and 1.24 or -1.24
		local top = by + (#word - 1) * VSTEP / 2
		for i = 1, #word do str(word:sub(i, i), x, top - (i - 1) * VSTEP, "C", parent, K) end
		if boxed then
			frame(x - CW * K / 2 - 0.02, top - (#word - 1) * VSTEP - 0.055, x + CW * K / 2 + 0.02, top + 0.055,
				gate(P("BOX_" .. boxed), 0.5, 1.5, parent), LW)
		end
	end
	local route, arrive = gate(P("MODE"), ROUTE[1], ROUTE[2]), gate(P("MODE"), ARRIVE[1], ARRIVE[2])
	for osb, what in pairs(NAV_OSB) do
		if what == "MODE" then label("MODE", osb, pg)
		elseif what == "NEXT" then label("WP+", osb, route) label("FLD+", osb, arrive)
		elseif what == "PREV" then label("WP-", osb, route) label("FLD-", osb, arrive)
		elseif what == "INFO" then label(what, osb, arrive, what)
		else label(what, osb, arrive) end
	end
end
