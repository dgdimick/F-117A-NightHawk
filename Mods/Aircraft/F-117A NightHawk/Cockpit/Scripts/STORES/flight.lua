-------------------------------------------------------------------------------
-- FLIGHT page figures (dofile'd by STORES/stores.lua; drawn by STORES/indicator/page.lua page 3).
-- Published as F117_FLT_* parameters. Limits and scales: stores_defs.lua FLT_*. RST (stores.lua) resets
-- the AoA / G peaks.
-------------------------------------------------------------------------------
local DEG, MS_TO_KT, M_TO_FT = 180 / math.pi, 1.943844, 3.280840
local SWEEP = 270                      -- dial: degrees from the bottom of the scale to the top
local BLINK = 0.4                      -- s on / s off of a flashing alert
local AOA_MIN_IAS = 30                 -- m/s: below this the angle of attack sensor means nothing

FLT = {h = {}, aoa = 0}

local function set(n, v)
	local h = FLT.h[n]
	if not h then h = get_param_handle("F117_FLT_" .. n); FLT.h[n] = h end
	h:set(v)
end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function needle(v, lo, hi)
	local f = clamp((v - lo) / (hi - lo), 0, 1)
	return -math.rad(-SWEEP / 2 + f * SWEEP)
end

function FLT.reset()
	FLT.pk_aoa, FLT.pk_g = nil, nil
end

-- a moving tape: five labelled marks, `step` apart, around the value. F117_FLT_<n>_Y = how far the tape has
-- moved down from the mark below the value; <n>_L1..L5 = the labels' numbers, <n>_V1..V5 = 1 while shown (not
-- below zero when `positive`, and not behind the read-out box in the middle)
local function tape(n, v, step, scale, positive)
	local base = math.floor(v / step) * step
	local frac = v - base
	set(n .. "_Y", frac * scale)
	for k = 1, 5 do
		local i = k - 3
		local mark = base + i * step
		local y = (i * step - frac) * scale
		local shown = math.abs(y) >= FLT_TAPE_GAP and math.abs(y) <= FLT_TAPE_HALF and (not positive or mark >= 0)
		set(n .. "_L" .. k, mark)
		set(n .. "_V" .. k, shown and 1 or 0)
	end
end

-- t = time (s), read = sensor reader, hdg = true heading (deg), nav = route data (stores.lua)
function FLT.update(t, read, hdg, nav, nav_live)
	local blink = math.floor(t / BLINK) % 2 == 0
	-- attitude
	local pitch, roll = read("getPitch") * DEG, read("getRoll")
	set("PITCH", pitch)
	set("PITCH_Y", pitch * FLT_PITCH_SCALE)
	set("ROLL", roll)
	-- heading tape and the waypoint marker on it (held at the end of the tape when further round)
	hdg = (hdg or 0) % 360
	set("HDG", hdg)
	set("HDG_X", hdg * FLT_HDG_SCALE)
	set("HDG_NUM", math.floor(hdg + 0.5) % 360)
	local rel
	if nav_live and (nav.cur or 0) > 0 then
		for i = 1, math.min(nav.n, NAV_MAX) do
			if nav.num[i] == nav.cur then rel = (nav.brg[i] - hdg + 180) % 360 - 180 end
		end
	end
	set("WP_V", rel and 1 or 0)
	set("WP_X", rel and clamp(rel, -FLT_HDG_HALF, FLT_HDG_HALF) * FLT_HDG_SCALE or 0)
	-- speed, altitude
	local ias_ms = read("getIndicatedAirSpeed")
	local ias, alt = ias_ms * MS_TO_KT, read("getBarometricAltitude") * M_TO_FT
	set("IAS", ias)
	set("ALT", alt)
	tape("SPD", ias, FLT_SPD_STEP, FLT_SPD_SCALE, true)
	tape("ALTT", alt, FLT_ALT_STEP, FLT_ALT_SCALE, false)
	set("MACH", read("getMachNumber"))
	local ralt = read("getRadarAltitude") * M_TO_FT
	set("RALT_V", ralt < 5000 and 1 or 0)
	set("RALT", math.max(0, ralt))
	-- climb / descent (ft per minute, to the nearest 10)
	local vs = read("getVerticalVelocity") * M_TO_FT * 60
	set("VS", math.floor(vs / 10 + 0.5) * 10)
	set("VS_Y", clamp(vs / FLT_VS_TOP, -1, 1) * FLT_VS_HALF)
	-- angle of attack (smoothed) and G, with peaks
	local aoa_in = (ias_ms > AOA_MIN_IAS) and read("getAngleOfAttack") * DEG or 0
	FLT.aoa = FLT.aoa + (aoa_in - FLT.aoa) * 0.4
	local g = read("getVerticalAcceleration")
	FLT.pk_aoa = math.max(FLT.pk_aoa or FLT.aoa, FLT.aoa)
	FLT.pk_g = math.max(FLT.pk_g or g, g)
	set("AOA", FLT.aoa)
	set("AOAA", needle(FLT.aoa, FLT_AOA_LO, FLT_AOA_HI))
	set("PKAOA", FLT.pk_aoa)
	set("PKAOAA", needle(FLT.pk_aoa, FLT_AOA_LO, FLT_AOA_HI))
	set("G", g)
	set("GA", needle(g, FLT_G_LO, FLT_G_HI))
	set("PKG", FLT.pk_g)
	set("PKGA", needle(FLT.pk_g, FLT_G_LO, FLT_G_HI))
	set("A_AOA", (FLT.aoa > FLT_AOA_LIMIT and blink) and 1 or 0)
	set("A_G", ((g > FLT_G_LIMIT or g < FLT_G_NEG_LIMIT) and blink) and 1 or 0)
end
