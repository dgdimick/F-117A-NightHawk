-------------------------------------------------------------------------------
-- F-117A RWR scope page
-- Green F-15C-style TEWS presentation: ring of dots every 30 degrees, centre
-- cross, threat symbols placed by bearing (angle) and signal strength (radius).
-- Symbol data comes from RWR/rwr.lua via F117_RWR_Sxx_* parameters.
-------------------------------------------------------------------------------
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
dofile(LockOn_Options.script_path .. "RWR/rwr_defs.lua")
dofile(LockOn_Options.script_path .. "RWR/rwr_labels.lua")	-- RWR_CODES
dofile(LockOn_Options.script_path .. "RWR/indicator/stroke_font.lua")

SetScale(FOV)

-- Drawn as a page of the MFD page file (STORES/indicator/page.lua page 7): it sets
-- RWR_PAGE_PARENT (the page's root element) and RWR_PAGE_SCALE (scope size) before dofile.
local PARENT = RWR_PAGE_PARENT
local K      = RWR_PAGE_SCALE or 1

local GREEN = RWR_GREEN
local mat   = MakeMaterial(nil, GREEN)

local serial = 0
local function name(prefix)
	serial = serial + 1
	return "f117_rwr_" .. prefix .. "_" .. serial
end

local BRT = RWR_PAGE_BRT          -- the MFD's brightness parameter (set by the MFD page file)
local function finish(e, parent, params, controllers)
	e.parent_element = parent and parent.name or nil
	if BRT and (e.vertices or e.stringdefs) then
		-- drawn shapes follow the MFD brightness (copies: shared tables stay clean)
		local ps, cs = {}, {}
		for i, p in ipairs(params or {}) do ps[i] = p end
		for i, c in ipairs(controllers or {}) do cs[i] = c end
		ps[#ps + 1] = BRT
		cs[#cs + 1] = {"opacity_using_parameter", #ps - 1}
		params, controllers = ps, cs
	end
	if params then
		e.element_params = params
		e.controllers    = controllers
	end
	-- no mip filtering: keeps small text and thin lines sharp instead of blurred
	e.use_mipfilter = false
	Add(e)
	return e
end

-- display only while the RWR is on
local ON = {"F117_RWR_ON"}

-- filled polygon (convex)
local function poly(verts, parent, params, controllers)
	local e = CreateElement "ceMeshPoly"
	e.name          = name("poly")
	e.primitivetype = "triangles"
	e.vertices      = verts
	e.indices       = buildConvexPolyIndices(#verts)
	e.material      = mat
	e.init_pos      = {0, 0}
	return finish(e, parent, params, controllers)
end

-- thick line segments {x1, y1, x2, y2}
local function lines(list, w, parent, params, controllers)
	local verts, inds = {}, {}
	local hw = w / 2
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
	local e = CreateElement "ceMeshPoly"
	e.name          = name("lines")
	e.primitivetype = "triangles"
	e.vertices      = verts
	e.indices       = inds
	e.material      = mat
	e.init_pos      = {0, 0}
	return finish(e, parent, params, controllers)
end

local function circle_segments(r, n, a0, a1)
	a0, a1 = a0 or 0, a1 or 2 * math.pi
	local list = {}
	for i = 0, n - 1 do
		local b0, b1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
		list[#list + 1] = {r * math.sin(b0), r * math.cos(b0), r * math.sin(b1), r * math.cos(b1)}
	end
	return list
end

-- visibility gate on a parameter
local function gate(param_name, lo, hi)
	return {param_name}, {{"parameter_in_range", 0, lo, hi}}
end

-------------------------------------------------------------------------------
-- root: everything hangs off this, hidden when the RWR is off
-------------------------------------------------------------------------------
local root = CreateElement "ceSimple"
root.name = name("root")
root.init_pos = {0, 0}
-- also needs electrical power (F117_ELEC_POWER, set by SYSTEM/ext_sys.lua)
finish(root, PARENT, {ON[1], "F117_MAIN_BUS"},
	{{"parameter_in_range", 0, 0.5, 1.5}, {"parameter_in_range", 1, 0.5, 1.5}})

-- scope (2026-11-19, user's reference picture): three range rings, short radial ticks
-- every 15 degrees outside the outer ring, and a pair of level bars across the outer ring
-- at 3 and 9 o'clock (with a short dash between them at their left end). All lines RWR_LINE_W.
do
	local W = RWR_LINE_W
	for _, r in ipairs(RWR_RINGS) do
		lines(circle_segments(K * r, 96), W, root)
	end
	local segs = {}
	for k = 0, 23 do
		if k % 6 ~= 0 or k % 12 == 0 then          -- none at 3 / 9 o'clock (the bars are there)
			local a = math.rad(15 * k)
			local s, c = math.sin(a), math.cos(a)
			segs[#segs + 1] = {K * RWR_TICK_R0 * s, K * RWR_TICK_R0 * c, K * RWR_TICK_R1 * s, K * RWR_TICK_R1 * c}
		end
	end
	local b0, b1, g, d = K * RWR_BAR_R0, K * RWR_BAR_R1, K * RWR_BAR_GAP, K * RWR_BAR_DASH
	for _, side in ipairs({-1, 1}) do
		local xa, xb = side * b0, side * b1
		local xl = math.min(xa, xb)                  -- left end of this pair
		segs[#segs + 1] = {xa, g, xb, g}
		segs[#segs + 1] = {xa, -g, xb, -g}
		segs[#segs + 1] = {xl, 0, xl + d, 0}
	end
	lines(segs, W, root)
end

-- launch warning: a ring just inside the outer one flashes while a missile launch is detected
lines(circle_segments(K * RWR_LAUNCH_R, 96), RWR_LINE_W, root, {"F117_RWR_LAUNCH"}, {{"parameter_in_range", 0, 0.5, 1.5}})

-------------------------------------------------------------------------------
-- threat symbols
-------------------------------------------------------------------------------
local H = RWR_TEXT_H
-- the same font and size as the STORES MFD pages (STORES/indicator/page.lua: DejaVu Sans Mono Bold, FONT_SCALE 0.0075 x FSZ 0.7)
local LABEL_FONT  = MakeFont({class = "ceUITTF", ttf = "DejaVuLGCSansMono-Bold.ttf", size = 22}, {0, 255, 60, 255})
local LABEL_SCALE = 0.0075 * 0.7
for i = 1, RWR_SLOTS do
	local p = string.format("F117_RWR_S%02d_", i)

	-- moving anchor
	local node = CreateElement "ceSimple"
	node.name = name("slot")
	node.init_pos = {0, 0}
	finish(node, root, {p .. "X", p .. "Y", p .. "V"}, {
		{"move_left_right_using_parameter", 0, GetScale() * K},
		{"move_up_down_using_parameter",    1, GetScale() * K},
		{"parameter_in_range",              2, 0.5, 1.5},
	})

	-- threat label: font text (2026-11-23, user: like the other MFD pages; was stroke letters), one fixed text per
	-- code, shown when CODE equals its number, centred on the symbol
	for k, code in ipairs(RWR_CODES) do
		local t = CreateElement "ceStringPoly"
		t.name = name("code")
		t.material = LABEL_FONT
		t.alignment = "CenterCenter"
		t.stringdefs = {LABEL_SCALE, LABEL_SCALE * 0.85, 0, 0}
		t.value = code
		t.init_pos = {0, 0}
		t.use_mipfilter = true
		finish(t, node, {p .. "CODE"}, {{"parameter_in_range", 0, k - 0.5, k + 0.5}})
	end

	local s, w = RWR_SYMBOL, RWR_LINE_W

	-- lock: diamond around the symbol
	local d = 0.13 * s
	local pa, ca = gate(p .. "LOCK", 0.5, 1.5)
	lines({{0, d, d, 0}, {d, 0, 0, -d}, {0, -d, -d, 0}, {-d, 0, 0, d}}, w, node, pa, ca)

	-- aircraft: "hat" above the symbol
	local pb, cb = gate(p .. "AIR", 0.5, 1.5)
	lines({{-0.07 * s, 0.09 * s, 0, 0.13 * s}, {0, 0.13 * s, 0.07 * s, 0.09 * s}}, w, node, pb, cb)

	-- ship: bar below the symbol
	local pc, cc = gate(p .. "SHIP", 0.5, 1.5)
	lines({{-0.07 * s, -0.10 * s, 0.07 * s, -0.10 * s}}, w, node, pc, cc)

	-- launch: circle around the symbol (flashes)
	local pd, cd = gate(p .. "LAUNCH", 0.5, 1.5)
	lines(circle_segments(0.15 * s, 24), w, node, pd, cd)
end
