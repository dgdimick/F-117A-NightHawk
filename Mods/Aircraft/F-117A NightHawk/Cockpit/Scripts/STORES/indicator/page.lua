-------------------------------------------------------------------------------
-- F-117A STORES page (on the F-15C cockpit's radar display / VSD)
-- Title line: autopilot status. Below it: top view of the aircraft with its
-- two bomb bays and what each one carries,
-- fuel (% and lb) and bomb bay door state. Everything is drawn with thin line
-- strokes (RWR/indicator/stroke_font.lua); all data are numeric parameters
-- from STORES/stores.lua.
-------------------------------------------------------------------------------
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
dofile(LockOn_Options.script_path .. "STORES/stores_defs.lua")
dofile(LockOn_Options.script_path .. "RWR/indicator/stroke_font.lua")

SetScale(FOV)

-- which MFD this copy draws ("L" / "R", set by MFD/indicator/page_<side>.lua): picks the page
-- parameter F117_MFD_PAGE_<side> (STORES/stores.lua)
local PAGE_PARAM = "F117_MFD_PAGE_" .. (MFD_SIDE or "L")
-- this MFD's brightness (BRT rocker / mode knob; 0 = OFF) and contrast glow, from STORES/stores.lua
local BRT_PARAM  = "F117_MFD_BRT_" .. (MFD_SIDE or "L")
local HAZE_PARAM = "F117_MFD_HAZE_" .. (MFD_SIDE or "L")

local GREEN  = {0, 255, 60, 255}
local mat    = MakeMaterial(nil, GREEN)
local LW     = 0.016        -- line width (thicker = easier to read from the seat)
local TH     = 0.08         -- text height

-- Stretch of the whole layout across the screen (1 = original size).
-- SX widens, SY lengthens; GS sizes the text and line thickness.
-- OX / OY move the whole page (OX + = right, OY + = up).
-- (the drawable area is about x -1..1, y -1.35..1.35; keep everything inside)
local SX, SY, GS = 1.05, 1.25, 1.10
local OX, OY     = 0.00, 0.05
LW = LW * GS
-- text stroke width, thinner than the shapes (2026-11-22, user: text too bold; was LW = 0.0176)
local TLW = 0.010 * GS

local serial = 0
local function name(prefix)
	serial = serial + 1
	return "f117_st_" .. prefix .. "_" .. serial
end

local function finish(e, parent, params, controllers)
	e.parent_element = parent and parent.name or nil
	-- everything that is drawn also follows this MFD's brightness (F117_MFD_BRT_<side>, 0..1,
	-- BRT rocker above the screen; STORES/stores.lua). Copies, so shared tables stay clean.
	local ps, cs = {}, {}
	for i, p in ipairs(params or {}) do ps[i] = p end
	for i, c in ipairs(controllers or {}) do cs[i] = c end
	if e.vertices or e.stringdefs then
		ps[#ps + 1] = BRT_PARAM
		cs[#cs + 1] = {"opacity_using_parameter", #ps - 1}
	end
	if #ps > 0 then
		e.element_params = ps
		e.controllers    = cs
	end
	e.use_mipfilter = false
	Add(e)
	return e
end

-- draw thick line segments; layout coordinates are stretched by SX / SY
-- unless already_placed is true (text, which is placed by text() itself)
local function lines(list, w, parent, params, controllers, already_placed, material)
	local verts, inds = {}, {}
	local hw = w / 2
	if not already_placed then
		local scaled = {}
		for i, s in ipairs(list) do
			scaled[i] = {s[1] * SX + OX, s[2] * SY + OY, s[3] * SX + OX, s[4] * SY + OY}
		end
		list = scaled
	end
	for _, s in ipairs(list) do
		local dx, dy = s[3] - s[1], s[4] - s[2]
		local len = math.sqrt(dx * dx + dy * dy)
		if len > 0 then
			local nx, ny = -dy / len * hw, dx / len * hw
			local b = #verts
			verts[b + 1] = {s[1] + nx, s[2] + ny}
			verts[b + 2] = {s[3] + nx, s[4] + ny}
			verts[b + 3] = {s[3] - nx, s[4] - ny}
			verts[b + 4] = {s[1] - nx, s[2] - ny}
			for _, i in ipairs({0, 1, 2, 0, 2, 3}) do inds[#inds + 1] = b + i end
		end
	end
	if #verts == 0 then return end
	local e = CreateElement "ceMeshPoly"
	e.name          = name("lines")
	e.primitivetype = "triangles"
	e.vertices      = verts
	e.indices       = inds
	e.material      = material or mat
	e.init_pos      = {0, 0}
	return finish(e, parent, params, controllers)
end

local function polyline(pts, closed)
	local list = {}
	for i = 1, #pts - 1 do list[#list + 1] = {pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2]} end
	if closed then list[#list + 1] = {pts[#pts][1], pts[#pts][2], pts[1][1], pts[1][2]} end
	return list
end

local function rect(x0, y0, x1, y1)
	return polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true)
end

local function offset(segs, dx, dy)
	for _, s in ipairs(segs) do
		s[1], s[2], s[3], s[4] = s[1] + dx, s[2] + dy, s[3] + dx, s[4] + dy
	end
	return segs
end

-- TEXT (2026-11-23, user: all MFD text like the NAV page): every letter and number on these pages is a real font
-- (ceStringPoly, DejaVu Sans Mono Bold) instead of stroke letters. One size for everything (FSZ, the NAV page's);
-- k scales a single item. Numbers come from numeric parameters (F117_ST_<name>_V, STORES/stores.lua).
-- Strings follow the MFD brightness like the stroke shapes.
local FONT = MakeFont({class = "ceUITTF", ttf = "DejaVuLGCSansMono-Bold.ttf", size = 22}, {0, 255, 60, 255})
local FONT_SCALE, FONT_ASPECT = 0.0075, 0.85
local FSZ = 0.7                                  -- the size of all text (relative to FONT_SCALE)
local FONT_CW = 0.100 * FSZ                      -- width of one character, screen units
local function fcreate(str, xs, ys, align, parent, params, controllers, k)       -- xs, ys: screen units
	local e = CreateElement "ceStringPoly"
	e.name = name("ftxt")
	e.material = FONT
	e.alignment = (align == "L" and "LeftCenter") or (align == "R" and "RightCenter") or "CenterCenter"
	local sc = FONT_SCALE * FSZ * (k or 1)
	e.stringdefs = {sc, sc * FONT_ASPECT, 0, 0}
	e.value = str
	e.init_pos = {xs, ys}
	e.use_mipfilter = true
	return finish(e, parent, params, controllers)
end
-- a number from a parameter, printed with a format (the engine prints %d wrongly: use %.0f)
local function fnumber(fmt, parm, xs, ys, align, parent, k)
	local e = CreateElement "ceStringPoly"
	e.name = name("fnum")
	e.material = FONT
	e.alignment = (align == "L" and "LeftCenter") or (align == "R" and "RightCenter") or "CenterCenter"
	local sc = FONT_SCALE * FSZ * (k or 1)
	e.stringdefs = {sc, sc * FONT_ASPECT, 0, 0}
	e.formats = {fmt}
	e.init_pos = {xs, ys}
	e.use_mipfilter = true
	return finish(e, parent, {parm}, {{"text_using_parameter", 0, 0}})
end
-- fixed text (align "L", "C" or "R"); x, y in layout units (stretched by SX / SY), h = TH scales the text
local function text(str, x, y, align, h, parent, params, controllers)
	return fcreate(str, x * SX + OX, y * SY + OY, align, parent, params, controllers, (h or TH) / TH)
end
local function shown_when(param_name, lo, hi)
	return {param_name}, {{"parameter_in_range", 0, lo, hi}}
end

-- a number in a field n characters wide, right aligned, from the parameter F117_ST_<prefix>_V; returns the x after it
local function digits(prefix, n, x_left, y, parent)
	local w = n * FONT_CW / SX
	fnumber("%.0f", string.format("F117_ST_%s_V", prefix), (x_left + w) * SX + OX, y * SY + OY, "R", parent)
	return x_left + w
end
-------------------------------------------------------------------------------
local screen = CreateElement "ceSimple"
screen.name = name("root")
screen.init_pos = {0, 0}
-- shown only while on AND electrical power is on (F117_ELEC_POWER, SYSTEM/ext_sys.lua)
finish(screen, nil, {"F117_ST_ON", "F117_MAIN_BUS"},
	{{"parameter_in_range", 0, 0.5, 1.5}, {"parameter_in_range", 1, 0.5, 1.5}})

-- contrast: a dim green glow over the whole glass, drawn first (behind the symbols). Its opacity
-- (F117_MFD_HAZE_<side>) grows as the CONT rocker turns the contrast down.
do
	local e = CreateElement "ceMeshPoly"
	e.name          = name("haze")
	e.primitivetype = "triangles"
	e.vertices      = {{-1.36, -1.35}, {1.36, -1.35}, {1.36, 1.35}, {-1.36, 1.35}}
	e.indices       = {0, 1, 2, 0, 2, 3}
	e.material      = MakeMaterial(nil, {0, 120, 40, 255})
	e.init_pos      = {0, 0}
	e.parent_element = screen.name
	e.element_params = {HAZE_PARAM}
	e.controllers    = {{"opacity_using_parameter", 0}}
	e.use_mipfilter  = false
	Add(e)
end

-- one sub-root per MFD page, shown while this MFD's page parameter has its number
-- (STORES/stores.lua; page names: MFD_PAGES in stores_defs.lua)
local function page_root(k)
	local e = CreateElement "ceSimple"
	e.name = name("page" .. k)
	e.init_pos = {0, 0}
	return finish(e, screen, {PAGE_PARAM}, {{"parameter_in_range", 0, k - 0.5, k + 0.5}})
end

-- page 0: STORES (everything below, down to the "extra pages" section)
local root = page_root(0)

-- Layout after the user's reference picture (2026-11-19): status text in two columns at the
-- top, the aircraft as a big tapered outline (narrow nose, wide shoulders, notched tail) with
-- the stations written inside it, side by side. Placed in SCREEN units (x right, y up, the
-- glass reaches about +-1.35; the menu labels sit at +-1.24), converted for text().
-- Previous layout: Backup/STORES_page.lua.before_stores_layout.
local function stext(str, xs, ys, align, h, params, controllers)
	return text(str, (xs - OX) / SX, (ys - OY) / SY, align, h or TH, root, params, controllers)
end
local function sbox(x0, y0, x1, y1, params, controllers)
	return lines(polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true), LW, root, params, controllers, true)
end
local COL_L, COL_R = -0.89, 0.89            -- left / right text columns
local ROW = {1.075, 0.95, 0.825}            -- text rows at the top

-- left column: autopilot status (F117_AP_MODE from AUTOPILOT/autopilot.lua: 0 off, 1 att,
-- 2 alt+bank, 3 level, 4 baro, 5 radar, 6 heading), ripple amount (F117_RIPPLE_QTY from
-- SYSTEM/ext_sys.lua, DUMP/NORM switch: 0 = 1, 1 = 2; one bomb per station per press)
do
	-- (2026-11-23, user: the autopilot status "AP ATT HOLD" etc. is no longer shown on the STORES page; the FLIGHT page has it)
	-- ripple amount and release interval: just the value, beside the QTY / INT button labels on the
	-- right (2026-11-20, user); screen units, right-aligned left of the label column
	local VX = 1.12
	local RIPPLE_TEXT = {[0] = "1", "2"}
	for k = 0, 1 do
		local p, c = shown_when("F117_RIPPLE_QTY", k - 0.5, k + 0.5)
		stext(RIPPLE_TEXT[k], VX, MFD_OSB_XY[7][2], "R", TH, p, c)
	end
	-- (F117_RIPPLE_INT, STORES/stores.lua; RIPPLE_INT_TEXT in stores_defs.lua)
	for k = 0, RIPPLE_INT_MAX do
		local p, c = shown_when("F117_RIPPLE_INT", k - 0.5, k + 0.5)
		stext(RIPPLE_INT_TEXT[k], VX, MFD_OSB_XY[8][2], "R", TH, p, c)
	end
end

-- right column: bomb bay doors. The GEAR / FLAPS text lines were removed 2026-11-24 (user; they are on the
-- FLIGHT CONTROLS display now); the wheel markers inside the outline stay. F117_ST_GEAR / F117_ST_FLAPS are still published.
do
	local ROWS = {
		{"F117_ST_BAY",   {{-0.5, 0.5, "BAY CLSD"}, {0.5, 1.5, "BAY OPEN"}}},
	}
	local PLACE = {{COL_R, ROW[1], "R"}}
	for r, row in ipairs(ROWS) do
		for _, s in ipairs(row[2]) do
			local p, c = shown_when(row[1], s[1], s[2])
			stext(s[3], PLACE[r][1], PLACE[r][2], PLACE[r][3], TH * 0.85, p, c)   -- smaller (user)
		end
	end
end

-- aircraft outline (the reference picture's shape, made symmetric)
lines(polyline({
	{-0.325, 0.69}, {0.325, 0.69},                      -- nose
	{0.875, -0.38}, {0.667, -0.70}, {0.517, -0.64},    -- right shoulder, tail corner, notch
	{-0.517, -0.64}, {-0.667, -0.70}, {-0.875, -0.38}, -- left
}, true), LW, root, nil, nil, true)

-- stations inside the outline: station 1 left, station 2 right (swapped 2026-11-23, was 2 left / 1 right).
-- Station number above, weapon below it, quantity ("X1" .. "X9") under that; the selected
-- station is boxed.
for i, sx in pairs({[1] = -0.30, [2] = 0.30}) do
	stext(tostring(i), sx, 0.20, "C", TH * 0.8)
	do
		local p, c = shown_when(string.format("F117_ST_S%d_LBL", i), -0.5, 0.5)
		stext("EMPTY", sx, 0.05, "C", TH, p, c)
	end
	for k, e in ipairs(STORES_LABELS) do
		local p, c = shown_when(string.format("F117_ST_S%d_LBL", i), k - 0.5, k + 0.5)
		stext(e[2], sx, 0.05, "C", TH, p, c)
	end
	for n = 1, 9 do
		local p, c = shown_when(string.format("F117_ST_S%d_N", i), n - 0.5, n + 0.5)
		stext("X  " .. n, sx, -0.09, "C", TH, p, c)
	end
	local p, c = shown_when("F117_ST_SEL", i - 0.5, i + 0.5)
	sbox(sx - 0.29, -0.16, sx + 0.29, 0.12, p, c)
end

-- no data from the export bridge
do
	local p, c = shown_when("F117_ST_LINK", -0.5, 0.5)
	stext("NO DATA", 0, -0.38, "C", TH, p, c)
end

-- landing gear: a marker per wheel inside the outline - filled = down, outline = moving,
-- nothing = up
local function filled(x0, y0, x1, y1, parent, params, controllers)
	local e = CreateElement "ceMeshPoly"
	e.name          = name("fill")
	e.primitivetype = "triangles"
	e.vertices      = {{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}
	e.indices       = {0, 1, 2, 0, 2, 3}
	e.material      = mat
	e.init_pos      = {0, 0}
	return finish(e, parent, params, controllers)
end
local WHEELS = {
	{param = "F117_ST_GEAR_N", x = 0,     y = 0.45},
	{param = "F117_ST_GEAR_L", x = -0.40, y = -0.40},
	{param = "F117_ST_GEAR_R", x = 0.40,  y = -0.40},
}
local WS = 0.04   -- half size of a wheel marker
for _, w in ipairs(WHEELS) do
	local p, c = shown_when(w.param, 1.5, 2.5)
	filled(w.x - WS, w.y - WS, w.x + WS, w.y + WS, root, p, c)
	p, c = shown_when(w.param, 0.5, 1.5)
	sbox(w.x - WS, w.y - WS, w.x + WS, w.y + WS, p, c)
end

-------------------------------------------------------------------------------
-- EXTRA PAGES (FUEL, ENGINE, FLIGHT, NAV, CAUTION) and what shows on every page
-------------------------------------------------------------------------------
-- small square, used as a decimal point
local function dot(x, y, parent, params, controllers)
	local s = 0.012
	return lines({{x - s, y - TH / 2 + s, x + s, y - TH / 2 + s}}, LW * 1.4, parent, params, controllers)
end

-- label on the left, value digits from x, unit text after the digits
local function row(parent, y, label, prefix, n, x, unit)
	text(label, -0.85, y, "L", TH, parent)
	local xe = digits(prefix, n, x, y, parent)
	if unit then text(unit, xe + 0.04, y, "L", TH, parent) end
	return xe
end

-- on every page: the MENU label at the bottom middle button (boxed while the MENU page shows),
-- time to impact (bottom right), CAUTION flag (top centre) while the master caution is on.
-- Menu labels are placed in screen units (not stretched by SX / SY): next to their button
-- (MFD_OSB_XY), just inside the glass edge. Font text (see the TEXT note above).
do
	local MK    = 0.85                    -- label size relative to the page text
	local CW    = FONT_CW * MK            -- one character
	local EDGE  = 1.24                    -- label centre line, screen units from the middle
	local VSTEP = 0.080                   -- letter spacing of the side labels (written downwards)
	local PAD   = 0.02
	local HH    = 0.055                   -- half height of the box round the active label
	-- a label written at an OSB: horizontal by the top / bottom rows, one letter under the other by the side
	-- columns. Returns the box round it (x0, y0, x1, y1).
	local function osb_label(m_text, osb, parent, params, controllers)
		local bx, by = MFD_OSB_XY[osb][1], MFD_OSB_XY[osb][2]
		if math.abs(by) > 1.35 then
			local y = (by > 0) and EDGE or -EDGE
			fcreate(m_text, bx, y, "C", parent, params, controllers, MK)
			local w = #m_text * CW
			return bx - w / 2 - PAD, y - HH, bx + w / 2 + PAD, y + HH
		else
			local x = (bx > 0) and EDGE or -EDGE
			local n = #m_text
			local ytop = by + (n - 1) * VSTEP / 2
			for i = 1, n do
				fcreate(m_text:sub(i, i), x, ytop - (i - 1) * VSTEP, "C", parent, params, controllers, MK)
			end
			return x - CW / 2 - PAD, ytop - (n - 1) * VSTEP - HH, x + CW / 2 + PAD, ytop + HH
		end
	end
	-- STORES page: release presets beside the left buttons (STORES_PRESETS), written downwards at the same size as
	-- the right-hand labels; the one matching the present settings is boxed. Letters are a little closer than on
	-- the right and SINGLE sits a little high, so the long words do not run into each other.
	do
		local STEP = 0.074
		local NUDGE = {[20] = 0.03, [18] = -0.01}
		for osb, preset in pairs(STORES_PRESETS) do
			local x, n = -EDGE, #preset.text
			local ytop = MFD_OSB_XY[osb][2] + (NUDGE[osb] or 0) + (n - 1) * STEP / 2
			for i = 1, n do
				fcreate(preset.text:sub(i, i), x, ytop - (i - 1) * STEP, "C", root, nil, nil, MK)
			end
			local p, c = shown_when("F117_STORES_PRESET", preset.n - 0.5, preset.n + 0.5)
			lines(polyline({{x - CW / 2 - PAD, ytop - (n - 1) * STEP - 0.045}, {x + CW / 2 + PAD, ytop - (n - 1) * STEP - 0.045},
				{x + CW / 2 + PAD, ytop + 0.045}, {x - CW / 2 - PAD, ytop + 0.045}}, true), LW, root, p, c, true)
		end
	end
	for osb, m in pairs(MFD_MENU) do
		local x0, y0, x1, y1 = osb_label(m.text, osb, screen)
		local p, c = shown_when(PAGE_PARAM, m.page - 0.5, m.page + 0.5)
		lines(polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true), LW, screen, p, c, true)
	end
	-- labels of buttons that work on one page only (MFD_PAGE_OSB)
	for pg, list in pairs(MFD_PAGE_OSB) do
		for osb, label in pairs(list) do
			local p, c = shown_when(PAGE_PARAM, pg - 0.5, pg + 0.5)
			osb_label(label, osb, screen, p, c)
		end
	end
end
do
	local tti = CreateElement "ceSimple"
	tti.name = name("tti")
	tti.init_pos = {0, 0}
	finish(tti, screen, {"F117_ST_TTI_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("TTI", 0.42, -0.92, "L", TH, tti)
	digits("TTI", 3, 0.62, -0.92, tti)
	local p, c = shown_when("F117_MASTER_CAUTION", 0.5, 1.5)
	text("CAUTION", 0, 0.97, "C", TH, screen, p, c)
end

-- page 11: MENU - every other page, its name beside the button that opens it (MFD_MENU_LIST)
do
	local pg = page_root(MFD_PAGE_MENU)
	text("MENU", 0, 0.62, "C", TH * 1.2, pg)
	for osb, m in pairs(MFD_MENU_LIST) do
		local bx, by = MFD_OSB_XY[osb][1], MFD_OSB_XY[osb][2]
		local x, y, align = (bx > 0) and 1.24 or -1.24, by, (bx > 0) and "R" or "L"    -- screen units
		if math.abs(by) > 1.35 then x, y, align = bx, -1.24, "C" end                  -- bottom row
		text(m.text, (x - OX) / SX, (y - OY) / SY, align, TH, pg)
	end
end

-- page 1: FUEL (figures: STORES/fuel.lua)
do
	local pg = page_root(1)
	local function P(n) return "F117_FUEL_" .. n end
	local XR = 0.60                                   -- right edge of the values (layout units)
	local step = FONT_CW / SX
	local function gate(parm, lo, hi, parent)
		local e = CreateElement "ceSimple"
		e.name = name("fuel")
		e.init_pos = {0, 0}
		return finish(e, parent or pg, {parm}, {{"parameter_in_range", 0, lo, hi}})
	end
	local function num(parm, x, y, parent, fmt)       -- right aligned at x
		fnumber(fmt or "%.0f", parm, x * SX + OX, y * SY + OY, "R", parent)
	end
	-- label, value (dashes while F117_FUEL_<n>_V is 0), unit
	local function line(y, label, n, unit, checked, fmt)
		text(label, -0.85, y, "L", TH, pg)
		if checked then
			num(P(n), XR, y, gate(P(n .. "_V"), 0.5, 1.5), fmt)
			text("---", XR, y, "R", TH, gate(P(n .. "_V"), -0.5, 0.5))
		else
			num(P(n), XR, y, pg, fmt)
		end
		if unit then text(unit, XR + 0.06, y, "L", TH, pg) end
	end
	text("FUEL", 0, 0.88, "C", TH, pg)
	line(0.74, "TOTAL", "TOT", "LB")
	line(0.61, "TOTAL", "PCT", "%")
	line(0.48, "FLOW", "FLOW", "PPH")
	line(0.35, "ENDURANCE", "END", "MIN", true)
	line(0.22, "TO BINGO", "TTB", "MIN", true)
	line(0.09, "RANGE", "RNG", "NM", true)
	line(-0.04, "NM/1000 LB", "ECO", nil, true, "%.1f")
	line(-0.17, "USED", "USED", "LB")
	text("BINGO", -0.85, -0.30, "L", TH, pg)
	num("F117_BINGO_LB", XR, -0.30, pg)
	text("LB", XR + 0.06, -0.30, "L", TH, pg)
	line(-0.43, "JOKER", "JOKER", "LB")
	-- fuel left at the current waypoint
	text("AT WP", -0.85, -0.56, "L", TH, pg)
	fnumber("%.0f", P("WP_NUM"), -0.38 * SX + OX, -0.56 * SY + OY, "L", gate(P("WP_V"), 0.5, 1.5))
	num(P("WPF"), XR, -0.56, gate(P("WPF_V"), 0.5, 1.5))
	text("---", XR, -0.56, "R", TH, gate(P("WPF_V"), -0.5, 0.5))
	text("LB", XR + 0.06, -0.56, "L", TH, pg)
	-- nearest airfield: label, distance, fuel on arrival
	text("HOME", -0.85, -0.69, "L", TH, pg)
	local home = gate(P("HOME_V"), 0.5, 1.5)
	for k = 1, MAP_NAME_LEN do
		for n = 1, #MAP_NAME_CHARS do
			local p, c = shown_when(P("HOME_C" .. k), n - 0.5, n + 0.5)
			text(MAP_NAME_CHARS:sub(n, n), -0.50 + (k - 0.5) * step, -0.69, "C", TH, home, p, c)
		end
	end
	num(P("HOME_NM"), 0.02, -0.69, home)
	text("NM", 0.05, -0.69, "L", TH, home)
	num(P("HOMEF"), XR, -0.69, gate(P("HOMEF_V"), 0.5, 1.5))
	text("---", XR, -0.69, "R", TH, gate(P("HOMEF_V"), -0.5, 0.5))
	text("LB", XR + 0.06, -0.69, "L", TH, pg)
	-- refuelling: fuel taken on and the rate (lb per minute)
	local ref = gate(P("REF_V"), 0.5, 1.5)
	text("REFUEL", -0.85, -0.82, "L", TH, ref)
	num(P("REF_LB"), 0.12, -0.82, ref)
	text("LB", 0.15, -0.82, "L", TH, ref)
	num(P("REF_RATE"), XR, -0.82, ref)
	text("PPM", XR + 0.06, -0.82, "L", TH, ref)
	-- warnings
	local p, c = shown_when("F117_CAUT_6", 0.5, 1.5)
	text("BINGO FUEL", -0.90, -0.95, "L", TH, pg, p, c)
	text("JOKER", -0.90, -0.95, "L", TH, gate(P("WARN"), 0.5, 1.5))
	p, c = shown_when("F117_CAUT_5", 0.5, 1.5)
	text("FUEL LOW", -0.20, -0.95, "L", TH, pg, p, c)
	-- fuel bar down the left side (screen units), with bingo (B) and joker (J) marks
	local x0, x1, y0, y1 = -1.27, -1.17, FUEL_BAR_Y0, FUEL_BAR_Y1
	lines(polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true), LW, pg, nil, nil, true)
	local h = (y1 - y0) / FUEL_BAR_SEGS
	for k = 1, FUEL_BAR_SEGS do
		local e = CreateElement "ceMeshPoly"
		e.name, e.primitivetype = name("bar"), "triangles"
		local a, b = y0 + (k - 1) * h, y0 + k * h - 0.008
		e.vertices = {{x0 + 0.018, a}, {x1 - 0.018, a}, {x1 - 0.018, b}, {x0 + 0.018, b}}
		e.indices, e.material, e.init_pos = {0, 1, 2, 0, 2, 3}, mat, {0, 0}
		finish(e, pg, {P("BAR")}, {{"parameter_in_range", 0, k - 0.5, 100000}})
	end
	for _, m in ipairs({{"BAR_BINGO", "B"}, {"BAR_JOKER", "J"}}) do
		local e = CreateElement "ceSimple"
		e.name = name("mark")
		e.init_pos = {0, y0}
		finish(e, pg, {P(m[1])}, {{"move_up_down_using_parameter", 0, GetScale()}})
		lines({{x0 - 0.03, 0, x1 + 0.04, 0}}, LW, e, nil, nil, true)
		fcreate(m[2], x1 + 0.055, 0, "L", e, nil, nil, 0.8)
	end
end

-- page 2: ENGINE (elements: STORES/indicator/engine_page.lua; figures and buttons: STORES/engine.lua)
do
	ENG_UI = {pg = page_root(MFD_PAGE_ENG), name = name, finish = finish, lines = lines, polyline = polyline,
	          fcreate = fcreate, fnumber = fnumber, LW = LW, CW = FONT_CW, LABEL_K = 0.85}
	dofile(LockOn_Options.script_path .. "STORES/indicator/engine_page.lua")
	ENG_UI = nil
end
-- page 3: FLIGHT (figures: STORES/flight.lua). Drawn in screen units: autopilot mode, heading tape, attitude
-- indicator with bank scale, speed tape (left), altitude tape (right), climb / descent bar, AoA and G dials.
do
	local pg = page_root(3)
	-- Fixed-width stopwatch in the upper right, clear of the autopilot and heading tape.
	fnumber("%02.0f:", "F117_TM_H", 0.67, 1.13, "L", pg, 0.8)
	fnumber("%02.0f:", "F117_TM_M", 0.84, 1.13, "L", pg, 0.8)
	fnumber("%02.0f",  "F117_TM_S", 1.01, 1.13, "L", pg, 0.8)
	local function P(n) return "F117_FLT_" .. n end
	local AP_TEXT = {[0] = "AP OFF", "AP ATT HOLD", "AP ALT BANK", "AP LEVEL",
	                 "AP BARO ALT", "AP RDR ALT", "AP HDG HOLD"}
	for k = 0, 6 do
		local p, c = shown_when("F117_AP_MODE", k - 0.5, k + 0.5)
		fcreate(AP_TEXT[k], 0, 1.15, "C", pg, p, c)
	end
	local function node(parent, x, y, params, controllers)
		local e = CreateElement "ceSimple"
		e.name = name("flt")
		e.init_pos = {x, y}
		return finish(e, parent, params, controllers)
	end
	local function gate(parm, lo, hi, parent)
		return node(parent or pg, 0, 0, {parm}, {{"parameter_in_range", 0, lo, hi}})
	end
	fcreate("TM",   0.62, 1.13, "R", gate("F117_TM_STATE", -0.5, 0.5), nil, nil, 0.8)
	fcreate("RUN",  0.62, 1.13, "R", gate("F117_TM_STATE",  0.5, 1.5), nil, nil, 0.8)
	fcreate("STOP", 0.62, 1.13, "R", gate("F117_TM_STATE",  1.5, 2.5), nil, nil, 0.8)
	local function L(list, w, parent, params, controllers) return lines(list, w or LW, parent or pg, params, controllers, true) end
	local function frame(x0, y0, x1, y1, parent, params, controllers)
		return L(polyline({{x0, y0}, {x1, y0}, {x1, y1}, {x0, y1}}, true), LW * 0.8, parent, params, controllers)
	end
	local MS = GetScale()
	local AY = 0.08                                   -- centre of the attitude indicator

	---------------------------------------------------------------- heading tape
	do
		local y = 0.87
		local move = node(pg, 0, y, {P("HDG_X")}, {{"move_left_right_using_parameter", 0, -MS}})
		local CARD = {[0] = "N", [90] = "E", [180] = "S", [270] = "W"}
		for d = -45, 405, 5 do
			local g = gate(P("HDG"), d - FLT_HDG_HALF, d + FLT_HDG_HALF, move)
			local x = d * FLT_HDG_SCALE
			L({{x, 0, x, (d % 10 == 0) and 0.05 or 0.025}}, LW * 0.8, g)
			local h = d % 360
			if d % 30 == 0 then fcreate(CARD[h] or string.format("%d", h / 10), x, 0.11, "C", g, nil, nil, 0.85) end
		end
		L({{-0.035, y - 0.05, 0, y - 0.005}, {0, y - 0.005, 0.035, y - 0.05}})
		fnumber("%03.0f", P("HDG_NUM"), 0, 0.69, "C", pg)
		frame(-0.13, 0.63, 0.13, 0.75)
		local wp = node(pg, 0, y, {P("WP_X"), P("WP_V")},
			{{"move_left_right_using_parameter", 0, MS}, {"parameter_in_range", 1, 0.5, 1.5}})
		L(polyline({{0, -0.005}, {-0.03, -0.055}, {0, -0.105}, {0.03, -0.055}}, true), LW, wp)
	end

	---------------------------------------------------------------- attitude indicator
	do
		local roll = node(pg, 0, AY, {P("ROLL")}, {{"rotate_using_parameter", 0, 1}})
		local ladder = node(roll, 0, 0, {P("PITCH_Y")}, {{"move_up_down_using_parameter", 0, -MS}})
		local S = FLT_PITCH_SCALE
		L({{-0.45, 0, -0.07, 0}, {0.07, 0, 0.45, 0}}, LW * 1.5, gate(P("PITCH"), -22, 22, ladder))
		for p = -90, 90, 5 do
			if p ~= 0 then
				local g = gate(P("PITCH"), p - 20, p + 20, ladder)
				local y, major = p * S, (p % 10 == 0)
				local half, tick = major and 0.19 or 0.11, (p > 0) and -0.025 or 0.025
				local segs = {}
				for _, s in ipairs({-1, 1}) do
					if p > 0 then
						segs[#segs + 1] = {s * 0.06, y, s * half, y}
					else                                              -- below the horizon: dashed
						local w = (half - 0.06) / 5
						for k = 0, 2 do segs[#segs + 1] = {s * (0.06 + 2 * k * w), y, s * (0.06 + (2 * k + 1) * w), y} end
					end
					if major then segs[#segs + 1] = {s * half, y, s * half, y + tick} end
				end
				L(segs, LW * 0.75, g)
				if major then
					fcreate(tostring(math.abs(p)), -0.25, y, "C", g, nil, nil, 0.7)
					fcreate(tostring(math.abs(p)), 0.25, y, "C", g, nil, nil, 0.7)
				end
			end
		end
		-- fixed aircraft symbol
		L(polyline({{-0.20, AY}, {-0.09, AY}, {-0.045, AY - 0.045}, {0, AY}, {0.045, AY - 0.045}, {0.09, AY}, {0.20, AY}}),
			LW * 1.5)
		-- bank scale under it (0, 10, 20, 30, 45, 60 degrees) and its pointer
		local marks = {}
		for _, a in ipairs({-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60}) do
			local s, c = math.sin(math.rad(a)), -math.cos(math.rad(a))
			local r1 = (a % 30 == 0) and 0.52 or 0.50
			marks[#marks + 1] = {0.47 * s, AY + 0.47 * c, r1 * s, AY + r1 * c}
		end
		L(marks, LW * 0.75)
		local ptr = node(pg, 0, AY, {P("ROLL")}, {{"rotate_using_parameter", 0, 1}})
		L(polyline({{0, -0.465}, {-0.028, -0.41}, {0.028, -0.41}}, true), LW, ptr)
	end

	---------------------------------------------------------------- speed and altitude tapes
	for _, t in ipairs({{n = "SPD", value = "IAS", x = -0.90, side = -1, step = FLT_SPD_STEP, scale = FLT_SPD_SCALE},
	                    {n = "ALTT", value = "ALT", x = 0.90, side = 1, step = FLT_ALT_STEP, scale = FLT_ALT_SCALE}}) do
		local x, s = t.x, t.side
		L({{x, AY - FLT_TAPE_HALF, x, AY + FLT_TAPE_HALF}}, LW * 0.75)
		local move = node(pg, 0, AY, {P(t.n .. "_Y")}, {{"move_up_down_using_parameter", 0, -MS}})
		for k = 1, 5 do
			local y = (k - 3) * t.step * t.scale
			local g = gate(P(t.n .. "_V" .. k), 0.5, 1.5, move)
			L({{x, y, x + s * 0.05, y}}, LW * 0.8, g)
			fnumber("%.0f", P(t.n .. "_L" .. k), x + s * 0.07, y, (s < 0) and "R" or "L", g, 0.8)
		end
		frame(math.min(x + s * 0.02, x + s * 0.43), AY - 0.07, math.max(x + s * 0.02, x + s * 0.43), AY + 0.07)
		fnumber("%.0f", P(t.value), x + s * 0.225, AY, "C", pg)
	end
	fcreate("KT", -1.12, AY + 0.53, "C", pg, nil, nil, 0.8)
	fcreate("FT", 1.08, AY + 0.53, "C", pg, nil, nil, 0.8)
	fnumber("M %.2f", P("MACH"), -1.05, -0.58, "C", pg)
	fnumber("R %.0f", P("RALT"), 1.04, -0.58, "C", gate(P("RALT_V"), 0.5, 1.5))

	---------------------------------------------------------------- climb / descent bar
	do
		local x, H = 0.72, FLT_VS_HALF
		local marks = {{x, AY - H, x, AY + H}}
		for k = -2, 2 do marks[#marks + 1] = {x - ((k == 0) and 0.05 or 0.03), AY + k * H / 2, x, AY + k * H / 2} end
		L(marks, LW * 0.75)
		local p = node(pg, x, AY, {P("VS_Y")}, {{"move_up_down_using_parameter", 0, MS}})
		L(polyline({{0.005, 0}, {0.07, 0.035}, {0.07, -0.035}}, true), LW * 1.2, p)
		fnumber("%.0f", P("VS"), 0.74, AY - H - 0.09, "C", pg, 0.8)
	end

	---------------------------------------------------------------- AoA and G dials
	local R = 0.22
	for _, d in ipairs({{n = "AOA", label = "AOA", x = -0.58, nx = -0.19, lo = FLT_AOA_LO, hi = FLT_AOA_HI,
	                     limits = {FLT_AOA_LIMIT}, fmt = "%.1f"},
	                    {n = "G", label = "G", x = 0.58, nx = 0.19, lo = FLT_G_LO, hi = FLT_G_HI,
	                     limits = {FLT_G_LIMIT, FLT_G_NEG_LIMIT}, fmt = "%.1f"}}) do
		local x, y = d.x, -0.78
		local function ray(deg, r0, r1)
			local s, c = math.sin(math.rad(deg)), math.cos(math.rad(deg))
			return {x + r0 * s, y + r0 * c, x + r1 * s, y + r1 * c}
		end
		local arc = {}
		for k = 0, 29 do
			local a, b = math.rad(-135 + k * 9), math.rad(-135 + (k + 1) * 9)
			arc[#arc + 1] = {x + R * math.sin(a), y + R * math.cos(a), x + R * math.sin(b), y + R * math.cos(b)}
		end
		for k = 0, 4 do arc[#arc + 1] = ray(-135 + k * 67.5, R * 0.85, R) end
		L(arc, LW * 0.75)
		for _, v in ipairs(d.limits) do
			L({ray(-135 + 270 * (v - d.lo) / (d.hi - d.lo), R * 0.78, R * 1.13)}, LW * 2.0)
		end
		local n1 = node(pg, x, y, {P(d.n .. "A")}, {{"rotate_using_parameter", 0, 1}})
		L({{0, 0, 0, R * 0.90}}, LW * 1.2, n1)
		local n2 = node(pg, x, y, {P("PK" .. d.n .. "A")}, {{"rotate_using_parameter", 0, 1}})
		L({{0, R * 1.02, 0, R * 1.15}}, LW * 0.75, n2)
		fnumber(d.fmt, P(d.n), x, y - 0.13, "C", pg, 0.85)
		frame(x - 0.12, y - 0.19, x + 0.12, y - 0.07, pg, {P("A_" .. d.n)}, {{"parameter_in_range", 0, 0.5, 1.5}})
		fcreate(d.label, d.nx, y + 0.06, "C", pg)
		fnumber("PK %.1f", P("PK" .. d.n), d.nx, y - 0.08, "C", pg, 0.7)
	end
end

-- page 4: NAV (elements: STORES/indicator/nav_page.lua; figures and buttons: STORES/nav.lua)
do
	NAV_UI = {pg = page_root(MFD_PAGE_NAV), name = name, finish = finish, lines = lines, polyline = polyline,
	          fcreate = fcreate, fnumber = fnumber, LW = LW, CW = FONT_CW, LABEL_K = 0.85}
	dofile(LockOn_Options.script_path .. "STORES/indicator/nav_page.lua")
	NAV_UI = nil
end
-- page 5: CAUTION (every active caution, two columns)
do
	local pg = page_root(5)
	text("CAUTIONS", 0, 0.82, "C", TH, pg)
	for i, label in ipairs(CAUTIONS) do
		local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
		local p, c = shown_when("F117_CAUT_" .. i, 0.5, 1.5)
		text(label, col == 0 and -0.85 or 0.85, 0.55 - line * 0.2, col == 0 and "L" or "R", TH, pg, p, c)
	end
	local p, c = shown_when("F117_CAUT_ANY", -0.5, 0.5)
	text("NO CAUTIONS", 0, -0.75, "C", TH, pg, p, c)
end

-- page 6: MAP - moving map (elements: STORES/indicator/map_page.lua; positions: STORES/map.lua)
do
	MAP_UI = {pg = page_root(MFD_PAGE_MAP), name = name, finish = finish, lines = lines, polyline = polyline,
	          fcreate = fcreate, fnumber = fnumber, shown_when = shown_when, LW = LW, CW = FONT_CW,
	          LABEL_K = 0.85,                  -- size of the button labels (below)
	          BOXED = {RWY = true, RTE = true, TCN = true, HOME = true, MARK = true, DCLT = true}}
	dofile(LockOn_Options.script_path .. "STORES/indicator/map_page.lua")
	MAP_UI = nil
end
-- page 7: RWR - the scope of RWR/indicator/page.lua, hung under this page's root and
-- enlarged (it was laid out for a screen 1.35 times smaller in these units)
do
	RWR_PAGE_PARENT = page_root(MFD_PAGE_RWR)
	RWR_PAGE_SCALE  = 1.25
	RWR_PAGE_BRT    = BRT_PARAM
	dofile(LockOn_Options.script_path .. "RWR/indicator/page.lua")
	RWR_PAGE_PARENT, RWR_PAGE_SCALE, RWR_PAGE_BRT = nil, nil, nil
end

-- page 8: HUD - a copy of the green HUD (HUD/indicator/page.lua) with the same data (F117_HUD_*), centred on the screen
do
	HUD_PAGE_PARENT = page_root(MFD_PAGE_HUD)
	HUD_PAGE_K      = 0.0075        -- screen units per milliradian
	HUD_PAGE_BRT    = BRT_PARAM
	dofile(LockOn_Options.script_path .. "HUD/indicator/page.lua")
	HUD_PAGE_PARENT, HUD_PAGE_K, HUD_PAGE_BRT = nil, nil, nil
end

-- page 10: GRDR - simulated ground radar (stores_defs.lua GR_*; data placed by STORES/stores.lua). Forward sector,
-- nose up, own aircraft at the bottom: range arcs, sector edges, a compass arc round the outside, the sweep,
-- contacts (identical square blips in three brightnesses) and the TV pod reticle (bright on the pod's point,
-- dim on the last point it had). Drawn in screen units.
do
	local pg = page_root(MFD_PAGE_RADAR)
	local MX, MY = GetScale(), GetScale()
	local SEC = math.rad(GR_SECTOR_DEG)
	local function node(parent, x, y, params, controllers)
		local e = CreateElement "ceSimple"
		e.name = name("gr")
		e.init_pos = {x, y}
		return finish(e, parent, params, controllers)
	end
	local function slot(prefix, xs, ys, vs, lo, hi)
		return node(pg, 0, 0, {prefix .. xs, prefix .. ys, prefix .. vs}, {
			{"move_left_right_using_parameter", 0, MX},
			{"move_up_down_using_parameter",    1, MY},
			{"parameter_in_range",              2, lo, hi},
		})
	end
	local function arc(r, step, fill)               -- segments along an arc; fill = drawn part of each step
		local list, n = {}, math.floor(2 * GR_SECTOR_DEG / step + 0.5)
		for k = 0, n - 1 do
			local a = -SEC + math.rad(step * k)
			local b = a + math.rad(step * fill)
			list[#list + 1] = {r * math.sin(a), GR_Y0 + r * math.cos(a), r * math.sin(b), GR_Y0 + r * math.cos(b)}
		end
		return list
	end
	lines(arc(GR_R, 5, 1), LW * 0.7, pg, nil, nil, true)
	lines(arc(GR_R * 2 / 3, 5, 0.5), LW * 0.6, pg, nil, nil, true)
	lines(arc(GR_R / 3, 10, 0.5), LW * 0.6, pg, nil, nil, true)
	for _, s in ipairs({-1, 1}) do
		lines({{0, GR_Y0, s * GR_R * math.sin(SEC), GR_Y0 + GR_R * math.cos(SEC)}}, LW * 0.6, pg, nil, nil, true)
	end
	lines(polyline({{0, GR_Y0 + 0.05}, {0.04, GR_Y0 - 0.05}, {0, GR_Y0 - 0.025}, {-0.04, GR_Y0 - 0.05}}, true), LW, pg, nil, nil, true)
	-- compass arc: ticks every 10 degrees (longer every 30), labels every 30
	for i = 0, 35 do
		local p = "F117_GR_T" .. i .. "_"
		local s = slot(p, "X", "Y", "V", 0.5, 1.5)
		lines({{0, 0, 0, (i % 3 == 0) and 0.045 or 0.025}}, LW * 0.8, s, {p .. "A"}, {{"rotate_using_parameter", 0, 1}}, true)
	end
	local GR_TEXT = {[0] = "N", "3", "6", "E", "12", "15", "S", "21", "24", "W", "30", "33"}
	for i = 0, 11 do
		local s = slot("F117_GR_L" .. i .. "_", "X", "Y", "V", 0.5, 1.5)
		fcreate(GR_TEXT[i], 0, 0, "C", s, nil, nil, 0.8)
	end
	fnumber("%03.0f", "F117_GR_HDG", 0, 0.78, "C", pg)
	lines(polyline({{-0.14, 0.725}, {0.14, 0.725}, {0.14, 0.835}, {-0.14, 0.835}}, true), LW * 0.7, pg, nil, nil, true)
	-- sweep line
	do
		local p, c = shown_when("F117_GR_STATUS", 0.5, 1.5)
		local g = node(pg, 0, 0, p, c)
		local s = node(g, 0, GR_Y0)
		lines({{0, 0.08, 0, GR_R}}, LW * 0.5, s, {"F117_GR_SWEEP"}, {{"rotate_using_parameter", 0, 1}}, true)
	end
	-- contacts: a filled square in one of three brightnesses (F117_GR_C<i>_V = 3 / 2 / 1)
	local function square(parent, h, material, params, controllers)
		local e = CreateElement "ceMeshPoly"
		e.name          = name("blip")
		e.primitivetype = "triangles"
		e.vertices      = {{-h, -h}, {h, -h}, {h, h}, {-h, h}}
		e.indices       = {0, 1, 2, 0, 2, 3}
		e.material      = material
		e.init_pos      = {0, 0}
		return finish(e, parent, params, controllers)
	end
	local SHADE = {MakeMaterial(nil, {0, 85, 20, 255}), MakeMaterial(nil, {0, 150, 36, 255}), mat}
	for i = 1, GR_MAX do
		local p = "F117_GR_C" .. i .. "_"
		local s = slot(p, "X", "Y", "V", 0.5, 3.5)
		for level = 1, 3 do
			local ps, cs = shown_when(p .. "V", level - 0.5, level + 0.5)
			square(s, 0.017, SHADE[level], ps, cs)
		end
	end
	-- TV pod reticle: a ring with four ticks
	do
		local s = slot("F117_GR_POD", "X", "Y", "V", 0.5, 2.5)
		local ring = {}
		for k = 0, 11 do
			local a = k * math.pi / 6
			ring[#ring + 1] = {0.06 * math.cos(a), 0.06 * math.sin(a)}
		end
		local shape = polyline(ring, true)
		for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
			shape[#shape + 1] = {0.035 * d[1], 0.035 * d[2], 0.105 * d[1], 0.105 * d[2]}
		end
		for state, m in ipairs({mat, SHADE[1]}) do
			local ps, cs = shown_when("F117_GR_PODV", state - 0.5, state + 0.5)
			lines(shape, LW * 0.9, s, ps, cs, true, m)
		end
	end
	-- texts: title, range (top right), moving-targets box round the MTI button label, data state
	text("GRND RADAR", -0.95, 0.97, "L", TH, pg)
	fnumber("%.0f", "F117_GR_RANGE", 0.78, 1.075, "R", pg)
	fcreate("NM", 0.82, 1.075, "L", pg)
	do
		local p, c = shown_when("F117_GR_MTI", 0.5, 1.5)
		local x, y = 1.24, MFD_OSB_XY[6][2]
		lines(polyline({{x - 0.05, y - 0.135}, {x + 0.05, y - 0.135}, {x + 0.05, y + 0.135}, {x - 0.05, y + 0.135}}, true),
			LW, pg, p, c, true)
		p, c = shown_when("F117_GR_STATUS", -0.5, 0.5)
		fcreate("NO DATA", 0, -0.30, "C", pg, p, c)
		p, c = shown_when("F117_GR_STATUS", 1.5, 2.5)
		fcreate("EXPORT OFF", 0, -0.30, "C", pg, p, c)
	end
end

-- page 9: STEER - the steerpoints keyed in on the CDU keypad (SYSTEM/ext_sys.lua BX.CDU, params F117_SP_*): the
-- steerpoint being edited (latitude, longitude, altitude; the entry in progress shows with a ">"), then a window of the
-- list around it (F117_SPW<r>_*). DMM = degrees + decimal minutes, DMS = degrees, minutes, seconds (F117_SP_FMT).
do
	local pg = page_root(MFD_PAGE_STEER)
	local FONT = MakeFont({class = "ceUITTF", ttf = "DejaVuLGCSansMono-Bold.ttf", size = 22}, {0, 255, 60, 255})
	local FS, FA, CW = 0.0075, 0.85, 0.100
	local function str(parent, x, y, align, sc, params, ctl, text, fmt)
		local e = CreateElement "ceStringPoly"
		e.name = name("sp")
		e.material = FONT
		e.alignment = (align == "L" and "LeftCenter") or (align == "R" and "RightCenter") or "CenterCenter"
		e.stringdefs = {FS * sc, FS * sc * FA, 0, 0}
		if fmt then e.formats = {fmt} else e.value = text end
		e.init_pos = {x * SX + OX, y * SY + OY}
		e.use_mipfilter = true
		return finish(e, parent, params, ctl)
	end
	local function T(parent, text, x, y, align, sc, parm, lo, hi)
		if parm then return str(parent, x, y, align, sc, {parm}, {{"parameter_in_range", 0, lo, hi}}, text) end
		return str(parent, x, y, align, sc, nil, nil, text)
	end
	local function N(parent, fmt, parm, x, y, align, sc)
		return str(parent, x, y, align, sc, {parm}, {{"text_using_parameter", 0, 0}}, nil, fmt)
	end
	local function G(parent, parm, lo, hi)                  -- an empty group shown while parm is in lo..hi
		local g = CreateElement "ceSimple"
		g.name = name("spg")
		g.init_pos = {0, 0}
		return finish(g, parent, {parm}, {{"parameter_in_range", 0, lo, hi}})
	end
	local SM = 0.7
	T(pg, "STEERPOINTS", -0.95, 0.97, "L", SM)
	T(pg, "AUTO", 0.95, 0.97, "R", SM, "F117_SP_MAN", -0.5, 0.5)
	T(pg, "MAN", 0.95, 0.97, "R", SM, "F117_SP_MAN", 0.5, 1.5)
	T(pg, "DMM", 0.0, 0.97, "C", SM, "F117_SP_FMT", -0.5, 0.5)
	T(pg, "DMS", 0.0, 0.97, "C", SM, "F117_SP_FMT", 0.5, 1.5)
	T(pg, "SP", -0.95, 0.80, "L", SM)
	N(pg, "%02.0f", "F117_SP_SEL", -0.65, 0.80, "L", SM)
	T(pg, "EDIT", 0, 0.80, "C", SM, "F117_SP_EDIT", 0.5, 1.5)
	T(pg, "INVALID", 0.95, 0.80, "R", SM, "F117_SP_ERR", 0.5, 1.5)
	-- the three entry lines; coordinates: hemisphere letter, degrees, minutes (DMM: with decimals), seconds (DMS)
	local fmts = {G(pg, "F117_SP_FMT", -0.5, 0.5), G(pg, "F117_SP_FMT", 0.5, 1.5)}
	for r = 1, 2 do
		local y = (r == 1) and 0.60 or 0.42
		local p = "F117_SP_R" .. r
		T(pg, (r == 1) and "LAT" or "LON", -0.85, y, "L", 0.85)
		T(pg, ">", -0.98, y, "L", 0.85, p .. "_ACT", 0.5, 1.5)
		T(pg, (r == 1) and "N" or "E", -0.45, y, "C", 0.85, p .. "_HEM", 0.5, 1.5)
		T(pg, (r == 1) and "S" or "W", -0.45, y, "C", 0.85, p .. "_HEM", 1.5, 2.5)
		local dmm, dms = G(fmts[1], p .. "_SET", 0.5, 1.5), G(fmts[2], p .. "_SET", 0.5, 1.5)
		N(dmm, "%03.0f", p .. "_D", 0.0, y, "R", 0.85)
		N(dmm, "%06.3f", p .. "_M", 0.60, y, "R", 0.85)
		N(dms, "%03.0f", p .. "_D", 0.0, y, "R", 0.85)
		N(dms, "%02.0f", p .. "_M", 0.30, y, "R", 0.85)
		N(dms, "%04.1f", p .. "_S", 0.75, y, "R", 0.85)
	end
	T(pg, "ALT", -0.85, 0.24, "L", 0.85)
	T(pg, ">", -0.98, 0.24, "L", 0.85, "F117_SP_ALT_ACT", 0.5, 1.5)
	local al = G(pg, "F117_SP_ALT_SET", 0.5, 1.5)
	N(al, "%05.0f", "F117_SP_ALT", 0.0, 0.24, "R", 0.85)
	T(al, "FT", 0.05, 0.24, "L", 0.85)
	-- the list: 8 rows (the selected one marked)
	local LS = 0.6
	local cw = CW * LS
	local x0 = -0.95
	for r = 1, 8 do
		local y = -0.08 - (r - 1) * 0.12
		local p = "F117_SPW" .. r
		T(pg, ">", x0 + 0.5 * cw, y, "C", LS, p .. "_SELROW", 0.5, 1.5)
		N(pg, "%02.0f", p .. "_NUM", x0 + 3.5 * cw, y, "R", LS)
		T(pg, "--", x0 + 6 * cw, y, "L", LS, p .. "_OK", -0.5, 0.5)
		local ok = G(pg, p .. "_OK", 0.5, 1.5)
		for side = 1, 2 do
			local h = (side == 1) and "LAT" or "LON"
			local c = function(n) return x0 + n * cw end
			local hemc, dend, mend, send
			local off = (side == 1) and 0 or 1
			T(ok, (side == 1) and "N" or "E", c(5 + off * 14), y, "C", LS, p .. "_" .. h:sub(1, 3) .. "H", 0.5, 1.5)
			T(ok, (side == 1) and "S" or "W", c(5 + off * 14), y, "C", LS, p .. "_" .. h:sub(1, 3) .. "H", 1.5, 2.5)
			local dmm, dms = G(ok, "F117_SP_FMT", -0.5, 0.5), G(ok, "F117_SP_FMT", 0.5, 1.5)
			local b = (side == 1) and 0 or 14
			N(dmm, "%03.0f", p .. "_" .. h .. "_D", c(9 + b), y, "R", LS)
			N(dmm, "%06.3f", p .. "_" .. h .. "_M", c(16 + b), y, "R", LS)
			local b2 = (side == 1) and 0 or 16
			N(dms, "%03.0f", p .. "_" .. h .. "_D", c(9 + b2), y, "R", LS)
			N(dms, "%02.0f", p .. "_" .. h .. "_M", c(12 + b2), y, "R", LS)
			N(dms, "%04.1f", p .. "_" .. h .. "_S", c(17 + b2), y, "R", LS)
		end
	end
end

-- Brief local feedback on either display, independent of the selected MFD page.
do
	local msg = CreateElement "ceSimple"
	msg.name = name("record")
	msg.init_pos = {0, 0}
	finish(msg, screen, shown_when("F117_REC_RESULT", -1.5, 20.5))
	lines({{-0.44, -1.06, 0.44, -1.06}}, 0.14, msg, nil, nil, true, MakeMaterial(nil, {0, 0, 0, 255}))
	local p, c = shown_when("F117_REC_RESULT", -1.5, -0.5)
	fcreate("NO POS", 0, -1.06, "C", msg, p, c)
	p, c = shown_when("F117_REC_RESULT", -0.5, 0.5)
	fcreate("FULL", 0, -1.06, "C", msg, p, c)
	local ok = CreateElement "ceSimple"
	ok.name = name("recorded")
	ok.init_pos = {0, 0}
	finish(ok, msg, shown_when("F117_REC_RESULT", 0.5, 20.5))
	fnumber("RCRD SP %02.0f", "F117_REC_RESULT", 0, -1.06, "C", ok)
end
