-------------------------------------------------------------------------------
-- F-117A RWR - threat processing for the scope on the TEWS screen
--
-- Threat data, in order of preference:
--   1. The jet's own (Su-25T) warning receiver, forwarded into the cockpit by
--      Scripts/F-117A_RWR_Export.lua as commands RWR_EXP_BASE+...
--   2. DCS's generic receiver (this device is an avSimpleRWR), which publishes
--      RWR_CONTACT_xx_* parameters - used if the export bridge is not running.
-- Up to RWR_SLOTS threats are published as F117_RWR_Sxx_* for
-- RWR/indicator/page.lua: bearing, aircraft / ground / ship / missile, lock
-- and launch.
-------------------------------------------------------------------------------
dofile(LockOn_Options.common_script_path .. "wsTypes_SAM.lua")
dofile(LockOn_Options.common_script_path .. "wsTypes_Airplane.lua")
dofile(LockOn_Options.common_script_path .. "wsTypes_Ship.lua")
dofile(LockOn_Options.common_script_path .. "wsTypes_Missile.lua")
dofile(LockOn_Options.script_path .. "RWR/rwr_defs.lua")
dofile(LockOn_Options.script_path .. "RWR/rwr_labels.lua")

local dev = GetSelf()
local update_time_step = 0.05
make_default_activity(update_time_step)

-- avSimpleRWR settings (read by DCS from this script's globals)
MaxThreats          = RWR_MAX_CONTACTS
EmitterLiveTime     = 7.0
EmitterSoundTime    = 0.5
LaunchSoundDelay    = 15.0
DefaultType         = 100
RWR_detection_coeff = 0.85

-- antennas: two at the nose, two at the tail, each covering 120 degrees
eyes = {}
eyes[1] = {position = {x =  7.0, y = 0.0, z =  0.5}, orientation = {azimuth = math.rad(45),   elevation = 0.0}, field_of_view = math.rad(120)}
eyes[2] = {position = {x =  7.0, y = 0.0, z = -0.5}, orientation = {azimuth = math.rad(-45),  elevation = 0.0}, field_of_view = math.rad(120)}
eyes[3] = {position = {x = -8.0, y = 0.5, z =  1.5}, orientation = {azimuth = math.rad(135),  elevation = 0.0}, field_of_view = math.rad(120)}
eyes[4] = {position = {x = -8.0, y = 0.5, z = -1.5}, orientation = {azimuth = math.rad(-135), elevation = 0.0}, field_of_view = math.rad(120)}

-------------------------------------------------------------------------------
local function param(name) return get_param_handle(name) end
local function num(h)
	local v = h:get()
	if type(v) == "number" then return v end
	return tonumber(v) or 0
end
local function str(h)
	local v = h:get()
	if v == nil then return "" end
	return tostring(v)
end

-- raw contacts from avSimpleRWR
local FIELDS = {"AZIMUTH", "ELEVATION", "POWER", "SIGNAL", "GENERAL_TYPE", "UNIT_TYPE", "PRIORITY", "SOURCE", "TIME"}
local raw = {}
for i = 1, RWR_MAX_CONTACTS do
	raw[i] = {}
	for _, f in ipairs(FIELDS) do
		raw[i][f] = param(string.format("RWR_CONTACT_%02d_%s", i, f))
	end
end

-- scope symbols
local slot = {}
for i = 1, RWR_SLOTS do
	slot[i] = {}
	for _, f in ipairs(RWR_SLOT_FIELDS) do
		slot[i][f] = param(string.format("F117_RWR_S%02d_%s", i, f))
	end
end
local P_ON     = param("F117_RWR_ON")
local P_LAUNCH = param("F117_RWR_LAUNCH")
local P_COUNT  = param("F117_RWR_COUNT")
local P_SOURCE = param("F117_RWR_SOURCE")	-- 0 none, 1 export bridge, 2 avSimpleRWR, 3 self test
local P_OFF    = param("F117_RWR_OFF")	-- 1 = KY-58 MODE knob at P: RWR/SPO off (SYSTEM/ext_sys.lua BX.KY)

local now = 0

-------------------------------------------------------------------------------
-- labels
-------------------------------------------------------------------------------
local GENERIC = {
	[RWR_GT_EWR]      = "EW",
	[RWR_GT_AIRCRAFT] = "AIR",
	[RWR_GT_SURFACE]  = "GND",
	[RWR_GT_SHIP]     = "SHP",
	[RWR_GT_MISSILE]  = "MSL",
}
local function label(c)
	return rwr_label_text(c.label) or GENERIC[c.gt] or "U"
end

-------------------------------------------------------------------------------
-- source 1: export bridge
-------------------------------------------------------------------------------
local exp = {n = 0, t = -1e9, s = {}}
for i = 1, RWR_SLOTS do exp.s[i] = {0, 0, 0, 0, 0} end

dev:listen_command(RWR_EXP_BASE)
for i = 1, RWR_SLOTS do
	for k = 1, RWR_EXP_FIELDS do
		dev:listen_command(RWR_EXP_BASE + 10 * i + k)
	end
end

local function export_command(command, value)
	if command == RWR_EXP_BASE then
		exp.n = math.max(0, math.min(RWR_SLOTS, math.floor((value or 0) + 0.5)))
		exp.t = now
		return true
	end
	local d = command - RWR_EXP_BASE
	local i, k = math.floor(d / 10), d % 10
	if i >= 1 and i <= RWR_SLOTS and k >= 1 and k <= RWR_EXP_FIELDS then
		exp.s[i][k] = value or 0
		return true
	end
	return false
end

local function export_contacts()
	local list = {}
	for i = 1, exp.n do
		local s = exp.s[i]
		local gt = math.floor(s[2] + 0.5)
		local c = {
			-- scope bearing: positive to the right
			rel    = RWR_EXPORT_AZ_SIGN * s[1],
			gt     = gt,
			signal = math.max(1, math.min(3, math.floor(s[3] + 0.5))),
			power  = s[4],
			label  = s[5],
		}
		if gt == RWR_GT_MISSILE then c.signal = RWR_SIGNAL_LAUNCH end
		list[#list + 1] = c
	end
	return list
end

-------------------------------------------------------------------------------
-- source 2: avSimpleRWR
-------------------------------------------------------------------------------
local function live(c)
	return num(c.SIGNAL) >= 0.5 and num(c.POWER) > 0 and num(c.TIME) >= 0
end

local function rank(c)
	-- launch > lock > search, then stronger signal first
	return c.signal * 10 + c.power
end

local function simple_rwr_contacts()
	local list, by_src = {}, {}
	for i = 1, RWR_MAX_CONTACTS do
		local r = raw[i]
		local ut = str(r.UNIT_TYPE)
		if ut ~= "" and ut ~= "0" and live(r) then
			local c = {
				rel    = -num(r.AZIMUTH),	-- avSimpleRWR azimuth is positive to the left
				power  = num(r.POWER),
				signal = math.floor(num(r.SIGNAL) + 0.5),
				gt     = math.floor(num(r.GENERAL_TYPE) + 0.5),
				label  = rwr_label_index(ut),
			}
			local src = num(r.SOURCE)
			local key = src ~= 0 and src or (ut .. math.floor(c.rel * 6))
			local old = by_src[key]
			if not old then
				by_src[key] = c
				list[#list + 1] = c
			elseif rank(c) > rank(old) then
				for k = 1, #list do if list[k] == old then list[k] = c end end
				by_src[key] = c
			end
		end
	end
	return list
end

-------------------------------------------------------------------------------
-- self test: dummy threats for TEST_TIME seconds (checks the scope layout)
-------------------------------------------------------------------------------
local CMD_RWR_TEST = 10910
local TEST_TIME = 5.0
local test_until = -1
dev:listen_command(CMD_RWR_TEST)

local TEST_CONTACTS = {
	{rel = math.rad(0),    power = 0.9, signal = 3, gt = RWR_GT_SURFACE,  label = rwr_label_index("S-300PS 40B6M tr")},
	{rel = math.rad(60),   power = 0.6, signal = 2, gt = RWR_GT_AIRCRAFT, label = rwr_label_index("MiG-29S")},
	{rel = math.rad(-45),  power = 0.4, signal = 1, gt = RWR_GT_SURFACE,  label = 0},
	{rel = math.rad(-150), power = 0.1, signal = 1, gt = RWR_GT_EWR,      label = 0},
	{rel = math.rad(135),  power = 0.3, signal = 1, gt = RWR_GT_SHIP,     label = 0},
	{rel = math.rad(-100), power = 0.5, signal = 1, gt = RWR_GT_AIRCRAFT, label = 0},
}

-------------------------------------------------------------------------------
local function clear_slot(s)
	s.V:set(0) s.LOCK:set(0) s.LAUNCH:set(0) s.AIR:set(0) s.SHIP:set(0) s.CODE:set(0)
end

function post_initialize()
	pcall(function() dev:set_power(true) end)
	P_ON:set(1)
	P_LAUNCH:set(0)
	P_COUNT:set(0)
	P_SOURCE:set(0)
	for i = 1, RWR_SLOTS do
		slot[i].X:set(0) slot[i].Y:set(0)
		clear_slot(slot[i])
	end
end

function SetCommand(command, value)
	if command == CMD_RWR_TEST then
		test_until = now + TEST_TIME
	else
		export_command(command, value)
	end
end

function update()
	now = now + update_time_step
	pcall(function() dev:set_power(true) end)

	local list, source
	if now < test_until then
		list, source = TEST_CONTACTS, 3
	elseif now - exp.t <= RWR_EXP_TIMEOUT then
		list, source = export_contacts(), 1
	else
		list, source = simple_rwr_contacts(), 2
	end
	-- switched off on the KY-58 MODE knob: blank scope, no symbols
	local off = (tonumber(P_OFF:get()) or 0) > 0.5
	P_ON:set(off and 0 or 1)
	if off then list, source = {}, 0 end
	local sorted = {}
	for i, c in ipairs(list) do sorted[i] = c end
	table.sort(sorted, function(a, b) return rank(a) > rank(b) end)

	local flash = (now % (RWR_FLASH_ON + RWR_FLASH_OFF)) < RWR_FLASH_ON
	local any_launch = false

	for i = 1, RWR_SLOTS do
		local s, c = slot[i], sorted[i]
		if c then
			-- stronger signal = closer to the centre; early warning radars on the edge
			local p = math.max(0, math.min(1, c.power or 0))
			local r = RWR_R_OUTER - p * (RWR_R_OUTER - RWR_R_INNER)
			if c.gt == RWR_GT_EWR then r = RWR_R_OUTER end
			s.X:set(r * math.sin(c.rel))
			s.Y:set(r * math.cos(c.rel))
			local launch = c.signal >= RWR_SIGNAL_LAUNCH
			if launch then any_launch = true end
			s.CODE:set(rwr_code_number(label(c)))
			s.AIR:set(c.gt == RWR_GT_AIRCRAFT and 1 or 0)
			s.SHIP:set(c.gt == RWR_GT_SHIP and 1 or 0)
			s.LOCK:set(c.signal >= RWR_SIGNAL_LOCK and 1 or 0)
			s.LAUNCH:set((launch and flash) and 1 or 0)
			s.V:set((not launch or flash) and 1 or 0)	-- launch symbols blink
		else
			clear_slot(s)
		end
	end

	P_LAUNCH:set(any_launch and 1 or 0)
	P_COUNT:set(#sorted)
	P_SOURCE:set(source)
end

need_to_be_closed = false
