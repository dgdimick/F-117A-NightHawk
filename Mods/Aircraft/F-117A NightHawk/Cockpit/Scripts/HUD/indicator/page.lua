-------------------------------------------------------------------------------
-- F-117A custom HUD page (2026-11-20): green F-15 style symbology, collimated, drawn with the
-- same line font as the MFDs. Data from HUD/hud.lua (F117_HUD_*).
-- Units: milliradians. Origin = the aircraft boresight, which is BORESIGHT_Y above the centre
-- of the HUD connectors (ILS-PLASHKA-*): the eye looks 4.86 deg down to that centre.
-- Everything is clipped to the combiner glass (measured from the eye: +-8.5 deg across,
-- -8.3 .. +6.7 deg about the boresight).
-------------------------------------------------------------------------------
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
dofile(LockOn_Options.script_path .. "RWR/indicator/stroke_font.lua")
dofile(LockOn_Options.script_path .. "STORES/stores_defs.lua")       -- ETS_MAX, ETS_CODES

SetScale(FOV)
-- Drawn twice: as the HUD (HUD device indicator) and as a page of the MFDs (STORES/indicator/page.lua, page 8): the MFD page file
-- sets HUD_PAGE_PARENT (the page's root element), HUD_PAGE_K (connector units per mrad = size on the screen) and
-- HUD_PAGE_BRT (the MFD's brightness parameter) before dofile.
local EMB_PARENT = HUD_PAGE_PARENT
local EMB_BRT    = HUD_PAGE_BRT or "F117_HUD2_BRT"
-- (2026-11-20) drawn like the MFDs (not collimated: that mode showed nothing in DCS). The layout
-- below is in mrad; K turns it into connector units (F117-HUD-*: 1 unit = 100 mrad from the eye).
-- (2026-11-21) The default eye (Config/View/SnapViews.lua [13]: x_trans 0.114, y_trans -0.045) is
-- 0.650 m from the HUD connector plane, not 0.764 m, so one connector unit (0.0767 m) is 117.6 mrad
-- as seen from it: K = 1 / 117.6. (With 0.01 the pod reticle sat ~11 mrad low on its target.)
local K = HUD_PAGE_K or (1 / 117.6)

-- layout settings
local BORESIGHT_Y  = 100                       -- mrad above the HUD connector centre (F117-HUD-CENTER),
                                               -- as seen from the default eye (6.5 cm above it, 0.650 m away)
local GLASS        = {x0 = -146, x1 = 146, y0 = -143, y1 = 115}   -- clip, boresight frame
local HUD_ROLL_SIGN = 1                        -- -1 if the pitch ladder turns the wrong way when you roll
local USE_CLIP      = false                    -- true: clip everything to the clear view (stencil)
CLIP_POD            = false                    -- clip the pod reticle to the clear view (stencil: hid it
                                               -- completely in DCS, 2026-11-20; hud.lua keeps it in view)
CLIP_NOW            = false                    -- (set while the clipped elements are made)
-- on the MFD (2026-11-23, user): the same hue as the other MFD pages ({0, 255, 60}) but dimmer - at full strength the
-- HUD copy looked too bright / whitish in the DAY setting
local GREEN = EMB_PARENT and {0, 175, 42, 255} or {40, 255, 90, 255}
local LW    = EMB_PARENT and 1.9 or 1.3        -- line width (mrad)
local TH    = 8.5                              -- text height (mrad)
local mat   = MakeMaterial(nil, GREEN)
-- the MFD copy of this page writes its text with the MFD pages' real font (string elements), one character as
-- wide as one digit step; the HUD itself stays line-drawn
local FONT     = EMB_PARENT and MakeFont({class = "ceUITTF", ttf = "DejaVuLGCSansMono-Bold.ttf", size = 22}, GREEN)
local FONT_FIT = 1.35
local DEG   = 1000 * math.pi / 180             -- mrad per degree (pitch ladder, 1:1 with the world)

local serial = 0
local function name(p) serial = serial + 1; return "f117_hud_" .. p .. "_" .. serial end

-- every element: clipped to the glass; drawn shapes follow the HUD brightness (F117_HUD2_BRT)
local function finish(e, parent, params, controllers)
	parent = parent or EMB_PARENT
	e.parent_element = parent and parent.name or nil
	local ps, cs = {}, {}
	for i, p in ipairs(params or {}) do ps[i] = p end
	for i, c in ipairs(controllers or {}) do cs[i] = c end
	if e.vertices or e.stringdefs then
		ps[#ps + 1] = EMB_BRT
		cs[#cs + 1] = {"opacity_using_parameter", #ps - 1}
	end
	if #ps > 0 then e.element_params, e.controllers = ps, cs end
	if USE_CLIP or CLIP_NOW then
		e.h_clip_relation = h_clip_relations.COMPARE
		e.level = DEFAULT_LEVEL + 1
	end
	e.use_mipfilter = false
	Add(e)
	return e
end
local function node(parent, x, y, params, controllers)
	local e = CreateElement "ceSimple"
	e.name = name("node")
	e.init_pos = {(x or 0) * K, (y or 0) * K}
	return finish(e, parent, params, controllers)
end
local function lines(list, w, parent, params, controllers)
	local verts, inds = {}, {}
	local hw = (w or LW) / 2 * K
	for _, s in ipairs(list) do
		local s = {s[1] * K, s[2] * K, s[3] * K, s[4] * K}
		local dx, dy = s[3] - s[1], s[4] - s[2]
		local len = math.sqrt(dx * dx + dy * dy)
		if len > 0 then
			local nx, ny = -dy / len * hw, dx / len * hw
			local b = #verts
			verts[b + 1] = {s[1] + nx, s[2] + ny}; verts[b + 2] = {s[3] + nx, s[4] + ny}
			verts[b + 3] = {s[3] - nx, s[4] - ny}; verts[b + 4] = {s[1] - nx, s[2] - ny}
			for _, i in ipairs({0, 1, 2, 0, 2, 3}) do inds[#inds + 1] = b + i end
		end
	end
	if #verts == 0 then return end
	local e = CreateElement "ceMeshPoly"
	e.name = name("lines"); e.primitivetype = "triangles"
	e.vertices, e.indices, e.material, e.init_pos = verts, inds, mat, {0, 0}
	return finish(e, parent, params, controllers)
end
local function polyline(pts, closed)
	local l = {}
	for i = 1, #pts - 1 do l[#l + 1] = {pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2]} end
	if closed then l[#l + 1] = {pts[#pts][1], pts[#pts][2], pts[1][1], pts[1][2]} end
	return l
end
local function circle(r, n, cx, cy)
	local p = {}
	for k = 0, n - 1 do local a = 2 * math.pi * k / n; p[#p + 1] = {(cx or 0) + r * math.sin(a), (cy or 0) + r * math.cos(a)} end
	return polyline(p, true)
end
local function offset(segs, dx, dy)
	for _, s in ipairs(segs) do s[1], s[2], s[3], s[4] = s[1] + dx, s[2] + dy, s[3] + dx, s[4] + dy end
	return segs
end
local function text(str, x, y, align, parent, params, controllers, h)
	h = h or TH
	if EMB_PARENT then
		local e = CreateElement "ceStringPoly"
		e.name = name("text")
		e.material = FONT
		e.alignment = (align == "L" and "LeftCenter") or (align == "R" and "RightCenter") or "CenterCenter"
		local sc = FONT_FIT * h * K / 19
		e.stringdefs = {sc, sc * 0.85, 0, 0}
		e.value = str
		e.init_pos = {x * K, y * K}
		return finish(e, parent, params, controllers)
	end
	local w = stroke_text_width(str, h)
	if align == "L" then x = x + w / 2 elseif align == "R" then x = x - w / 2 end
	return lines(offset(stroke_text_segments(str, h), x, y), LW, parent, params, controllers)
end
local function when(p, lo, hi) return {p}, {{"parameter_in_range", 0, lo, hi}} end
-- a number drawn digit by digit (F117_HUD_<name>_D1..n, -1 = blank); a decimal point before
-- the last `dec` digits. Returns the x after the number.
local function digits(nm, n, x_left, y, parent, dec)
	local step = (STROKE_W + STROKE_GAP) * TH
	local x = x_left
	for k = 1, n do
		if dec and k == n - dec + 1 then
			text(".", x + STROKE_W * TH / 2 - step * 0.3, y, "C", parent)
			x = x + step * 0.4
		end
		for d = 0, 9 do
			local p, c = when(string.format("F117_HUD_%s_D%d", nm, k), d - 0.5, d + 0.5)
			text(tostring(d), x + STROKE_W * TH / 2, y, "C", parent, p, c)
		end
		x = x + step
	end
	return x
end

-------------------------------------------------------------------------------
-- glass clip (stencil), then the root at the boresight (needs power: F117_HUD_ON)
-------------------------------------------------------------------------------
if USE_CLIP or CLIP_POD then
	-- the clear view between the canopy frame posts (boresight frame, mrad; from a DCS screenshot)
	local V = {{-86, 112}, {86, 112}, {130, -110}, {135, -140}, {-135, -140}, {-130, -110}}
	local c = CreateElement "ceMeshPoly"
	c.name = name("clip")
	c.primitivetype = "triangles"
	c.vertices = {}
	for i, v in ipairs(V) do c.vertices[i] = {v[1] * K, (v[2] + BORESIGHT_Y) * K} end
	c.indices = buildConvexPolyIndices(#V)
	c.material = mat
	c.init_pos = {0, 0}
	c.h_clip_relation = h_clip_relations.INCREASE_IF_LEVEL
	c.level = DEFAULT_LEVEL
	c.isvisible = false
	Add(c)
end
-- (as an MFD page the picture is centred on the screen and shown by the page; the HUD switch / SYM knob do not apply)
local root
if EMB_PARENT then
	root = node(nil, 0, 22)
else
	root = node(nil, 0, BORESIGHT_Y, {"F117_HUD_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
end

-------------------------------------------------------------------------------
-- waterline (boresight) and flight path marker
-------------------------------------------------------------------------------
lines(polyline({{-24, 0}, {-11, 0}, {-5.5, -6}, {0, 0}, {5.5, -6}, {11, 0}, {24, 0}}), LW, root)
-- (flight path marker: on the pitch ladder, see below)

-------------------------------------------------------------------------------
-- pitch ladder: turns with the roll about the boresight, moves with the pitch (1:1)
-------------------------------------------------------------------------------
local horizon_frame
do
	local rollnode = node(root, 0, 0, {"F117_HUD_ROLL"}, {{"rotate_using_parameter", 0, HUD_ROLL_SIGN}})
	horizon_frame = node(rollnode, 0, 0, {"F117_HUD_PITCH"}, {{"move_up_down_using_parameter", 0, -GetScale() * K}})
	-- horizon
	lines({{-150, 0, -24, 0}, {24, 0, 150, 0}}, LW, horizon_frame,
		{"F117_HUD_PITCH_DEG"}, {{"parameter_in_range", 0, -4, 8}})
	for p = -85, 85, 5 do
		if p ~= 0 then
			local y = p * DEG
			local pr, cr = when("F117_HUD_PITCH_DEG", p - 4, p + 8)
			local rung = node(horizon_frame, 0, y, pr, cr)
			local tick = (p > 0) and -5 or 5
			if p > 0 then
				lines({{-62, 0, -24, 0}, {-62, 0, -62, tick}, {24, 0, 62, 0}, {62, 0, 62, tick}}, LW, rung)
			else
				local segs = {}
				for _, sx in ipairs({-1, 1}) do
					for k = 0, 2 do
						local a = 24 + k * 14
						segs[#segs + 1] = {sx * a, 0, sx * (a + 8), 0}
					end
					segs[#segs + 1] = {sx * 62, 0, sx * 62, tick}
				end
				lines(segs, LW, rung)
			end
			local lbl = tostring(math.abs(p))
			text(lbl, -68, tick / 2, "R", rung)
			text(lbl, 68, tick / 2, "L", rung)
		end
	end
end

-- flight path marker: on the ladder (horizon frame) at the climb angle and the sideslip
-- (F117_HUD_FPM_X / _Y from HUD/hud.lua), turned back by the roll so it stays upright
do
	local at = node(horizon_frame, 0, 0, {"F117_HUD_FPM_X", "F117_HUD_FPM_Y"},
		{{"move_left_right_using_parameter", 0, GetScale() * K}, {"move_up_down_using_parameter", 1, GetScale() * K}})
	local fpm = node(at, 0, 0, {"F117_HUD_ROLL"}, {{"rotate_using_parameter", 0, -HUD_ROLL_SIGN}})
	lines(circle(5, 16), LW, fpm)
	lines({{-15, 0, -5, 0}, {5, 0, 15, 0}, {0, 5, 0, 11}}, LW, fpm)
end

-- ILS steering circle (HUD/hud.lua ILS, inside the beams): horizon frame like the flight path marker, put there
-- relative to it; the marker goes into the circle when the jet is on the localizer and glidepath
do
	local cue = node(horizon_frame, 0, 0, {"F117_HUD_ILS_CX", "F117_HUD_ILS_CY", "F117_HUD_ILS_LOC"},
		{{"move_left_right_using_parameter", 0, GetScale() * K}, {"move_up_down_using_parameter", 1, GetScale() * K},
		 {"parameter_in_range", 2, 0.5, 1.5}})
	local up = node(cue, 0, 0, {"F117_HUD_ROLL"}, {{"rotate_using_parameter", 0, -HUD_ROLL_SIGN}})
	lines(circle(9, 18), LW, up)
	lines({{0, 9, 0, 14}, {0, -9, 0, -14}, {9, 0, 14, 0}, {-9, 0, -14, 0}}, LW, up)
end
-- steerpoint diamond (HUD/hud.lua STR; CDU NAV knob on MAN or the STR autopilot): where the selected steerpoint is in the
-- world (horizon frame, bearing across, elevation up), turned back by the roll so it stays upright
do
	local at = node(horizon_frame, 0, 0, {"F117_HUD_SP_X", "F117_HUD_SP_Y", "F117_HUD_SP_V"}, {
		{"move_left_right_using_parameter", 0, GetScale() * K},
		{"move_up_down_using_parameter", 1, GetScale() * K},
		{"parameter_in_range", 2, 0.5, 1.5}})
	local up = node(at, 0, 0, {"F117_HUD_ROLL"}, {{"rotate_using_parameter", 0, -HUD_ROLL_SIGN}})
	lines(polyline({{0, 9}, {9, 0}, {0, -9}, {-9, 0}}, true), LW, up)
end
-- CCRP bomb steering (HUD/hud.lua WPN; bomb selected, TV pod locked): azimuth steering line,
-- world-vertical through the target's bearing (horizon frame, centred on the boresight) - fly the
-- flight path marker onto it; release cue bar on the line, sliding down to the marker at release
do
	local asl = node(horizon_frame, 0, 0, {"F117_HUD_ASL_X", "F117_HUD_PITCH", "F117_HUD_ASL_V"}, {
		{"move_left_right_using_parameter", 0, GetScale() * K},
		{"move_up_down_using_parameter", 1, GetScale() * K},
		{"parameter_in_range", 2, 0.5, 1.5}})
	lines({{0, -110, 0, 80}}, LW, asl)
	local cue = node(horizon_frame, 0, 0, {"F117_HUD_ASL_X", "F117_HUD_RCUE_Y", "F117_HUD_RCUE_V"}, {
		{"move_left_right_using_parameter", 0, GetScale() * K},
		{"move_up_down_using_parameter", 1, GetScale() * K},
		{"parameter_in_range", 2, 0.5, 1.5}})
	lines({{-12, 0, 12, 0}}, LW * 1.6, cue)
end

-------------------------------------------------------------------------------
-- pod reticle (FLIR TV pod / DLIR Fantasmagoria pod on): over the pod's target while locked
-- (horizon frame: bearing across, elevation up), at the boresight while not
-------------------------------------------------------------------------------
CLIP_NOW = CLIP_POD           -- the reticle's elements are clipped to the clear view (stencil)
do
	local function reticle(parent)
		local s, g = 14, 5
		lines({{-s, -s, -g, -s}, {g, -s, s, -s}, {s, -s, s, -g}, {s, g, s, s},
		       {s, s, g, s}, {-g, s, -s, s}, {-s, s, -s, g}, {-s, -g, -s, -s},
		       {-4, 0, 4, 0}, {0, -4, 0, 4}}, LW, parent)
	end
	local on = node(root, 0, 0, {"F117_HUD_POD_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	reticle(node(on, 0, 0, {"F117_HUD_POD_LOCK"}, {{"parameter_in_range", 0, -0.5, 0.5}}))
	local onl = node(horizon_frame, 0, 0, {"F117_HUD_POD_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	local at = node(onl, 0, 0, {"F117_HUD_POD_X", "F117_HUD_POD_Y", "F117_HUD_POD_LOCK"}, {
		{"move_left_right_using_parameter", 0, GetScale() * K},
		{"move_up_down_using_parameter", 1, GetScale() * K},
		{"parameter_in_range", 2, 0.5, 1.5}})
	-- turned back by the roll, so the reticle stays upright on the glass
	reticle(node(at, 0, 0, {"F117_HUD_ROLL"}, {{"rotate_using_parameter", 0, -HUD_ROLL_SIGN}}))
end
CLIP_NOW = false

-------------------------------------------------------------------------------
-- Fantasmagoria pod (DLIR knob on; HUD/hud.lua F117_ETS_*), as the Su-25T SEAD HUD: a diamond on
-- each radar in the pod's scan zone with its type code below; the locked one becomes a circle.
-- The square ARM cursor (HUD frame) is slewed with the target designator keys.
-------------------------------------------------------------------------------
do
	local on = node(horizon_frame, 0, 0, {"F117_ETS_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	for i = 1, ETS_MAX do
		local pre = "F117_ETS_S" .. i .. "_"
		local at = node(on, 0, 0, {pre .. "X", pre .. "Y", pre .. "V"}, {
			{"move_left_right_using_parameter", 0, GetScale() * K},
			{"move_up_down_using_parameter", 1, GetScale() * K},
			{"parameter_in_range", 2, 0.5, 2.5}})
		local up = node(at, 0, 0, {"F117_HUD_ROLL"}, {{"rotate_using_parameter", 0, -HUD_ROLL_SIGN}})
		-- diamond (detected) / circle (locked)
		lines(polyline({{0, 7}, {7, 0}, {0, -7}, {-7, 0}}, true), LW, up, {pre .. "V"}, {{"parameter_in_range", 0, 0.5, 1.5}})
		lines(circle(7, 16), LW, up, {pre .. "V"}, {{"parameter_in_range", 0, 1.5, 2.5}})
		for k, e in ipairs(ETS_CODES) do
			text(e[2], 0, -16, "C", up, {pre .. "C"}, {{"parameter_in_range", 0, k - 0.5, k + 0.5}}, TH * 0.85)
		end
	end
	local onr = node(root, 0, 0, {"F117_ETS_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	local cur = node(onr, 0, 0, {"F117_ETS_CX", "F117_ETS_CY"},
		{{"move_left_right_using_parameter", 0, GetScale() * K}, {"move_up_down_using_parameter", 1, GetScale() * K}})
	lines(polyline({{-11, -11}, {11, -11}, {11, 11}, {-11, 11}}, true), LW, cur)
	-- mode and the locked radar's range (km)
	text("ARM", -108, -132, "L", onr)
	local lk = node(onr, 0, 0, {"F117_ETS_LOCK"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("TGT", -108, -147, "L", lk)
	local x = digits("ETSR", 3, -108 + stroke_text_width("TGT ", TH), -147, lk, 1)
	text("KM", x + 3, -147, "L", lk)
	-- launch authorized (the jet's own cue): the missile can be fired
	text("LA", -108, -162, "L", onr, {"F117_ETS_LA"}, {{"parameter_in_range", 0, 0.5, 1.5}})
end

-------------------------------------------------------------------------------
-- heading tape (top): 5 mrad per degree, numbers every 10 deg ("01" = 010), caret, waypoint cue
-------------------------------------------------------------------------------
do
	local TY = 108
	local tape = node(root, 0, TY, {"F117_HUD_HDG"}, {{"move_left_right_using_parameter", 0, -5 * GetScale() * K}})
	for d = -20, 380, 5 do
		local p, c = when("F117_HUD_HDG", d - 18, d + 18)       -- +-90 mrad: inside the frame posts (+-103)
		local x = d * 5
		local major = (d % 10 == 0)
		lines({{x, 0, x, major and 6 or 3}}, LW, tape, p, c)
		if major then
			local h = d % 360
			if h == 0 then h = 360 end
			text(string.format("%02d", math.floor(h / 10)), x, 13, "C", tape, p, c)
		end
	end
	lines(polyline({{-4, -8}, {0, -2}, {4, -8}}), LW, root and node(root, 0, TY))
	-- waypoint steering cue under the tape
	local cue = node(root, 0, TY, {"F117_HUD_STEER_X", "F117_HUD_STEER_V"},
		{{"move_left_right_using_parameter", 0, GetScale() * K}, {"parameter_in_range", 1, 0.5, 1.5}})
	lines({{0, -3, 0, -10}, {-3, -10, 3, -10}}, LW, cue)
	-- TV pod target bearing: closed triangle under the tape (sits round the centre caret when the
	-- nose points at the target) (F117_HUD_POD_TAPE_X / _V, HUD/hud.lua)
	local pt = node(root, 0, TY, {"F117_HUD_POD_TAPE_X", "F117_HUD_POD_TAPE_V"},
		{{"move_left_right_using_parameter", 0, GetScale() * K}, {"parameter_in_range", 1, 0.5, 1.5}})
	lines(polyline({{-6, -12}, {0, -1}, {6, -12}}, true), LW, pt)
	-- TACAN station (HUD/hud.lua TCN): diamond under the tape at the station's bearing (at the tape's
	-- end when it is off the tape), and a chevron pair under the caret on the side to turn towards
	local td = node(root, 0, TY, {"F117_HUD_TCN_X", "F117_HUD_TCN_SIG"},
		{{"move_left_right_using_parameter", 0, GetScale() * K}, {"parameter_in_range", 1, 0.5, 1.5}})
	lines(polyline({{0, -14}, {5, -19}, {0, -24}, {-5, -19}}, true), LW, td)
	local function chevrons(dir)
		local c = node(root, 0, TY - 34, {"F117_HUD_TCN_SIG", "F117_HUD_TCN_DIR"},
			{{"parameter_in_range", 0, 0.5, 1.5}, {"parameter_in_range", 1, dir - 0.5, dir + 0.5}})
		for _, x in ipairs({dir * 12, dir * 22}) do
			lines({{x - dir * 4, 7, x + dir * 3, 0}, {x + dir * 3, 0, x - dir * 4, -7}}, LW * 1.4, c)
		end
	end
	chevrons(-1); chevrons(1)
	-- ILS (HUD/hud.lua ILS): a small circle on the tape at the ILS, a single chevron pair lower down when it is
	-- off the tape
	local il = node(root, 0, TY, {"F117_HUD_ILS_X", "F117_HUD_ILS_SIG"},
		{{"move_left_right_using_parameter", 0, GetScale() * K}, {"parameter_in_range", 1, 0.5, 1.5}})
	lines(circle(4.5, 14, 0, -31), LW, il)
	local function ils_chevrons(dir)
		local c = node(root, 0, TY - 52, {"F117_HUD_ILS_SIG", "F117_HUD_ILS_DIR"},
			{{"parameter_in_range", 0, 0.5, 1.5}, {"parameter_in_range", 1, dir - 0.5, dir + 0.5}})
		lines({{dir * 30 - dir * 3, 5, dir * 30 + dir * 2, 0}, {dir * 30 + dir * 2, 0, dir * 30 - dir * 3, -5}}, LW * 1.4, c)
		lines(circle(4, 12, dir * 40, 0), LW, c)
	end
	ils_chevrons(-1); ils_chevrons(1)
end

-------------------------------------------------------------------------------
-- selected weapon and rounds left (lower right, under R), bomb release cue under it:
-- "REL 12" seconds to release, "DROP" now, "PAST" over the release point (HUD/hud.lua WPN)
-------------------------------------------------------------------------------
do
	local step = (STROKE_W + STROKE_GAP) * TH
	for k, e in ipairs(STORES_LABELS) do
		text(e[2], 50, -132, "L", root, {"F117_HUD_WPN_LBL"}, {{"parameter_in_range", 0, k - 0.5, k + 0.5}})
	end
	local w = node(root, 0, 0, {"F117_HUD_WPN_LBL"}, {{"parameter_in_range", 0, 0.5, 99}})
	digits("WCNT", 2, 100 - 2 * step, -132, w)
	local function cue(v) return node(root, 0, 0, {"F117_HUD_REL_V"}, {{"parameter_in_range", 0, v - 0.5, v + 0.5}}) end
	local c1 = cue(1)
	text("REL", 50, -147, "L", c1)
	digits("REL", 2, 50 + stroke_text_width("REL ", TH), -147, c1)
	text("DROP", 50, -147, "L", cue(2))
	text("PAST", 50, -147, "L", cue(3))
end

-------------------------------------------------------------------------------
-- speed and altitude boxes, AoA, Mach, G, waypoint, radar altitude
-------------------------------------------------------------------------------
do
	local step = (STROKE_W + STROKE_GAP) * TH
	-- (2026-11-20: pulled in to clear the canopy frame posts beside the HUD; clear view from the
	-- eye about +-88 mrad at the heading tape, +-110 at the boxes, +-129 at the bottom lines)
	-- airspeed (kt), left box
	lines(polyline({{-100, -24}, {-60, -24}, {-60, -6}, {-100, -6}}, true), LW, root)
	digits("IAS", 3, -60 - 4 - 3 * step, -15, root)
	-- altitude (ft), right box
	lines(polyline({{50, -24}, {100, -24}, {100, -6}, {50, -6}}, true), LW, root)
	digits("ALT", 5, 100 - 3 - 5 * step, -15, root)
	-- angle of attack (deg) "AOA 10.0"
	text("AOA", -100, -38, "L", root)
	digits("AOA", 3, -100 + stroke_text_width("AOA ", TH), -38, root, 1)
	-- Mach "M 0.85" and G "G 1.0"
	text("M", -108, -102, "L", root)
	digits("MACH", 3, -108 + stroke_text_width("M ", TH), -102, root, 2)
	text("G", -108, -117, "L", root)
	digits("G", 2, -108 + stroke_text_width("G ", TH), -117, root, 1)
	-- TACAN (function knob at REC / T/R): "TCN 125X", then "BRG 270" and "DME 42.5" (T/R), or "NO SIG"
	local tc = node(root, 0, 0, {"F117_HUD_TCN_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("TCN", -100, -52, "L", tc)
	local tx = digits("TCN", 3, -100 + stroke_text_width("TCN ", TH), -52, tc)
	text("X", tx + 1, -52, "L", tc, {"F117_HUD_TCN_Y"}, {{"parameter_in_range", 0, -0.5, 0.5}})
	text("Y", tx + 1, -52, "L", tc, {"F117_HUD_TCN_Y"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("NO SIG", -100, -67, "L", tc, {"F117_HUD_TCN_SIG"}, {{"parameter_in_range", 0, -0.5, 0.5}})
	local tb = node(tc, 0, 0, {"F117_HUD_TCN_SIG"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("BRG", -100, -67, "L", tb)
	digits("TBRG", 3, -100 + stroke_text_width("BRG ", TH), -67, tb)
	local tm = node(tb, 0, 0, {"F117_HUD_TCN_DME"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("DME", -100, -82, "L", tm)
	digits("TDME", 4, -100 + stroke_text_width("DME ", TH), -82, tm, 1)
	-- ILS (PWR knob on): "ILS 108.30" and "DME 12.3" (range to the ILS), or "NO SIG"
	local il2 = node(root, 0, 0, {"F117_HUD_ILS_ON"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("ILS", 40, -52, "L", il2)
	digits("ILSF", 5, 40 + stroke_text_width("ILS ", TH), -52, il2, 2)
	text("NO SIG", 40, -67, "L", il2, {"F117_HUD_ILS_SIG"}, {{"parameter_in_range", 0, -0.5, 0.5}})
	local il3 = node(il2, 0, 0, {"F117_HUD_ILS_DME"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("DME", 40, -67, "L", il3)
	digits("ILSD", 4, 40 + stroke_text_width("DME ", TH), -67, il3, 1)
	-- waypoint "W02 11.1" (number, distance in nm)
	local wp = node(root, 0, 0, {"F117_HUD_WP_V"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("W", 50, -102, "L", wp, {"F117_HUD_SPMODE"}, {{"parameter_in_range", 0, -0.5, 0.5}})
	text("S", 50, -102, "L", wp, {"F117_HUD_SPMODE"}, {{"parameter_in_range", 0, 0.5, 1.5}})      -- steerpoint "S03 26.9"
	local x = digits("WPN", 2, 50 + stroke_text_width("W", TH) + 1, -102, wp)
	digits("WPD", 4, x + step * 0.6, -102, wp, 1)
	-- radar altitude below 5000 ft "R 1234"
	local ra = node(root, 0, 0, {"F117_HUD_RALT_V"}, {{"parameter_in_range", 0, 0.5, 1.5}})
	text("R", 50, -117, "L", ra)
	digits("RALT", 4, 50 + stroke_text_width("R ", TH), -117, ra)
end
