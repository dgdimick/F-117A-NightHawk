-------------------------------------------------------------------------------
-- MFD MAP page - data and symbol placement (table MAPP). Drawn by STORES/indicator/map_page.lua;
-- constants in STORES/stores_defs.lua (MAP_*). The same file in the B-1B and F-117A mods: only
-- MAP_PREFIX differs, and what stores_defs.lua switches on (MAP_HAS_CDU, MAP_HAS_TCN_RADIO).
--
-- Everything is in screen units (x right, y up, the same scale across and up). The aircraft symbol
-- sits at (0, y0); "span" screen units from it = the selected range (the compass rose's ring).
-- Data from the export bridge: runways, wind / ground speed, TACAN stations, steerpoints (F-117A: the
-- CDU's) or mark points (B-1B), and the route (STORES/stores.lua's "nav" table).
-- The page's settings are shared by every MFD showing it.
-------------------------------------------------------------------------------
local PX = MAP_PREFIX
local function param(n) return get_param_handle(PX .. n) end
local function slot(n) return {x = param(n .. "_X"), y = param(n .. "_Y"), v = param(n .. "_V"), a = param(n .. "_A")} end

MAPP = {t = -1e9, n = 0, rwy = {}, range = MAP_RANGE_INIT}      -- .t .n .rwy are also read by STORES/fuel.lua

local M = {
	north = false, dep = false, rwy = true, rte = true, tcn = false, home = false, dclt = false,
	sel = nil,                                   -- nil = follow the current waypoint, else {kind, num}
	now = 0, hdg_exp = nil, gs = 0, wind_from = 0, wind_kt = 0, air_t = -1e9,
	sp = {t = -1e9, mask = 0, right = {}, ahead = {}},
	stn = {t = -1e9, n = 0},
	mark = {wait = nil, show = 0},
}
for i = 1, MAP_RWY_MAX do
	MAPP.rwy[i] = {right = 0, ahead = 0, rot = 0, name = {}}
	for k = 1, MAP_NAME_LEN do MAPP.rwy[i].name[k] = 0 end
end
for i = 1, SP_MAP_N do M.sp.right[i], M.sp.ahead[i] = 0, 0 end
for i = 1, MAP_TCN_MAX do M.stn[i] = {right = 0, ahead = 0, ch = 0} end

-------------------------------------------------------------------------------
-- parameters
local H = {rwy = {}, wp = {}, dot = {}, sp = {}, seg = {}, crs = {}, hl = {}, stn = {}, tick = {}, lbl = {}, half = {}, v = {}}
for i = 1, MAP_RWY_MAX do
	H.rwy[i] = slot("MAP_R" .. i)
	H.rwy[i].c = {}                              -- airfield label characters (MAP_NAME_CHARS position, 0 = blank)
	for k = 1, MAP_NAME_LEN do H.rwy[i].c[k] = param("MAP_R" .. i .. "_C" .. k) end
end
for i = 1, NAV_MAX do
	H.wp[i] = slot("MAP_W" .. i)
	H.wp[i].ld, H.wp[i].lv = param("MAP_W" .. i .. "_LD"), param("MAP_W" .. i .. "_LV")
end
for i = 1, (NAV_MAX - 1) * MAP_LEG_DOTS do H.dot[i] = slot("MAP_D" .. i) end
for i = 1, SP_MAP_N do
	H.sp[i] = slot("MAP_S" .. i)
	H.sp[i].n, H.sp[i].lv = param("MAP_S" .. i .. "_N"), param("MAP_S" .. i .. "_LV")
end
for k = 1, SP_MAP_SEGS do H.seg[k] = slot("MAP_SL" .. k) end
for k = 1, MAP_LINE_SEGS do H.crs[k] = slot("MAP_CL" .. k); H.hl[k] = slot("MAP_HL" .. k) end
for i = 1, MAP_TCN_MAX do
	H.stn[i] = slot("MAP_TS" .. i)
	H.stn[i].ch, H.stn[i].lv = param("MAP_TS" .. i .. "_CH"), param("MAP_TS" .. i .. "_LV")
end
for k = 0, 35 do H.tick[k] = slot("MAP_T" .. k) end
for k = 0, 11 do H.lbl[k] = slot("MAP_L" .. k) end
for k = 0, MAP_HALF_DOTS - 1 do H.half[k] = slot("MAP_H" .. k) end
H.own, H.selm, H.homem = slot("MAP_OWN"), slot("MAP_SEL"), slot("MAP_HOMEM")
for k = 1, MAP_NAME_LEN do H.v[k] = param("MAP_HOME_C" .. k) end

local P = {}
for _, n in ipairs({"MAP_LINK", "MAP_NORTH", "MAP_DEP", "MAP_DCLT", "MAP_RNG", "MAP_RNG_HALF", "MAP_HDG_NUM",
                    "MAP_SEL_KIND", "MAP_SEL_NUM", "MAP_SEL_BRG", "MAP_SEL_NM", "MAP_SEL_MIN", "MAP_SEL_SEC",
                    "MAP_SEL_TV", "MAP_AIR", "MAP_GS", "MAP_WDIR", "MAP_WKT", "MAP_HOME", "MAP_HOME_BRG",
                    "MAP_HOME_NM", "MAP_MARK_MSG", "MAP_MARK_NUM", "VSD_RANGE_KNOB"}) do P[n] = param(n) end
for n = 1, 20 do P["BOX" .. n] = param("MAP_BOX_" .. n) end

-- F-117A: MARK is stored by the CDU (SYSTEM/ext_sys.lua), which answers through these
local CDU = MAP_HAS_CDU and {sel = param("SP_SEL"), man = param("SP_MAN"), seq = param("MAP_MARK_SEQ"), slot = param("MAP_MARK_SP")} or nil
-- B-1B: the export bridge keeps the mark points; this counts the presses
local MARK_REQ = (not MAP_HAS_CDU) and param("MAP_MARK_REQ") or nil
local mark_count = 0

-------------------------------------------------------------------------------
function MAPP.init(dev)
	for k = 0, 4 do dev:listen_command(MAP_EXP_BASE + k) end
	for i = 1, MAP_RWY_MAX do
		for k = 1, 3 + MAP_NAME_LEN do dev:listen_command(MAP_EXP_BASE + 10 * i + k) end
	end
	for k = 0, 2 * SP_MAP_N do dev:listen_command(SP_MAP_EXP_BASE + k) end
	dev:listen_command(MAP_MARK_ACK)
	for k = 0, 3 * MAP_TCN_MAX do dev:listen_command(MAP_TCN_BASE + k) end
	dev:listen_command(MAP_CMD_RANGE_DOWN)
	dev:listen_command(MAP_CMD_RANGE_UP)
end

local function range_step(step)
	MAPP.range = math.max(1, math.min(#MAP_RANGES_NM, MAPP.range + step))
end

local function mark_done(slot_number)
	M.mark.wait = nil
	M.mark.show, M.mark.num = MAP_MARK_SHOW, slot_number
end

-- wind from (deg true) and speed (kt), nil while the export bridge is silent (also used by the NAV page)
function MAPP.wind(now)
	if (now - M.air_t) > STORES_TIMEOUT * 2 then return nil end
	return M.wind_from, M.wind_kt
end
-- true if the command belonged to the map
function MAPP.command(command, value, now)
	if command == MAP_CMD_RANGE_DOWN or command == MAP_CMD_RANGE_UP then
		range_step((command == MAP_CMD_RANGE_UP) and 1 or -1)
	elseif command >= MAP_EXP_BASE and command < MAP_EXP_BASE + 10 * (MAP_RWY_MAX + 1) then
		local d = command - MAP_EXP_BASE
		local i, k = math.floor(d / 10), d % 10
		if d == 0 then
			MAPP.n = math.max(0, math.min(MAP_RWY_MAX, math.floor(value + 0.5)))
			MAPP.t = now
		elseif d == 1 then M.hdg_exp = value                 -- heading the runway positions were worked out with (rad)
		elseif d == 2 then M.gs, M.air_t = value, now        -- ground speed, kt
		elseif d == 3 then M.wind_from = value               -- deg true
		elseif d == 4 then M.wind_kt = value
		elseif i >= 1 and i <= MAP_RWY_MAX then
			local r = MAPP.rwy[i]
			if k == 1 then r.right = value
			elseif k == 2 then r.ahead = value
			elseif k == 3 then r.rot = value
			elseif k <= 3 + MAP_NAME_LEN then r.name[k - 3] = math.floor(value + 0.5) end
		end
	elseif command >= SP_MAP_EXP_BASE and command <= SP_MAP_EXP_BASE + 2 * SP_MAP_N then
		local d = command - SP_MAP_EXP_BASE
		if d == 0 then
			M.sp.mask, M.sp.t = math.floor(value + 0.5), now
		else
			local i = math.floor((d + 1) / 2)
			if d % 2 == 1 then M.sp.right[i] = value else M.sp.ahead[i] = value end
		end
	elseif command == MAP_MARK_ACK then
		if M.mark.wait then mark_done(math.floor(value + 0.5)) end
	elseif command >= MAP_TCN_BASE and command <= MAP_TCN_BASE + 3 * MAP_TCN_MAX then
		local d = command - MAP_TCN_BASE
		if d == 0 then
			M.stn.n, M.stn.t = math.max(0, math.min(MAP_TCN_MAX, math.floor(value + 0.5))), now
		else
			local i, k = math.floor((d - 1) / 3) + 1, (d - 1) % 3
			local s = M.stn[i]
			if k == 0 then s.right = value elseif k == 1 then s.ahead = value else s.ch = math.floor(value + 0.5) end
		end
	else
		return false
	end
	return true
end

-- a press of a MAP page bezel button; what = the entry in MAP_OSB
function MAPP.press(what)
	if what == "RNG+" then range_step(1)
	elseif what == "RNG-" then range_step(-1)
	elseif what == "ORIENT" then M.north = not M.north
	elseif what == "CENTRE" then M.dep = not M.dep
	elseif what == "RWY" then M.rwy = not M.rwy
	elseif what == "RTE" then M.rte = not M.rte
	elseif what == "TCN" then M.tcn = not M.tcn
	elseif what == "HOME" then M.home = not M.home
	elseif what == "DCLT" then M.dclt = not M.dclt
	elseif what == "WP+" then M.step = (M.step or 0) + 1
	elseif what == "WP-" then M.step = (M.step or 0) - 1
	elseif what == "MARK" and not M.mark.wait then
		M.mark.wait, M.mark.show = MAP_MARK_WAIT, 0
		if CDU then
			M.mark.seq = math.floor((tonumber(CDU.seq:get()) or 0) + 0.5)
			pcall(dispatch_action, nil, MAP_CMD_MARK, 1)
		else
			mark_count = mark_count + 1
			MARK_REQ:set(mark_count)
		end
	end
end

-------------------------------------------------------------------------------
local function round(v) return math.floor(v + 0.5) end
local function wrap360(d) return d % 360 end

-- d: now, dt, hdg (true heading, deg, or nil), nav (route), nav_live
function MAPP.update(d)
	local now, nav = d.now, d.nav
	local hdg = d.hdg or 0
	local h = math.rad(hdg)
	local live    = (now - MAPP.t) <= STORES_TIMEOUT * 2
	local sp_live = (now - M.sp.t) <= STORES_TIMEOUT * 2
	local tcn_live = (now - M.stn.t) <= STORES_TIMEOUT * 2
	local clean = M.dclt

	local y0    = M.dep and MAP_DEP_Y0 or 0
	local span  = M.dep and MAP_DEP_SPAN or MAP_SPAN
	local unit  = span / (MAP_RANGES_NM[MAPP.range] * 1852)
	local turn  = M.north and 0 or h             -- how far the picture is turned from north-up

	-- is a point clear of the corner figures and on the glass? (xr, yr: screen units)
	local show_home = M.home and live and MAPP.n > 0
	local function on_glass(x, y)
		if math.abs(x) > MAP_VIEW_X or y > MAP_VIEW_TOP or y < MAP_VIEW_BOTTOM then return false end
		if not M.dep and x * x + (y - y0) ^ 2 > MAP_SHOW_R * MAP_SHOW_R then return false end
		if y > 0.76 and x < -0.55 then return false end                              -- selected point figures
		if not clean and y < -0.86 and x < -0.45 then return false end               -- ground speed / wind
		if show_home and y < -0.60 and x > 0.48 then return false end                -- home figures
		return true
	end
	local function near_own(x, y, rx, ry) return math.abs(x) < rx and math.abs(y - y0) < ry end

	-- metres right of / ahead of the nose -> screen position. he: the heading those metres were worked out with
	local function screen(right, ahead, he)
		if M.north then
			he = he or h
			right, ahead = right * math.cos(he) + ahead * math.sin(he), -right * math.sin(he) + ahead * math.cos(he)
		end
		return right * unit, y0 + ahead * unit
	end
	local function put(s, x, y, vis)
		s.v:set(vis and 1 or 0)
		if vis then s.x:set(x) s.y:set(y) end
		return vis
	end

	-- a line from screen point (ax, ay) to (bx, by) built from short pieces turned along it; only the pieces on
	-- the glass are drawn. gap_a / gap_b: left clear at the ends; dashed: every other piece. Returns pieces used.
	local function line(pool, used, ax, ay, bx, by, gap_a, gap_b, dashed)
		local dx, dy = bx - ax, by - ay
		local len = math.sqrt(dx * dx + dy * dy)
		if len <= gap_a + gap_b then return used end
		local ux, uy = dx / len, dy / len
		local mid = (0 - ax) * ux + (y0 - ay) * uy           -- distance along the line to the closest point to us
		local cx, cy = ax + ux * mid, ay + uy * mid
		local off2 = cx * cx + (cy - y0) ^ 2
		if off2 >= 4 then return used end                    -- passes more than 2 units away: off the glass
		local half = math.sqrt(4 - off2)
		local from, to = math.max(gap_a, mid - half), math.min(len - gap_b, mid + half)
		if to <= from then return used end
		local n = math.max(1, math.ceil((to - from) / MAP_SEG_LEN - 0.01))
		local rot = math.atan2(ux, uy)                       -- clockwise from straight up
		for j = 1, n do
			-- pieces end to end; the last one ends exactly at the end of the line
			local c = from + (j - 0.5) * MAP_SEG_LEN
			if j == n then c = math.max(to - MAP_SEG_LEN / 2, (from + to) / 2) end
			local x, y = ax + ux * c, ay + uy * c
			if (not dashed or j % 2 == 1) and on_glass(x, y) then
				local s = pool[used + 1]
				if not s then break end
				used = used + 1
				put(s, x, y, true)
				s.a:set(MAP_ROT_SIGN * rot)
			end
		end
		return used
	end
	local function clear(pool, used) for k = used + 1, #pool do pool[k].v:set(0) end end

	---------------------------------------------------------------- compass rose and half-range ring
	local R_TEXT = span - 0.12
	local function ring(s, bearing, radius, vis)
		local a = math.rad(bearing) - turn
		local x, y = radius * math.sin(a), y0 + radius * math.cos(a)
		put(s, x, y, vis and on_glass(x, y))
	end
	for k = 0, 35 do ring(H.tick[k], 10 * k, span, true) end
	for k = 0, 11 do ring(H.lbl[k], 30 * k, R_TEXT, true) end
	for k = 0, MAP_HALF_DOTS - 1 do ring(H.half[k], k * 360 / MAP_HALF_DOTS, span / 2, not clean) end

	---------------------------------------------------------------- own aircraft
	put(H.own, 0, y0, true)
	H.own.a:set(MAP_ROT_SIGN * (M.north and h or 0))

	---------------------------------------------------------------- runways / airfields
	for i = 1, MAP_RWY_MAX do
		local r, s = MAPP.rwy[i], H.rwy[i]
		local x, y = screen(r.right, r.ahead, M.hdg_exp)
		if put(s, x, y, live and M.rwy and not clean and i <= MAPP.n and on_glass(x, y)) then
			if r.rot == MAP_NO_DIRECTION then s.v:set(2)
			else s.a:set(MAP_ROT_SIGN * (r.rot + (M.north and (M.hdg_exp or h) or 0))) end
			-- the name is left off where it would lie on the aircraft symbol or under the heading box
			local ly = y + 0.135
			local hide = (math.abs(x) < 0.20 and ly > y0 - 0.12 and ly < y0 + 0.21) or ly > MAP_VIEW_TOP
			for k = 1, MAP_NAME_LEN do s.c[k]:set(hide and 0 or r.name[k]) end
		end
	end

	---------------------------------------------------------------- points that can be selected
	local points, current = {}, nil
	if d.nav_live then
		for i = 1, math.min(nav.n, NAV_MAX) do
			points[#points + 1] = {kind = 1, num = nav.num[i], right = nav.right[i], ahead = nav.ahead[i]}
			if nav.num[i] == nav.cur then current = #points end
		end
	end
	local cdu_sel = CDU and round(tonumber(CDU.sel:get()) or 0) or 0
	local cdu_man = CDU and (tonumber(CDU.man:get()) or 0) > 0.5
	for i = 1, SP_MAP_N do
		if sp_live and math.floor(M.sp.mask / 2 ^ (i - 1)) % 2 == 1 then
			points[#points + 1] = {kind = MAP_HAS_CDU and 2 or 3, num = i, right = M.sp.right[i], ahead = M.sp.ahead[i]}
			if cdu_man and i == cdu_sel then current = #points end         -- NAV knob MAN: the CDU's steerpoint
		end
	end
	-- the selected one: the pilot's choice while it exists, else the current one
	local pick = nil
	if M.sel then
		for k, p in ipairs(points) do if p.kind == M.sel.kind and p.num == M.sel.num then pick = k break end end
		if not pick then M.sel = nil end
	end
	pick = pick or current
	if M.step and #points > 0 then
		local k = pick or (M.step > 0 and 0 or 1)
		pick = (k - 1 + M.step) % #points + 1
		-- stepping back onto the current waypoint follows it again
		M.sel = (pick ~= current) and {kind = points[pick].kind, num = points[pick].num} or nil
	end
	M.step = nil
	local selected = pick and points[pick] or nil
	local function is_selected(kind, n) return selected ~= nil and selected.kind == kind and selected.num == n end

	---------------------------------------------------------------- route
	local show_rte = M.rte and not clean
	for i = 1, NAV_MAX do
		local s = H.wp[i]
		local x, y = screen(nav.right[i], nav.ahead[i])
		if put(s, x, y, show_rte and d.nav_live and i <= nav.n and on_glass(x, y)) then
			s.ld:set(nav.num[i] % 10)
			s.lv:set((near_own(x + 0.075, y, 0.12, 0.17) or is_selected(1, nav.num[i])) and 0 or 1)
		end
		if i < NAV_MAX then
			for k = 1, MAP_LEG_DOTS do
				local f = k / (MAP_LEG_DOTS + 1)
				local dx, dy = screen(nav.right[i] + (nav.right[i + 1] - nav.right[i]) * f,
				                      nav.ahead[i] + (nav.ahead[i + 1] - nav.ahead[i]) * f)
				put(H.dot[(i - 1) * MAP_LEG_DOTS + k], dx, dy,
				    show_rte and d.nav_live and i < nav.n and on_glass(dx, dy) and not near_own(dx, dy, 0.09, 0.15))
			end
		end
	end

	---------------------------------------------------------------- steerpoints (joined in number order) / mark points
	local used, prev_x, prev_y = 0, nil, nil
	for i = 1, SP_MAP_N do
		local on = sp_live and show_rte and math.floor(M.sp.mask / 2 ^ (i - 1)) % 2 == 1
		local s, vis = H.sp[i], false
		if on then
			local x, y = screen(M.sp.right[i], M.sp.ahead[i])
			if MAP_HAS_CDU and prev_x then
				used = line(H.seg, used, prev_x, prev_y, x, y, SP_MAP_HALF, SP_MAP_HALF)
			end
			prev_x, prev_y = x, y
			vis = on_glass(x, y)
			if vis then
				s.x:set(x) s.y:set(y) s.n:set(i)
				s.lv:set((near_own(x - 0.095, y, 0.14, 0.17) or is_selected(MAP_HAS_CDU and 2 or 3, i)) and 0 or 1)
			end
		end
		s.v:set(vis and ((CDU and i == cdu_sel) and 2 or 1) or 0)
	end
	clear(H.seg, used)

	---------------------------------------------------------------- selected point: marker, course line, figures
	local crs = 0
	if selected then
		local x, y = screen(selected.right, selected.ahead)
		put(H.selm, x, y, on_glass(x, y))
		crs = line(H.crs, 0, 0, y0, x, y, 0.16, 0.08)
		local brg = wrap360(hdg + math.deg(math.atan2(selected.right, selected.ahead)))
		local nm = math.sqrt(selected.right ^ 2 + selected.ahead ^ 2) / 1852
		P.MAP_SEL_KIND:set(selected.kind)
		P.MAP_SEL_NUM:set(selected.num)
		P.MAP_SEL_BRG:set(round(brg) % 360)
		P.MAP_SEL_NM:set(nm)
		local timed = (now - M.air_t) <= STORES_TIMEOUT * 2 and M.gs >= MAP_TTG_MIN_KT
		local secs = timed and round(nm / M.gs * 3600) or 0
		if secs > 999 * 60 + 59 then timed = false end
		P.MAP_SEL_TV:set(timed and 1 or 0)
		P.MAP_SEL_MIN:set(math.floor(secs / 60))
		P.MAP_SEL_SEC:set(secs % 60)
	else
		H.selm.v:set(0)
		P.MAP_SEL_KIND:set(0)
	end
	clear(H.crs, crs)

	---------------------------------------------------------------- HOME: the nearest airfield
	local hl = 0
	if show_home then
		local r = MAPP.rwy[1]                        -- the bridge sends the nearest first
		local x, y = screen(r.right, r.ahead, M.hdg_exp)
		put(H.homem, x, y, on_glass(x, y) and not near_own(x, y, 0.20, 0.20))
		hl = line(H.hl, 0, 0, y0, x, y, 0.16, 0.09, true)
		local base = math.deg(M.hdg_exp or h)
		P.MAP_HOME_BRG:set(round(wrap360(base + math.deg(math.atan2(r.right, r.ahead)))) % 360)
		P.MAP_HOME_NM:set(math.sqrt(r.right ^ 2 + r.ahead ^ 2) / 1852)
		for k = 1, MAP_NAME_LEN do H.v[k]:set(r.name[k]) end
	else
		H.homem.v:set(0)
	end
	clear(H.hl, hl)
	P.MAP_HOME:set(show_home and 1 or 0)

	---------------------------------------------------------------- TACAN stations
	for i = 1, MAP_TCN_MAX do
		local st, s = M.stn[i], H.stn[i]
		local x, y = screen(st.right, st.ahead)
		if put(s, x, y, M.tcn and not clean and tcn_live and i <= M.stn.n and on_glass(x, y)) then
			s.ch:set(st.ch)
			local ly = y - 0.105
			s.lv:set((math.abs(x) < 0.20 and ly > y0 - 0.12 and ly < y0 + 0.21) and 0 or 1)
		end
	end

	---------------------------------------------------------------- MARK
	if M.mark.wait then
		if CDU and round(tonumber(CDU.seq:get()) or 0) ~= M.mark.seq then
			mark_done(round(tonumber(CDU.slot:get()) or 0))
		else
			M.mark.wait = M.mark.wait - d.dt
			if M.mark.wait <= 0 then mark_done(0) end            -- no answer: failed
		end
	end
	local msg = 0
	if M.mark.show > 0 then
		M.mark.show = M.mark.show - d.dt
		msg = ((M.mark.num or 0) > 0) and 1 or 2
		P.MAP_MARK_NUM:set(M.mark.num or 0)
	end
	P.MAP_MARK_MSG:set(msg)

	---------------------------------------------------------------- figures and button boxes
	local air = (now - M.air_t) <= STORES_TIMEOUT * 2
	P.MAP_AIR:set((air and not clean) and 1 or 0)
	P.MAP_GS:set(M.gs)
	P.MAP_WDIR:set((round(M.wind_from) - 1) % 360 + 1)          -- north is 360
	P.MAP_WKT:set(M.wind_kt)
	P.MAP_LINK:set(live and 1 or 0)
	P.MAP_NORTH:set(M.north and 1 or 0)
	P.MAP_DEP:set(M.dep and 1 or 0)
	P.MAP_DCLT:set(clean and 1 or 0)
	local nm = MAP_RANGES_NM[MAPP.range]
	P.MAP_RNG:set(nm)
	P.MAP_RNG_HALF:set((nm % 1 ~= 0) and 1 or 0)
	P.MAP_HDG_NUM:set(round(hdg) % 360)
	for n, what in pairs(MAP_OSB) do
		local on = (what == "RWY" and M.rwy) or (what == "RTE" and M.rte) or (what == "TCN" and M.tcn)
			or (what == "HOME" and M.home) or (what == "DCLT" and M.dclt) or (what == "MARK" and M.mark.wait ~= nil)
		P["BOX" .. n]:set(on and 1 or 0)
	end
	P.VSD_RANGE_KNOB:set((MAPP.range - 1) * 0.125)           -- F-117A: outer ring, one eighth turn per range step
end
