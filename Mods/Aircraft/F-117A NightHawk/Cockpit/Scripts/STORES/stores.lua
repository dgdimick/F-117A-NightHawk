-------------------------------------------------------------------------------
-- F-117A STORES page - data
-- Stations come from the export bridge (Scripts/F-117A_RWR_Export.lua, which
-- reads LoGetPayloadInfo); fuel from the aircraft. Everything is published as
-- NUMBERS (F117_ST_*) for STORES/indicator/page.lua - no text parameters.
-------------------------------------------------------------------------------
dofile(LockOn_Options.script_path .. "STORES/stores_defs.lua")

dofile(LockOn_Options.script_path .. "STORES/fuel.lua")          -- FUEL page figures (table FUEL)

dofile(LockOn_Options.script_path .. "STORES/engine.lua")        -- ENGINE page figures (table ENG)

dofile(LockOn_Options.script_path .. "STORES/flight.lua")        -- FLIGHT page figures (table FLT)

dofile(LockOn_Options.script_path .. "STORES/nav.lua")           -- NAV page figures (table NAVP)

dofile(LockOn_Options.script_path .. "STORES/map.lua")           -- MAP page (table MAPP)

local dev = GetSelf()
local DT = 0.1
make_default_activity(DT)
local sensor_data = get_base_data()

local function param(n) return get_param_handle(n) end

local P = {
	on    = param("F117_ST_ON"),
	link  = param("F117_ST_LINK"),     -- 1 when export data is arriving
	sel   = param("F117_ST_SEL"),
	bay   = param("F117_ST_BAY"),      -- 1 when the bomb bay doors are open
	-- landing gear / flaps: 0 = up, 1 = moving, 2 = down
	gear_n = param("F117_ST_GEAR_N"),
	gear_l = param("F117_ST_GEAR_L"),
	gear_r = param("F117_ST_GEAR_R"),
	gear   = param("F117_ST_GEAR"),
	flaps  = param("F117_ST_FLAPS"),
	pct   = {},                        -- fuel % digits (hundreds, tens, ones), -1 = blank
	lb    = {},                        -- fuel lb digits (5), -1 = blank
	st    = {},
}
for i = 1, 3 do P.pct[i] = param("F117_ST_PCT_D" .. i) end
for i = 1, 5 do P.lb[i]  = param("F117_ST_LB_D" .. i) end
P.pct.v, P.pct.scale = param("F117_ST_PCT_V"), 1
P.lb.v, P.lb.scale = param("F117_ST_LB_V"), 1
for i = 1, STORES_MAX do
	P.st[i] = {lbl = param(string.format("F117_ST_S%d_LBL", i)), n = param(string.format("F117_ST_S%d_N", i))}
end
local BAY_POS = param("F117_BAY_POS")    -- set by SYSTEM/ext_sys.lua

-- MFD pages. F117_MFD_PAGE picks the page (names: MFD_PAGES in stores_defs.lua).
--   10955 next page, 10956 previous page (keybinds); 10992..10997 = page 0..5 directly
--   (click spots around the screen, forwarded by the clickable plugin)
local PAGE = param("F117_MFD_PAGE")
local page = MFD_INIT_PAGE.L
local open_steer = param("F117_OPEN_STEER")
local CMD_PAGE_NEXT, CMD_PAGE_PREV, CMD_PAGE_DIRECT = 10955, 10956, 10992
dev:listen_command(CMD_PAGE_NEXT)
dev:listen_command(CMD_PAGE_PREV)
for k = 0, MFD_DIRECT_PAGES - 1 do dev:listen_command(CMD_PAGE_DIRECT + k) end

-- MFD bezel push buttons (OSB 1-20 on each side MFD; stores_defs.lua MFD_OSB_CMD / MFD_MENU /
-- MFD_MENU_LIST).
-- A press moves the cap in for PRESS s (cockpit args 1140-1179 via F117_OSB_<side>_<n>) and
-- selects the page of its menu label on that MFD. `page` above is the left MFD's page,
-- MFDB.page_r the right one's (published as F117_MFD_PAGE_L / _R).
local MFDB = {bingo = BINGO_INIT_LB, h_bingo = param("F117_BINGO_LB"), PRESS = 0.2, page_r = MFD_INIT_PAGE.R, press = {}, h = {},
              P_L = param("F117_MFD_PAGE_L"), P_R = param("F117_MFD_PAGE_R"),
              -- per MFD: brightness (BRT rocker; symbol opacity), contrast (CONT rocker; less
              -- contrast = more background glow) and the OFF/NITE/AUTO/DAY/EO knob
              brt = {L = 1, R = 1}, cont = {L = 1, R = 1}, mode = {L = MFD_MODE_INIT, R = MFD_MODE_INIT},
              h_brt = {L = param("F117_MFD_BRT_L"), R = param("F117_MFD_BRT_R")},
              h_haze = {L = param("F117_MFD_HAZE_L"), R = param("F117_MFD_HAZE_R")},
              h_mode = {L = param("F117_MFD_MODE_L"), R = param("F117_MFD_MODE_R")},
              ripple_qty = param("F117_RIPPLE_QTY"),
              -- release interval (RIPPLE_INT_TEXT): position counted here, 0 = SALVO; echo = our own
              -- 282 / 308 commands still to come back (not counted again); sync_t = when to step
              -- the switch down to SALVO after the start
              int = 0, int_echo = 0, int_sync_t = 2.0, h_int = param("F117_RIPPLE_INT")}
-- Shared by the cockpit knob and both FUEL pages, in pounds.
MFDB.bingo_down, MFDB.bingo_up = 11498, 11499
MFDB.g_reset = 11489
dev:listen_command(MFDB.g_reset)
dev:listen_command(MFDB.bingo_down)
dev:listen_command(MFDB.bingo_up)
function MFDB.reset_peaks()
	FLT.reset()
	param("F117_G_RESET"):set(1)  -- consumed once by the analog peak hands
end

function MFDB.step_bingo(direction)
	local lb = MFDB.bingo + direction * BINGO_STEP_LB
	MFDB.bingo = math.max(BINGO_MIN_LB, math.min(BINGO_MAX_LB, lb))
	MFDB.h_bingo:set(MFDB.bingo)
end

dev:listen_command(MFD_CMD_RIPPLE_INT)
dev:listen_command(MFD_CMD_RIPPLE_INT_DOWN)
local function ripple_int_send(cmd, n)
	for _ = 1, n do pcall(dispatch_action, nil, cmd) end
	MFDB.int_echo, MFDB.int_echo_t = MFDB.int_echo + n, 0.5    -- echoes not back in 0.5 s: forget them
end
-- a STORES page release preset (STORES_PRESETS): step the ripple amount and the interval to its positions
MFDB.h_preset = param("F117_STORES_PRESET")
function MFDB.preset(p)
	if MFDB.int_sync_t then              -- pressed before the start-up step to the first position: do that now
		MFDB.int_sync_t, MFDB.int = nil, 0
		ripple_int_send(MFD_CMD_RIPPLE_INT_DOWN, RIPPLE_INT_SIM_MAX + 2)
	end
	local diff = p.qty - math.floor((tonumber(MFDB.ripple_qty:get()) or 0) + 0.5)
	for _ = 1, math.abs(diff) do
		pcall(dispatch_action, nil, (diff > 0) and MFD_CMD_RIPPLE_MORE or MFD_CMD_RIPPLE_LESS, 1)
	end
	diff = p.int - MFDB.int
	if diff ~= 0 then
		ripple_int_send((diff > 0) and MFD_CMD_RIPPLE_INT or MFD_CMD_RIPPLE_INT_DOWN, math.abs(diff))
		MFDB.int = p.int
	end
end
for _, side in ipairs({"L", "R"}) do
	for k = 0, 5 do dev:listen_command(MFD_CTL_CMD[side] + k) end
end
for _, side in ipairs({"L", "R"}) do
	for n = 1, 20 do
		local key = side .. n
		MFDB.press[key] = 0
		MFDB.h[key] = param("F117_OSB_" .. side .. "_" .. n)
		dev:listen_command(MFD_OSB_CMD[side] + n - 1)
	end
end

-- Controls left of the screen (cockpit model args 326 / 343 / 344 -> 943 / 944 / 945;
-- Backup/Cockpit_F-117A.EDM.before_vsd_controls):
--   CONT MAN/AUTO switch (10959)      : next page, the switch flips each press
--   SYM BRT / RDR knob (10956 / 10955): previous / next page, the knob points at the page
--   BRT / CONT knob (11400 / 11401)   : screen brightness down / up, OFF at the bottom
local VSD = {
	CMD_SW = 10959, CMD_BRT_DOWN = 11400, CMD_BRT_UP = 11401,
	BRT_STEP = 0.1, BRT_KNOB_TRAVEL = 0.75,       -- knob arg 0.75 = three quarters of a turn
	brt = 1, sw = 0,
	P_BRT = param("F117_MFD_BRT"), P_BRT_KNOB = param("F117_VSD_BRT_KNOB"),
	P_PAGE_KNOB = param("F117_VSD_PAGE_KNOB"), P_SW = param("F117_VSD_PAGE_SW"),
}
dev:listen_command(VSD.CMD_SW)
dev:listen_command(VSD.CMD_BRT_DOWN)
dev:listen_command(VSD.CMD_BRT_UP)
VSD.P_BRT:set(1)

-- numbers on the extra pages, as digit parameters F117_ST_<prefix>_D<k>
-- (t.v = the number itself, divided by "scale", in F117_ST_<prefix>_V: the MFD pages print it with a font)
local function digit_handles(prefix, n, scale)
	local t = {}
	for i = 1, n do t[i] = param(string.format("F117_ST_%s_D%d", prefix, i)) end
	t.v, t.scale = param(string.format("F117_ST_%s_V", prefix)), scale or 1
	return t
end
local D = {
	rpm_l = digit_handles("RPML", 3),  rpm_r = digit_handles("RPMR", 3),
	tit_l = digit_handles("TITL", 4),  tit_r = digit_handles("TITR", 4),
	ff_l  = digit_handles("FFL", 5),   ff_r  = digit_handles("FFR", 5),
	oil_l = digit_handles("OILL", 2),  oil_r = digit_handles("OILR", 2),
	flow  = digit_handles("FLOW", 5),  endur = digit_handles("END", 3),
	hdg   = digit_handles("HDG", 3),   alt   = digit_handles("ALT", 5),
	ias   = digit_handles("IAS", 3),   mach  = digit_handles("MACH", 3, 100),
	ralt  = digit_handles("RALT", 5),  g     = digit_handles("G", 2, 10),
	tti   = digit_handles("TTI", 3),
	nav   = {},
}
for i = 1, NAV_MAX do
	D.nav[i] = {num  = digit_handles("NAV" .. i .. "N", 2), brg = digit_handles("NAV" .. i .. "B", 3),
	            dist = digit_handles("NAV" .. i .. "D", 4), on  = param("F117_ST_NAV" .. i .. "_ON"),
	            cur  = param("F117_ST_NAV" .. i .. "_CUR"),
	            numv = param("F117_ST_NAV" .. i .. "_NUMV"), ldv = param("F117_MAP_W" .. i .. "_LD"), brgv = param("F117_ST_NAV" .. i .. "_BRGV"),
	            nmv  = param("F117_ST_NAV" .. i .. "_NMV")}       -- whole numbers for the NAV page's font text
end
local NAV_LINK = param("F117_ST_NAV_LINK")
local NAV_MODE = {info = param("F117_NAV_INFO"), master = param("F117_NAV_MASTER"), sub = param("F117_NAV_SUB"), nm = {}}
for k = 1, 12 do NAV_MODE.nm[k] = param("F117_NAV_NM_" .. k) end    -- the runway name: 12 letters
local NAV_AP = {valid = param("F117_NAV_AP_VALID"), rel = param("F117_NAV_AP_REL"),
                dist = param("F117_NAV_AP_DIST"), num = param("F117_NAV_AP_NUM")}
local TTI_ON   = param("F117_ST_TTI_ON")
local OIL_L, OIL_R = param("F117_OIL_L"), param("F117_OIL_R")

-- route from the export bridge
local nav = {t = -1e9, n = 0, cur = 0, num = {}, brg = {}, dist = {}}
nav.right, nav.ahead = {}, {}          -- metres right of / ahead of the nose (MAP page)
for i = 1, NAV_MAX do nav.num[i], nav.brg[i], nav.dist[i], nav.right[i], nav.ahead[i] = 0, 0, 0, 0, 0 end

MAPP.init(dev)                         -- MAP page (STORES/map.lua)
NAVP.init(dev)                         -- NAV page (STORES/nav.lua)
dev:listen_command(NAV_EXP_BASE)
dev:listen_command(NAV_EXP_BASE + 1)
for k = 0, 9 do dev:listen_command(NAV_DEST_BASE + k) end
dev:listen_command(NAV_EXP_BASE + 2)    -- navigation mode: master (export bridge)
dev:listen_command(NAV_EXP_BASE + 3)    -- navigation mode: submode
for k = 4, 9 do dev:listen_command(NAV_EXP_BASE + k) end   -- runway / airfield name letters
for i = 1, NAV_MAX do
	for k = 1, 5 do dev:listen_command(NAV_EXP_BASE + 10 * i + k) end
end

-- GRDR page: ground radar (stores_defs.lua GR_*). The export bridge scans and sends the contacts; here they are
-- placed on the page, with the compass arc (every 10 degrees) turned to the heading.
local GR = {t = -1e9, now = 0, n = 0, range = GR_RANGE_INIT, mti = 0, sweep = 0, status = 0, pod = 0, px = 0, py = 0,
            c = {}, h_c = {}, h_tick = {}, h_lbl = {},
            on = param("F117_GR_ON"), h_range = param("F117_GR_RANGE"), h_mti = param("F117_GR_MTI"),
            h_status = param("F117_GR_STATUS"), h_sweep = param("F117_GR_SWEEP"), h_hdg = param("F117_GR_HDG"),
            h_pod = {x = param("F117_GR_PODX"), y = param("F117_GR_PODY"), v = param("F117_GR_PODV")},
            bus = param("F117_MAIN_BUS")}
for i = 1, GR_MAX do
	GR.c[i] = {x = 0, y = 0, l = 0}
	GR.h_c[i] = {x = param("F117_GR_C" .. i .. "_X"), y = param("F117_GR_C" .. i .. "_Y"), v = param("F117_GR_C" .. i .. "_V")}
end
for i = 0, 35 do
	GR.h_tick[i] = {x = param("F117_GR_T" .. i .. "_X"), y = param("F117_GR_T" .. i .. "_Y"),
	                v = param("F117_GR_T" .. i .. "_V"), a = param("F117_GR_T" .. i .. "_A")}
end
for i = 0, 11 do
	GR.h_lbl[i] = {x = param("F117_GR_L" .. i .. "_X"), y = param("F117_GR_L" .. i .. "_Y"), v = param("F117_GR_L" .. i .. "_V")}
end
for k = 0, 5 do dev:listen_command(GR_EXP_BASE + k) end
for k = 0, 3 * GR_MAX - 1 do dev:listen_command(GR_EXP_BASE + 10 + k) end

local function gr_data(d, value)
	if d == 0 then GR.n, GR.t = math.max(0, math.min(GR_MAX, math.floor(value + 0.5))), GR.now
	elseif d == 1 then GR.sweep = value
	elseif d == 2 then GR.status = math.floor(value + 0.5)
	elseif d == 3 then GR.pod = math.floor(value + 0.5)
	elseif d == 4 then GR.px = value
	elseif d == 5 then GR.py = value
	elseif d >= 10 then
		local i, k = math.floor((d - 10) / 3) + 1, (d - 10) % 3
		local c = GR.c[i]
		if c then
			if k == 0 then c.x = value elseif k == 1 then c.y = value else c.l = math.floor(value + 0.5) end
		end
	end
end

local function gr_update(now, page_l, page_r, hdg)
	GR.now = now
	local on = (page_l == MFD_PAGE_RADAR or page_r == MFD_PAGE_RADAR) and (tonumber(GR.bus:get()) or 0) > 0.5
	GR.on:set(on and 1 or 0)
	GR.h_range:set(GR_RANGES_NM[GR.range])
	GR.h_mti:set(GR.mti)
	if not on then return end
	local live = (now - GR.t) <= 1.0
	GR.h_status:set(live and GR.status or 0)
	local scanning = live and GR.status == 1
	GR.h_sweep:set(scanning and -GR.sweep or 0)          -- the display turns counter-clockwise for positive values
	for i = 1, GR_MAX do
		local c, h = GR.c[i], GR.h_c[i]
		local vis = scanning and i <= GR.n
		h.v:set(vis and c.l or 0)
		if vis then h.x:set(c.x * GR_R) h.y:set(GR_Y0 + c.y * GR_R) end
	end
	-- pod reticle: a point beyond the range or outside the sector waits on the edge, in its direction
	local pv = live and GR.pod or 0
	if pv > 0 then
		local a, r = math.atan2(GR.px, GR.py), math.min(1, math.sqrt(GR.px * GR.px + GR.py * GR.py))
		local lim = math.rad(GR_SECTOR_DEG)
		a = math.max(-lim, math.min(lim, a))
		GR.h_pod.x:set(math.sin(a) * r * GR_R)
		GR.h_pod.y:set(GR_Y0 + math.cos(a) * r * GR_R)
		-- DIAGNOSTIC (2026-11-30): what the cockpit draws, once a second, in dcs.log
		if pv == 1 and now - (GR.log_t or -100) >= 1 and (GR.log_n or 0) < 300 then
			GR.log_t, GR.log_n = now, (GR.log_n or 0) + 1
			pcall(function() log.write("F117", log.INFO, string.format("F117 GRDR reticle: got right %.4f ahead %.4f -> page x %.3f y %.3f",
				GR.px, GR.py, math.sin(a) * r * GR_R, GR_Y0 + math.cos(a) * r * GR_R)) end)
		end
	end
	GR.h_pod.v:set(pv)
	-- compass arc
	hdg = hdg or 0
	GR.h_hdg:set(math.floor(hdg + 0.5) % 360)
	local function arc(h, bearing, radius)
		local rel = (bearing - hdg + 180) % 360 - 180
		local vis = math.abs(rel) <= GR_SECTOR_DEG + 0.01
		h.v:set(vis and 1 or 0)
		if vis then
			local a = math.rad(rel)
			h.x:set(radius * math.sin(a)) h.y:set(GR_Y0 + radius * math.cos(a))
			if h.a then h.a:set(-a) end
		end
	end
	for i = 0, 35 do arc(GR.h_tick[i], 10 * i, GR_R) end
	for i = 0, 11 do arc(GR.h_lbl[i], 30 * i, GR_R + 0.095) end
end

-- laser / bomb time to impact: starts when the weapon count drops (a release)
local tti        = nil      -- seconds left, nil = not running
local tti_hold   = 0        -- seconds to keep showing 0 after impact
local prev_total = nil

-- export data
local exp = {t = -1e9, n = 0, sel = 0, lbl = {}, cnt = {}}
for i = 1, STORES_MAX do exp.lbl[i], exp.cnt[i] = 0, 0 end
local now = 0

dev:listen_command(STORES_EXP_BASE)
dev:listen_command(STORES_EXP_BASE + 1)
for i = 1, STORES_MAX do
	dev:listen_command(STORES_EXP_BASE + 10 * i + 1)
	dev:listen_command(STORES_EXP_BASE + 10 * i + 2)
end

function SetCommand(command, value)
	if command == MFDB.g_reset then
		if value ~= 0 then MFDB.reset_peaks() end
		return
	end
	if command == MFDB.bingo_down or command == MFDB.bingo_up then
		if value ~= 0 then MFDB.step_bingo(command == MFDB.bingo_up and 1 or -1) end
		return
	end
	value = value or 0
	if command >= GR_EXP_BASE and command < GR_EXP_BASE + 10 + 3 * GR_MAX then
		gr_data(command - GR_EXP_BASE, value)
		return
	end
	if command >= NAV_DEST_BASE and command < NAV_DEST_BASE + 10 then
		NAVP.data(command - NAV_DEST_BASE, value)
		return
	end
	if MAPP.command(command, value, now) then return end
	if NAVP.command(command, value) then return end
	for side, base in pairs(MFD_OSB_CMD) do
		if command >= base and command < base + 20 then
			local n = command - base + 1
			MFDB.press[side .. n] = MFDB.PRESS
			local cur = (side == "L") and page or MFDB.page_r
			local m = MFD_MENU[n]
			if cur == MFD_PAGE_MENU and n ~= 13 then m = MFD_MENU_LIST[n] end
			local extra = MFD_PAGE_OSB[cur] and MFD_PAGE_OSB[cur][n]
			if cur == 0 and STORES_PRESETS[n] then
				MFDB.preset(STORES_PRESETS[n])
			elseif cur == MFD_PAGE_RADAR and extra then
				if extra == "MTI" then GR.mti = 1 - GR.mti
				else GR.range = math.max(1, math.min(#GR_RANGES_NM, GR.range + ((extra == "RNG+") and 1 or -1))) end
			elseif cur == MFD_PAGE_MAP and MAP_OSB[n] then
				MAPP.press(MAP_OSB[n])
			elseif cur == MFD_PAGE_NAV and NAV_OSB[n] then
				NAVP.press(NAV_OSB[n])
elseif cur == MFD_PAGE_ENG and ENG_OSB[n] then
				ENG.press(ENG_OSB[n])
			elseif extra == "BNG+" or extra == "BNG-" then
				MFDB.step_bingo(extra == "BNG+" and 1 or -1)
			elseif extra == "RST" and cur == 3 then
				MFDB.reset_peaks()
			elseif extra == "JKR-" or extra == "JKR+" or extra == "RST" then
				FUEL.press(extra)
			elseif extra == "WPN" then
				pcall(dispatch_action, nil, MFD_CMD_NEXT_WEAPON)
			elseif extra == "QTY" then
				-- ripple amount 1 <-> 2 (SYSTEM/ext_sys.lua keeps it and shows it as F117_RIPPLE_QTY)
				local q = tonumber(MFDB.ripple_qty:get()) or 0
				pcall(dispatch_action, nil, (q >= 0.5) and MFD_CMD_RIPPLE_LESS or MFD_CMD_RIPPLE_MORE, 1)
			elseif extra == "INT" then
				-- next interval; after the longest (0.2), back round to 0
				if MFDB.int < RIPPLE_INT_MAX then
					ripple_int_send(MFD_CMD_RIPPLE_INT, 1)
					MFDB.int = MFDB.int + 1
				else
					ripple_int_send(MFD_CMD_RIPPLE_INT_DOWN, RIPPLE_INT_MAX)
					MFDB.int = 0
				end
			elseif m then
				if side == "L" then page = m.page else MFDB.page_r = m.page end
			end
			return
		end
	end
	-- release interval keys (V / LShift+V) - or our own commands coming back
	if command == MFD_CMD_RIPPLE_INT or command == MFD_CMD_RIPPLE_INT_DOWN then
		if MFDB.int_echo > 0 then
			MFDB.int_echo = MFDB.int_echo - 1
		else
			local step = (command == MFD_CMD_RIPPLE_INT) and 1 or -1
			if MFDB.int + step > RIPPLE_INT_MAX then
				ripple_int_send(MFD_CMD_RIPPLE_INT_DOWN, 1)      -- V past 0.2: step the switch back
			else
				MFDB.int = math.max(0, MFDB.int + step)
			end
		end
		return
	end
	-- BRT / CONT rockers and the mode knob above each MFD
	for side, base in pairs(MFD_CTL_CMD) do
		if command >= base and command < base + 6 then
			local k = command - base
			if k <= 1 then
				local step = (k == 0) and MFD_BRT_STEP or -MFD_BRT_STEP
				MFDB.brt[side] = math.max(MFD_BRT_MIN, math.min(1, MFDB.brt[side] + step))
			elseif k <= 3 then
				local step = (k == 2) and MFD_CONT_STEP or -MFD_CONT_STEP
				MFDB.cont[side] = math.max(0, math.min(1, MFDB.cont[side] + step))
			else
				local mode = math.max(0, math.min(4, MFDB.mode[side] + ((k == 4) and 1 or -1)))
				MFDB.mode[side] = mode
				if MFD_MODES[mode] == "NITE" then MFDB.brt[side] = MFD_BRT_MIN
				elseif MFD_MODES[mode] == "DAY" then MFDB.brt[side] = 1 end
			end
			return
		end
	end
	if command == VSD.CMD_SW then
		page = (page + 1) % MFD_PAGE_COUNT
		VSD.sw = 1 - VSD.sw
		return
	elseif command == VSD.CMD_BRT_DOWN or command == VSD.CMD_BRT_UP then
		-- (keybinds) left MFD brightness, same as its BRT rocker
		local step = (command == VSD.CMD_BRT_UP) and MFD_BRT_STEP or -MFD_BRT_STEP
		MFDB.brt.L = math.max(MFD_BRT_MIN, math.min(1, MFDB.brt.L + step))
		return
	elseif command == CMD_PAGE_NEXT then
		page = (page + 1) % MFD_PAGE_COUNT
		return
	elseif command == CMD_PAGE_PREV then
		page = (page - 1) % MFD_PAGE_COUNT
		return
	elseif command >= CMD_PAGE_DIRECT and command < CMD_PAGE_DIRECT + MFD_DIRECT_PAGES then
		page = command - CMD_PAGE_DIRECT
		return
	elseif command >= NAV_EXP_BASE and command < NAV_EXP_BASE + 10 * (NAV_MAX + 1) then
		local d = command - NAV_EXP_BASE
		local i, k = math.floor(d / 10), d % 10
		if d == 0 then
			nav.n = math.max(0, math.min(NAV_MAX, math.floor(value + 0.5)))
			nav.t = now
		elseif d == 1 then
			nav.cur = math.floor(value + 0.5)
		elseif d == 2 then
			nav.master = math.floor(value + 0.5)
		elseif d == 3 then
			nav.sub, nav.info_t = math.floor(value + 0.5), now
		elseif d >= 4 and d <= 9 then
			nav.nm = nav.nm or {}
			nav.nm[d - 3] = math.floor(value + 0.5)
		elseif i >= 1 and i <= NAV_MAX then
			if k == 1 then nav.num[i] = math.floor(value + 0.5)
			elseif k == 2 then nav.brg[i] = value
			elseif k == 3 then nav.dist[i] = value
			elseif k == 4 then nav.right[i] = value
			elseif k == 5 then nav.ahead[i] = value end
		end
		return
	end
	if command == STORES_EXP_BASE then
		exp.n = math.max(0, math.min(STORES_MAX, math.floor(value + 0.5)))
		exp.t = now
	elseif command == STORES_EXP_BASE + 1 then
		exp.sel = math.floor(value + 0.5)
	else
		local d = command - STORES_EXP_BASE
		local i, k = math.floor(d / 10), d % 10
		if i >= 1 and i <= STORES_MAX then
			if k == 1 then exp.lbl[i] = math.floor(value + 0.5)
			elseif k == 2 then exp.cnt[i] = math.floor(value + 0.5) end
		end
	end
end

local function read(name)
	local f = sensor_data[name]
	if f then
		local ok, v = pcall(f)
		if ok and type(v) == "number" then return v end
	end
	return 0
end

-- put a number into digit parameters (leading zeros blank, -1)
local function set_digits(handles, value)
	local n = #handles
	local v = math.max(0, math.min(10 ^ n - 1, math.floor(value + 0.5)))
	if handles.v then handles.v:set(v / (handles.scale or 1)) end
	local s = tostring(v)
	s = string.rep(" ", n - #s) .. s
	for i = 1, n do
		local c = s:sub(i, i)
		handles[i]:set(c == " " and -1 or tonumber(c))
	end
end

function post_initialize()
	P.on:set(1)
	P.link:set(0)
	MFDB.h_bingo:set(MFDB.bingo)
	P.sel:set(0)
	P.bay:set(0)
	for i = 1, STORES_MAX do P.st[i].lbl:set(0) P.st[i].n:set(0) end
	set_digits(P.pct, 0)
	set_digits(P.lb, 0)
end

function update()
	now = now + DT

	-- fuel
	local kg = read("getTotalFuelWeight")
	set_digits(P.pct, kg / STORES_FUEL_FULL_KG * 100)
	set_digits(P.lb, kg * 2.20462)

	-- landing gear (sensors: 0 up .. 1 down) and flaps (model args 9/10: 0 up .. 1 down)
	local function state(v)
		if v >= 0.95 then return 2 elseif v > 0.05 then return 1 else return 0 end
	end
	-- primary source: the external model's gear animation, driven by
	-- SYSTEM/ext_sys.lua on private args (nose 950, left 955, right 953;
	-- 0 = up .. 1 = down); sensors only as a fallback
	local function model_arg(n)
		if not get_aircraft_draw_argument_value then return nil end
		local ok, v = pcall(get_aircraft_draw_argument_value, n)
		if ok and type(v) == "number" then return v end
		return nil
	end
	local function gear_pos(arg, sensor)
		return model_arg(arg) or read(sensor)
	end
	local gn = state(gear_pos(950, "getNoseLandingGearDown"))
	local gl = state(gear_pos(955, "getLeftMainLandingGearDown"))
	local gr = state(gear_pos(953, "getRightMainLandingGearDown"))
	P.gear_n:set(gn) P.gear_l:set(gl) P.gear_r:set(gr)
	if gn == 2 and gl == 2 and gr == 2 then P.gear:set(2)
	elseif gn == 0 and gl == 0 and gr == 0 then P.gear:set(0)
	else P.gear:set(1) end
	local flap = 0
	if get_aircraft_draw_argument_value then
		local ok, a = pcall(get_aircraft_draw_argument_value, 9)
		local ok2, b = pcall(get_aircraft_draw_argument_value, 10)
		flap = math.max(ok and type(a) == "number" and a or 0, ok2 and type(b) == "number" and b or 0)
	end
	if flap >= 0.9 then P.flaps:set(2) elseif flap > 0.05 then P.flaps:set(1) else P.flaps:set(0) end

	-- bomb bay doors
	local bay = BAY_POS:get()
	P.bay:set((type(bay) == "number" and bay > 0.5) and 1 or 0)

	-- stations
	local live = (now - exp.t) <= STORES_TIMEOUT
	P.link:set(live and 1 or 0)
	P.sel:set(live and exp.sel or 0)
	for i = 1, STORES_MAX do
		if live and i <= exp.n and exp.cnt[i] > 0 then
			P.st[i].lbl:set(exp.lbl[i])
			P.st[i].n:set(exp.cnt[i])
		else
			P.st[i].lbl:set(0)       -- 0 = EMPTY
			P.st[i].n:set(0)
		end
	end

	---------------------------------------------------------------- MFD pages
	-- EDIT reuses an existing STEER page or opens the left display.
	if open_steer:get() > 0 then
		if MFDB.page_r ~= MFD_PAGE_STEER then page = MFD_PAGE_STEER end
		open_steer:set(0)
	end
	PAGE:set(page)
	MFDB.P_L:set(page)
	MFDB.P_R:set(MFDB.page_r)
	for key, t in pairs(MFDB.press) do
		MFDB.h[key]:set(t > 0 and 1 or 0)
		if t > 0 then MFDB.press[key] = t - DT end
	end
	for _, side in ipairs({"L", "R"}) do
		local b = (MFD_MODES[MFDB.mode[side]] == "OFF") and 0 or MFDB.brt[side]
		MFDB.h_brt[side]:set(b)
		MFDB.h_haze[side]:set((1 - MFDB.cont[side]) * MFD_HAZE_MAX * b)
		MFDB.h_mode[side]:set(MFDB.mode[side])
	end
	-- release interval: shortly after the start, step the switch fully down to SALVO (a known
	-- position), then show the counted position
	if MFDB.int_sync_t then
		MFDB.int_sync_t = MFDB.int_sync_t - DT
		if MFDB.int_sync_t <= 0 then
			MFDB.int_sync_t = nil
			ripple_int_send(MFD_CMD_RIPPLE_INT_DOWN, RIPPLE_INT_SIM_MAX + 2)   -- whole switch travel
			MFDB.int = 0
		end
	end
	if MFDB.int_echo > 0 then
		MFDB.int_echo_t = (MFDB.int_echo_t or 0) - DT
		if MFDB.int_echo_t <= 0 then MFDB.int_echo = 0 end
	end
	MFDB.h_int:set(MFDB.int)
	do
		local q, match = math.floor((tonumber(MFDB.ripple_qty:get()) or 0) + 0.5), 0
		for _, p in pairs(STORES_PRESETS) do
			if p.qty == q and p.int == MFDB.int then match = p.n end
		end
		MFDB.h_preset:set(match)
	end
	VSD.brt = MFDB.brt.L
	VSD.P_BRT:set(VSD.brt)                               -- screen brightness (opacity)
	VSD.P_BRT_KNOB:set(VSD.brt * VSD.BRT_KNOB_TRAVEL)
	VSD.P_PAGE_KNOB:set(page / MFD_PAGE_COUNT)               -- one sixth of a turn per page
	VSD.P_SW:set(VSD.sw)

	-- ENGINE page
	local ff_l, ff_r = read("getEngineLeftFuelConsumption"), read("getEngineRightFuelConsumption")
	set_digits(D.rpm_l, read("getEngineLeftRPM"))
	set_digits(D.rpm_r, read("getEngineRightRPM"))
	set_digits(D.tit_l, read("getEngineLeftTemperatureBeforeTurbine"))
	set_digits(D.tit_r, read("getEngineRightTemperatureBeforeTurbine"))
	set_digits(D.ff_l, ff_l * 3600 * 2.20462)
	set_digits(D.ff_r, ff_r * 3600 * 2.20462)
	set_digits(D.oil_l, tonumber(OIL_L:get()) or 0)
	set_digits(D.oil_r, tonumber(OIL_R:get()) or 0)

	-- FUEL page: total flow (lb/h) and endurance (minutes) at the present flow
	local flow = ff_l + ff_r
	set_digits(D.flow, flow * 3600 * 2.20462)
	set_digits(D.endur, flow > 0.01 and math.min(999, kg / flow / 60) or 999)

	-- FLIGHT page
	-- True heading, as on the HUD. The sim's getHeading turns the other way round on some
	-- aircraft (360 - heading), so the direction is settled once, away from north / south
	-- where the two readings differ clearly: the right one is the one near the magnetic
	-- heading. Until then the reading nearer the magnetic heading is used.
	do
		local mag = math.deg(read("getMagneticHeading")) % 360
		local h1  = math.deg(read("getHeading")) % 360
		local h2  = (360 - h1) % 360
		local function apart(a, b) return math.abs((a - b + 180) % 360 - 180) end
		local use1 = apart(h1, mag) <= apart(h2, mag)
		if VSD.hdg_direct == nil and math.abs(math.sin(math.rad(h1))) > 0.5 then
			VSD.hdg_direct = use1
		end
		if VSD.hdg_direct ~= nil then use1 = VSD.hdg_direct end
		set_digits(D.hdg, use1 and h1 or h2)
		VSD.hdg_true = use1 and h1 or h2                        -- for the autopilot's MAP DP mode
	end
	set_digits(D.alt,  read("getBarometricAltitude") * 3.28084)
	set_digits(D.ias,  read("getIndicatedAirSpeed") * 1.943844)
	set_digits(D.mach, read("getMachNumber") * 100)
	set_digits(D.ralt, read("getRadarAltitude") * 3.28084)
	set_digits(D.g,    math.max(0, read("getVerticalAcceleration")) * 10)
	-- two-digit values with a decimal point always show both digits ("0.8", "0.85")
	for _, h in ipairs({D.g[1], D.mach[1], D.mach[2]}) do
		if h:get() < 0 then h:set(0) end
	end

	-- NAV page
	local nav_live = (now - nav.t) <= STORES_TIMEOUT * 2
	NAV_LINK:set(nav_live and 1 or 0)
	-- navigation mode from the avionics (NAV page): master / submode, 1 while the data is fresh
	NAV_MODE.info:set(((now - (nav.info_t or -100)) < 2.0) and 1 or 0)
	NAV_MODE.master:set(nav.master or 0)
	NAV_MODE.sub:set(nav.sub or 0)
	-- (the bridge sends two letters in each number: first * 40 + second, positions in MAP_NAME_CHARS)
	for k = 1, 6 do
		local v = (nav.nm and nav.nm[k]) or 0
		NAV_MODE.nm[2 * k - 1]:set(math.floor(v / 40)); NAV_MODE.nm[2 * k]:set(v % 40)
	end
	-- the waypoint being flown to, for the autopilot (MAP DP button, AUTOPILOT/autopilot.lua):
	-- bearing relative to the nose (rad, clockwise), distance (nm), 1 while valid
	do
		local valid, rel, dist = 0, 0, 0
		if nav_live and nav.cur and nav.cur > 0 and VSD.hdg_true then
			for i = 1, math.min(nav.n, NAV_MAX) do
				if nav.num[i] == nav.cur then
					rel = (math.rad(nav.brg[i] - VSD.hdg_true) + math.pi) % (2 * math.pi) - math.pi
					dist = nav.dist[i] / 10                     -- sent as nm x 10
					valid = 1
					break
				end
			end
		end
		NAV_AP.valid:set(valid) NAV_AP.rel:set(rel) NAV_AP.dist:set(dist) NAV_AP.num:set(nav.cur or 0)
	end
	for i = 1, NAV_MAX do
		local row = D.nav[i]
		local on = nav_live and i <= nav.n
		row.on:set(on and 1 or 0)
		row.cur:set((on and nav.num[i] == nav.cur) and 1 or 0)
		if on then
			set_digits(row.num, nav.num[i])
			row.numv:set(nav.num[i]); row.ldv:set(nav.num[i] % 10); row.brgv:set(math.floor(nav.brg[i] + 0.5)); row.nmv:set(nav.dist[i] / 10)
			set_digits(row.brg, nav.brg[i])
			set_digits(row.dist, math.min(9999, nav.dist[i]))
			if row.dist[3]:get() < 0 then row.dist[3]:set(0) end   -- "0.5", not ".5"
		end
	end

	gr_update(now, page, MFDB.page_r, VSD.hdg_true)       -- GRDR page

	-- MAP page
	local map_live = (now - MAPP.t) <= STORES_TIMEOUT * 2
	MAPP.update({now = now, dt = DT, hdg = VSD.hdg_true, nav = nav, nav_live = nav_live})

	-- FUEL page
	FUEL.update({t = now, kg = kg, full_kg = STORES_FUEL_FULL_KG, bingo = MFDB.bingo,
	             sensor_flow = read("getEngineLeftFuelConsumption") + read("getEngineRightFuelConsumption"),
	             tas = read("getTrueAirSpeed"), ralt = read("getRadarAltitude"),
	             nav = nav, nav_live = nav_live, map = MAPP, map_live = map_live})

	ENG.update(now, read)                                    -- ENGINE page

	FLT.update(now, read, VSD.hdg_true, nav, nav_live)       -- FLIGHT page

	NAVP.update({t = now, read = read, hdg = VSD.hdg_true, kg = kg, nav = nav, nav_live = nav_live,
	             stores = exp, stores_live = live})      -- NAV page

	-- time to impact: a drop in the total weapon count is a release; the fall time
	-- comes from the height above ground and the vertical speed (no drag, level ground)
	if live then
		local total = 0
		for i = 1, math.min(exp.n, STORES_MAX) do total = total + exp.cnt[i] end
		if prev_total and total < prev_total then
			local h  = math.max(0, read("getRadarAltitude"))
			local vy = read("getVerticalVelocity")
			tti = (vy + math.sqrt(vy * vy + 2 * 9.81 * h)) / 9.81
			tti_hold = 3
		end
		prev_total = total
	end
	if tti then
		tti = tti - DT
		if tti <= 0 then
			tti_hold = tti_hold - DT
			if tti_hold <= 0 then tti = nil end
		end
	end
	TTI_ON:set(tti and 1 or 0)
	set_digits(D.tti, tti and math.max(0, tti) or 0)
end

need_to_be_closed = false
