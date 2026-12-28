-------------------------------------------------------------------------------
-- F-117A UHF radio (AN/ARC-164 style), on the F-15C cockpit's radio panel.
--
--   VOL knob        : volume; fully anticlockwise = OFF
--   CHAN knob       : preset channel 1-20 (RADIO/radio_presets.lua)
--   3 freq knobs    : manual frequency - hundreds+tens / units / decimals
--   mode selector   : CHAN (preset) / MAN (manual) / GUARD (243.000)
--   Guard (243.000) is monitored on a second receiver whenever the radio is on.
--   Needs electrical power (F117_ELEC_POWER, SYSTEM/ext_sys.lua).
--
-- Cockpit model: the panel's knobs and drums were moved to private args
-- (Cockpit_F-117A.EDM, original in Backup/Cockpit_F-117A.EDM.before_radio):
--   870 CHAN knob, 871-873 freq knobs, 874 VOL, 875 mode selector,
--   878-879 channel drums, 880-885 frequency drums.
-- SRS reads the radio from args 890-895 (see SRS/autoload.lua).
--
-- Commands (clickable spots and Input bindings, category "UHF Radio"):
--   10960/10961 channel down/up      10962/10963 hundreds+tens down/up
--   10964/10965 units down/up        10966/10967 decimals 25 kHz down/up
--   10968/10969 volume down/up       10970/10971 mode back/next
--   10972/10973 decimals 100 kHz down/up (keybind only)
-------------------------------------------------------------------------------
dofile(LockOn_Options.script_path .. "RADIO/radio_presets.lua")

local dev = GetSelf()
local DT = 0.05
make_default_activity(DT)

-------------------------------------------------------------------------------
-- settings
-------------------------------------------------------------------------------
local SHOW_MESSAGES = false         -- short on-screen text when a setting changes
local GUARD_KHZ     = 243000
local MIN_KHZ, MAX_KHZ, STEP_KHZ = 225000, 399975, 25
local VOL_STEP      = 0.1
local VOL_ARG_MAX   = 0.75          -- knob turn at full volume (1 = a full turn)
local KNOB_CLICK    = 0.05          -- knob turn per click (looks only)

-- mode selector positions on arg 875 (the model allows 0 - 0.5)
local MODES     = {"CHAN", "MAN", "GUARD"}
local MODE_ARG  = {0.0, 0.1, 0.2}

-- drum digits: arg value = digit * 0.1 + offset. If a drum shows the wrong
-- digit, change its offset (e.g. 0.1 moves it on by one digit).
-- Calibrated in-game from a knob sweep (hundreds, tens and units confirmed;
-- the three decimal drums only checked at .000).
local FREQ_DRUM_OFFSET = {-0.2, 0.3, -0.6, -0.3, -0.7, -0.5}   -- 100 MHz, 10, 1, 0.1, 0.01, 0.001
-- (units drum showed 7 for channel 1, i.e. six ahead - same as the frequency units drum)
local CHAN_DRUM_OFFSET = {0, -0.6}             -- tens, units

-------------------------------------------------------------------------------
-- state
-------------------------------------------------------------------------------
local state = {
	mode    = 1,          -- CHAN
	channel = 1,
	man_khz = 251000,
	volume  = 0.6,        -- > 0 = on
}
local knob = {chan = 0, hund = 0, f1 = 0, f2 = 0, tnth = 0, f3 = 0}

local P = {}
local function param(n)
	if not P[n] then P[n] = get_param_handle(n) end
	return P[n]
end
local function set(n, v) param(n):set(v) end

local CMD = {
	CHAN_DN = 10960, CHAN_UP = 10961,
	TENS_DN  = 10962, TENS_UP  = 10963,     -- knob 1: hundreds + tens
	UNITS_DN = 10964, UNITS_UP = 10965,     -- knob 2: units
	DEC_DN   = 10966, DEC_UP   = 10967,     -- knob 3: decimals, 25 kHz
	VOL_DN  = 10968, VOL_UP  = 10969,
	MODE_PREV = 10970, MODE_NEXT = 10971,
	DEC100_DN = 10972, DEC100_UP = 10973,   -- decimals, 100 kHz (keybind only)
	HUND_DN = 11407, HUND_UP = 11408,       -- F-117 panel: hundreds knob (2 / 3)
}
-- F-117 panel (5 frequency knobs): hundreds (HUND) / tens (TENS) / units (UNITS) /
-- tenths (DEC100) / hundredths (DEC, 25 kHz within the tenth). Each wraps without carrying.
local FREQ_CMDS = {}
for _, k in ipairs({"TENS_DN", "TENS_UP", "UNITS_DN", "UNITS_UP", "DEC_DN", "DEC_UP", "DEC100_DN", "DEC100_UP", "HUND_DN", "HUND_UP"}) do
	FREQ_CMDS[CMD[k]] = true
end
for _, c in pairs(CMD) do dev:listen_command(c) end

local function preset_khz(ch)
	local mhz = UHF_PRESETS and UHF_PRESETS[ch]
	if type(mhz) ~= "number" then return 251000 end
	return math.floor(mhz * 1000 / STEP_KHZ + 0.5) * STEP_KHZ
end

local function active_khz()
	local m = MODES[state.mode]
	if m == "GUARD" then return GUARD_KHZ end
	if m == "CHAN" then return preset_khz(state.channel) end
	return state.man_khz
end

-- Manual frequency knobs, like the real set-up panel: each knob turns only its
-- own digits and wraps round without carrying into the next one.
--   knob 1: hundreds + tens (22 - 39)   knob 2: units (0 - 9)
--   knob 3: decimals (.000 - .975 in 25 kHz steps; 100 kHz steps by keybind)
local function split(khz)
	return math.floor(khz / 10000), math.floor(khz / 1000) % 10, khz % 1000
end
local function join(tens, units, dec)
	-- 220-224 MHz is below the band: lift the units to 5, keep the decimals
	if tens * 10 + units < 225 then units = 5 end
	return math.min(MAX_KHZ, tens * 10000 + units * 1000 + dec)
end
local function step_hund(d)                       -- hundreds knob: 2 <-> 3
	local t, u, dec = split(state.man_khz)
	local h, tt = math.floor(t / 10), t % 10
	h = 2 + ((h - 2 + d) % 2)
	if h == 2 and tt < 2 then tt = 2 end           -- 200-219 MHz is below the band
	state.man_khz = join(h * 10 + tt, u, dec)
end
local function step_tens(d)                       -- tens knob: the tens digit only (0 - 9)
	local t, u, dec = split(state.man_khz)
	local h, tt = math.floor(t / 10), t % 10
	tt = (tt + d) % 10
	if h == 2 and tt < 2 then tt = (d > 0) and 2 or 9 end   -- 200-219 MHz is below the band
	state.man_khz = join(h * 10 + tt, u, dec)
end
local function step_units(d)
	local t, u, dec = split(state.man_khz)
	state.man_khz = join(t, (u + d) % 10, dec)
end
local function step_dec(d)
	local t, u, dec = split(state.man_khz)
	if math.abs(d) < 100 then
		-- hundredths knob: 00 / 25 / 50 / 75 within the current tenth (no carry)
		dec = math.floor(dec / 100) * 100 + ((dec % 100) + d) % 100
	else
		dec = (dec + d) % 1000                        -- tenths knob
	end
	state.man_khz = join(t, u, dec)
end

local function powered()
	local p = param("F117_MAIN_BUS"):get()
	return state.volume > 0.001 and (p == nil or p > 0.5)
end

local function announce()
	if not SHOW_MESSAGES or not print_message_to_user then return end
	local txt
	if state.volume <= 0.001 then
		txt = "UHF OFF"
	else
		local khz = active_khz()
		txt = string.format("UHF %s %07.3f", MODES[state.mode], khz / 1000)
		if MODES[state.mode] == "CHAN" then txt = txt .. string.format("  CH %d", state.channel) end
		txt = txt .. string.format("  VOL %d%%", math.floor(state.volume * 100 + 0.5))
		if not powered() then txt = txt .. "  (NO POWER)" end
	end
	pcall(print_message_to_user, txt, 2)
end

function SetCommand(command, value)
	if command == CMD.CHAN_DN then
		state.channel = (state.channel - 2) % 20 + 1; knob.chan = (knob.chan - KNOB_CLICK) % 1
	elseif command == CMD.CHAN_UP then
		state.channel = state.channel % 20 + 1;       knob.chan = (knob.chan + KNOB_CLICK) % 1
	elseif command == CMD.TENS_DN  then step_tens(-1);  knob.f1 = (knob.f1 - KNOB_CLICK) % 1
	elseif command == CMD.TENS_UP  then step_tens(1);   knob.f1 = (knob.f1 + KNOB_CLICK) % 1
	elseif command == CMD.UNITS_DN then step_units(-1); knob.f2 = (knob.f2 - KNOB_CLICK) % 1
	elseif command == CMD.UNITS_UP then step_units(1);  knob.f2 = (knob.f2 + KNOB_CLICK) % 1
	elseif command == CMD.DEC_DN   then step_dec(-25);  knob.f3 = (knob.f3 - KNOB_CLICK) % 1
	elseif command == CMD.DEC_UP   then step_dec(25);   knob.f3 = (knob.f3 + KNOB_CLICK) % 1
	elseif command == CMD.DEC100_DN then step_dec(-100); knob.tnth = (knob.tnth - KNOB_CLICK) % 1
	elseif command == CMD.DEC100_UP then step_dec(100);  knob.tnth = (knob.tnth + KNOB_CLICK) % 1
	elseif command == CMD.HUND_DN  then step_hund(-1);  knob.hund = (knob.hund - KNOB_CLICK) % 1
	elseif command == CMD.HUND_UP  then step_hund(1);   knob.hund = (knob.hund + KNOB_CLICK) % 1
	elseif command == CMD.VOL_DN then state.volume = math.max(0, state.volume - VOL_STEP)
	elseif command == CMD.VOL_UP then state.volume = math.min(1, state.volume + VOL_STEP)
	elseif command == CMD.MODE_PREV then state.mode = math.max(1, state.mode - 1)
	elseif command == CMD.MODE_NEXT then state.mode = math.min(#MODES, state.mode + 1)
	else return end
	-- manual frequency changes switch to MAN, as on the real set-up panel
	if FREQ_CMDS[command] then state.mode = 2 end
	announce()
end

local function drum(arg_param, digit, offset)
	set(arg_param, (digit * 0.1 + offset) % 1)
end

function post_initialize()
	state.man_khz = preset_khz(1)
end

function update()
	local on = powered()
	local khz = active_khz()

	-- panel: drums show the active frequency and the preset channel
	local digits = string.format("%06d", khz)     -- e.g. 251000 -> "251000"
	for i = 1, 6 do
		drum("F117_UHF_FD" .. i, tonumber(digits:sub(i, i)), FREQ_DRUM_OFFSET[i])
	end
	-- F-117 cockpit windows (args 825-832): plain digits, 0.1 per digit
	for i = 1, 6 do set("F117_UHF_DG" .. i, tonumber(digits:sub(i, i)) / 10) end
	set("F117_UHF_CHD1", math.floor(state.channel / 10) / 10)
	set("F117_UHF_CHD2", (state.channel % 10) / 10)
	drum("F117_UHF_CD1", math.floor(state.channel / 10), CHAN_DRUM_OFFSET[1])
	drum("F117_UHF_CD2", state.channel % 10, CHAN_DRUM_OFFSET[2])
	set("F117_UHF_KNOB_CHAN", knob.chan)
	set("F117_UHF_KNOB_F1", knob.f1)
	set("F117_UHF_KNOB_F2", knob.f2)
	set("F117_UHF_KNOB_F3", knob.f3)
	set("F117_UHF_KNOB_HUND", knob.hund)
	set("F117_UHF_KNOB_TNTH", knob.tnth)
	set("F117_UHF_KNOB_VOL", state.volume * VOL_ARG_MAX)
	set("F117_UHF_KNOB_MODE", MODE_ARG[state.mode])

	-- SRS link (SRS/autoload.lua reads these cockpit args)
	set("F117_UHF_SRS_ON", on and 1 or 0)
	set("F117_UHF_SRS_MHZ", math.floor(khz / 1000) / 1000)       -- 251 -> 0.251
	set("F117_UHF_SRS_KHZ", (khz % 1000) / 1000)                 -- 375 -> 0.375
	set("F117_UHF_SRS_GUARD", (on and MODES[state.mode] ~= "GUARD") and 1 or 0)
	set("F117_UHF_SRS_VOL", state.volume)
	set("F117_UHF_SRS_CHAN", state.channel / 100)
end
