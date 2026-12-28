-------------------------------------------------------------------------------
-- F-117A NightHawk - scripted laser for laser-guided bombs
--
-- When an F-117A releases a laser-guided bomb (GBU-10/12/16/24/27 ..., not the GPS
-- bombs), a laser spot (Spot.createLaser, code 1688 = the default code of the
-- bombs) is put on the ELINT pod's target and kept on it until
-- the bomb hits. If there is a unit at the pod's target the spot follows that
-- unit (moving targets); otherwise it stays on the pod's point. The spot does
-- not depend on the pod after release, so the pod's gimbal limit no longer
-- breaks the guidance.
--
-- How: this hook (GUI state) reads the pod's target the same way as the POD
-- TRACK autopilot (LoGetTargetInformation, see Scripts/F-117A_RWR_Export.lua)
-- and hands it to the mission scripting environment, the only place where
-- Spot.createLaser exists, with net.dostring_in("mission", a_do_script(...)).
-- Works in single player and on the host of a multiplayer game.
--
-- INSTALL: copy this file to  Saved Games\DCS\Scripts\Hooks\
-------------------------------------------------------------------------------
local F117_UNIT_TYPE = "F-117A"
local PUSH_PERIOD    = 0.1     -- s between pod updates sent to the mission
local INJECT_PERIOD  = 5       -- s between (guarded) re-injections of the mission code

-- Runs in the mission scripting environment. Guarded: injecting it again is harmless.
local MISSION_CODE = [==[
if not F117L then
	F117L = {
		CODE      = 1688,                 -- laser code the bombs look for
		-- Which weapons get a laser: every BOMB whose guidance is LASER (weapon descriptor),
		-- so GPS bombs (INS guidance) and missiles are left out. WEAPONS is the backup
		-- when a weapon's descriptor cannot be read.
		WEAPONS   = {GBU_10 = true, GBU_12 = true, GBU_16 = true, GBU_24 = true, GBU_27 = true,
		             GBU_28 = true, KAB_500L = true, KAB_1500L = true},
		SEARCH_R  = 40,                   -- m around the pod point to look for a unit
		POD_MAX_AGE = 1.0,                -- s: pod data older than this is not used
		STEP      = 0.1,                  -- s between spot updates
		LINGER    = 1.0,                  -- s the spot stays after the bomb is gone
		pod = nil, pod_t = -1e9, shots = {},
	}
	function F117L.setPod(x, y, z) F117L.pod = {x = x, y = y, z = z}; F117L.pod_t = timer.getTime() end
	function F117L.clearPod() F117L.pod = nil end

	local function pod_now()
		if F117L.pod and timer.getTime() - F117L.pod_t <= F117L.POD_MAX_AGE then return F117L.pod end
		return nil
	end

	local function exists(o)
		if not o then return false end
		local ok, r = pcall(o.isExist, o)
		return ok and r
	end

	local function unit_at(p)
		local best, bd
		local vol = {id = world.VolumeType.SPHERE, params = {point = p, radius = F117L.SEARCH_R}}
		pcall(world.searchObjects, {Object.Category.UNIT, Object.Category.STATIC}, vol, function(o)
			local ok, op = pcall(o.getPoint, o)
			if ok and op then
				local d = (op.x - p.x) ^ 2 + (op.z - p.z) ^ 2
				if not bd or d < bd then best, bd = o, d end
			end
			return true
		end)
		return best
	end

	local function tell(unit, msg)
		pcall(function() trigger.action.outTextForGroup(unit:getGroup():getID(), msg, 5) end)
	end

	-- laser-guided bomb? (descriptor first, name list as the backup). GPS bombs are left
	-- out by name too: the mod's own JDAMs (f117_gbu_38, gbu-31, f117_gbu_31_blu109) are
	-- declared with the laser-bomb type number, so their descriptor may say LASER.
	local function laser_bomb(w)
		local okN, wt = pcall(w.getTypeName, w)
		if okN and type(wt) == "string" and wt:lower():find("gbu[_%-]3%d") then return false end
		local ok, d = pcall(w.getDesc, w)
		if ok and type(d) == "table" and d.category and d.guidance then
			return d.category == Weapon.Category.BOMB and d.guidance == Weapon.GuidanceType.LASER
		end
		return okN and F117L.WEAPONS[wt] or false
	end

	F117L.handler = {}
	function F117L.handler:onEvent(e)
		if not e or e.id ~= world.event.S_EVENT_SHOT then return end
		local src, w = e.initiator, e.weapon
		if not (src and w) then return end
		local ok1, st = pcall(src.getTypeName, src)
		if not (ok1 and st == "F-117A" and laser_bomb(w)) then return end
		local p = pod_now()
		if not p then
			-- (message "F-117A LASER: no ELINT pod target - no laser" removed 2026-11-24, user request)
			return
		end
		local tgt = unit_at(p)
		local aim = {x = p.x, y = p.y, z = p.z}
		if tgt then aim = tgt:getPoint(); aim.y = aim.y + 1 end
		local ok, spot = pcall(Spot.createLaser, src, {x = 0, y = -1.5, z = 0}, aim, F117L.CODE)
		if not ok or not spot then
			tell(src, "F-117A LASER: could not create the laser")
			return
		end
		F117L.shots[#F117L.shots + 1] = {w = w, spot = spot, tgt = tgt, aim = aim, src = src, linger = F117L.LINGER}
	end
	world.addEventHandler(F117L.handler)

	function F117L.update(_, t)
		for i = #F117L.shots, 1, -1 do
			local sh = F117L.shots[i]
			if exists(sh.tgt) then
				local ok, p = pcall(sh.tgt.getPoint, sh.tgt)
				if ok and p then sh.aim = {x = p.x, y = p.y + 1, z = p.z} end
			elseif not sh.tgt then
				local p = pod_now()            -- no unit: follow the pod while it still has the point
				if p then sh.aim = {x = p.x, y = p.y, z = p.z} end
			end
			local alive = exists(sh.w) and exists(sh.src)
			if not alive then sh.linger = sh.linger - F117L.STEP end
			if sh.linger <= 0 then
				pcall(sh.spot.destroy, sh.spot)
				table.remove(F117L.shots, i)
			else
				pcall(sh.spot.setPoint, sh.spot, sh.aim)
			end
		end
		return t + F117L.STEP
	end
	timer.scheduleFunction(F117L.update, nil, timer.getTime() + F117L.STEP)
	env.info("[F-117A laser] mission code installed")
end
]==]

local function log(msg) pcall(function() net.log("[F-117A LaserHook] " .. msg) end) end

local function in_mission(code)
	local ok, err = pcall(net.dostring_in, "mission", "a_do_script(" .. string.format("%q", code) .. ")")
	if not ok then log("dostring_in failed: " .. tostring(err)) end
	return ok
end

-- the export functions, wherever this state has them
local function export_fn(name)
	if type(Export) == "table" and type(Export[name]) == "function" then return Export[name] end
	if type(_G[name]) == "function" then return _G[name] end
	return nil
end

local function first_point(list)
	if type(list) ~= "table" then return nil end
	for _, tg in pairs(list) do
		local p = type(tg) == "table" and type(tg.position) == "table" and tg.position.p
		if type(p) == "table" and p.x and p.y and p.z then return p end
	end
	return nil
end

-- the ELINT pod's target point (locked list first, then the target list)
local function pod_point()
	for _, name in ipairs({"LoGetLockedTargetInformation", "LoGetTargetInformation"}) do
		local f = export_fn(name)
		if f then
			local ok, list = pcall(f)
			local p = ok and first_point(list)
			if p then return p end
		end
	end
	return nil
end

local next_push, next_inject, told = 0, 0, false

local handler = {}

function handler.onSimulationStart()
	next_push, next_inject, told = 0, 0, false
end

function handler.onSimulationFrame()
	local okT, unit_type = pcall(DCS.getPlayerUnitType)
	if not okT or unit_type ~= F117_UNIT_TYPE then return end
	local okM, t = pcall(DCS.getModelTime)
	if not okM or type(t) ~= "number" or t < next_push then return end
	next_push = t + PUSH_PERIOD
	if not told then
		told = true
		log("active; LoGetTargetInformation " .. (export_fn("LoGetTargetInformation") and "found" or "NOT FOUND in this state"))
	end
	if t >= next_inject then
		next_inject = t + INJECT_PERIOD
		in_mission(MISSION_CODE)
	end
	local p = pod_point()
	if p then
		in_mission(string.format("if F117L then F117L.setPod(%.2f, %.2f, %.2f) end", p.x, p.y, p.z))
	else
		in_mission("if F117L then F117L.clearPod() end")
	end
end

DCS.setUserCallbacks(handler)
log("loaded")
