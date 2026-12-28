-------------------------------------------------------------------------------
-- F-117A NightHawk - controls fix (GUI state)
--
-- This file is loaded by DCS in its GUI Lua state at startup. That is the
-- state where DCS builds each player aircraft's input layer and where the
-- in-mission menu lives, so it is the one mod file that can fix the controls.
--
-- Because the jet flies with the Su-25T avionics (old = 54), DCS builds the
-- F-117A's input layer ("Unit F-117") from the Su-25T Input folder, which
-- makes "F-117" an alias of the Su-25T profile: the jet uses the Su-25T binds
-- and Adjust Controls opens Su-25T. We redirect that one call to this mod's
-- Input/F-117A folder, so the layer is built from the F-117A profile (your
-- binds in Config/Input/f-117) and Adjust Controls resolves to F-117A.
-- Everything is pcall-protected; if anything fails DCS behaves as before.
-------------------------------------------------------------------------------
pcall(function()
	if _G.F117A_CONTROLS_PATCH then return end
	_G.F117A_CONTROLS_PATCH = true

	local F117_UNIT_TYPE  = "F-117A"
	local F117_INPUT_NAME = "f-117"	-- InputProfiles key in entry.lua

	local function say(msg)
		pcall(print, "[F-117A controls] " .. tostring(msg))
	end

	-- <mod>/Input/F-117A, derived from this file's own location
	local input_path
	pcall(function()
		local src = debug.getinfo(1, "S").source
		if src:sub(1, 1) == "@" then src = src:sub(2) end
		local root = src:match("^(.*)[/\\][Oo]ptions[/\\][^/\\]+$")
		if root then input_path = root .. "/Input/F-117A" end
	end)
	if not input_path then
		pcall(function() input_path = lfs.writedir() .. "Mods/aircraft/F-117A NightHawk/Input/F-117A" end)
	end

	local okD, DCS = pcall(require, "DCS")
	local function player_type()
		if not okD or not DCS or not DCS.getPlayerUnitType then return nil end
		local ok, t = pcall(DCS.getPlayerUnitType)
		return ok and t or nil
	end

	-- 1) build the F-117A's input layer from the F-117A profile
	local function patch_loader(Loader)
		if type(Loader) ~= "table" or Loader.__f117_patched then return end
		if type(Loader.createUnitLayer) ~= "function" then return end
		Loader.__f117_patched = true
		local orig = Loader.createUnitLayer

		Loader.createUnitLayer = function(unitName, pluginPath, ...)
			local redirect = false
			pcall(function()
				local u = string.lower(tostring(unitName))
				local p = string.lower(tostring(pluginPath))
				if u == "f-117" or u == "f-117a" then
					redirect = true
				elseif player_type() == F117_UNIT_TYPE and p:find("su%-25t") then
					redirect = true
				end
			end)
			if redirect and input_path then
				say("createUnitLayer(" .. tostring(unitName) .. ", " .. tostring(pluginPath) .. ") -> " .. input_path)
				local ok, err = pcall(orig, unitName, input_path, ...)
				if ok then return end
				say("redirect failed (" .. tostring(err) .. "), using DCS default")
			end
			return orig(unitName, pluginPath, ...)
		end
		say("input layer patch installed (" .. tostring(input_path) .. ")")
	end

	-- 2) Adjust Controls button: open the F-117A profile while in the F-117A
	local function patch_menu(GameMenu)
		if type(GameMenu) ~= "table" or GameMenu.__f117_patched then return end
		if type(GameMenu.show) ~= "function" then return end
		GameMenu.__f117_patched = true
		local orig_show = GameMenu.show
		local we_set = false

		GameMenu.show = function(...)
			pcall(function()
				if player_type() == F117_UNIT_TYPE then
					GameMenu.custom_input_profile_name = F117_INPUT_NAME
					we_set = true
				elseif we_set then
					GameMenu.custom_input_profile_name = nil
					we_set = false
				end
			end)
			return orig_show(...)
		end
		say("Adjust Controls patch installed")
	end

	-- 3) GPS bombs in the loadout / rearm menus.
	-- DCS rejects this mod's F-117A.lua (the stock F-117A can't be replaced), so
	-- the stock loadout list is used, which has no JDAMs. The Mission Editor and
	-- the rearm screen build their menus from the Lua copy of the unit database
	-- in this GUI state, so the mod's GBU-31s (Weapons/gbu-31*.lua) are added
	-- to every F-117A station that can carry a GBU-27.
	local GBU27 = "{EF0A9419-01D6-473B-99A3-BEBDB923B14D}"
	local ADD_CLSIDS = {
		"F117_GBU31",            -- GBU-31 2000 lb JDAM (this mod)
		"F117_GBU31_BLU_109",    -- GBU-31 JDAM BLU-109 penetrator (this mod)
		"F117_GBU38",            -- GBU-38 500 lb JDAM (this mod; the stock {GBU-38} won't release)
		-- TV-guided weapons were removed: the GBU-12 TV and KAB-500Kr (the Su-25T avionics
		-- would not release them or they did not track) and the Kh-29T (user, 2026-11-19).
		-- stock anti-radiation missile, cued by the Fantasmagoria pod below.
		-- Untested: the Su-25T avionics may not fire it (they know Kh-58U / Kh-25MPU).
		"{B06DD79A-F21E-4EB9-BD9D-AB3844618C93}",   -- AGM-88C HARM (stock)
		-- stock DCS weapons (untested on this aircraft: may not release or sit right in the bay)
		"{51F9AAE5-964F-4D21-83FB-502E3BFE5F8A}",   -- GBU-10 2000 lb laser-guided
		"{DB769D48-67D7-42ED-A2BE-108D566C8B1E}",   -- GBU-12 500 lb laser-guided
		"{0D33DDAE-524F-4A4E-B5B8-621754FE3ADE}",   -- GBU-16 1000 lb laser-guided
		"{34759BBC-AF1E-4AEE-A581-498FF7A6EBCE}",   -- GBU-24 2000 lb laser-guided
		"{AB8B8299-F1CC-4359-89B5-2172E0CF4A5A}",   -- Mk-84 2000 lb
		"{BCE4E030-38E9-423E-98ED-24BE3DA87C32}",   -- Mk-82 500 lb
		"F117_MK82x4",                              -- 4 x Mk-82 500 lb (this mod, Weapons/mk-82x4.lua)
		"{CBU-87}",                                 -- CBU-87 cluster
		"{5335D97A-35A5-4643-9D9B-026C75961E52}",   -- CBU-97 cluster
		-- ELINT pod for the Su-25T avionics (stock gimbal limits)
		"{0519A264-0AB6-11d6-9193-00A0249B6F00}",   -- L-081 Fantasmagoria ELINT pod
	}

	-- stores limited to one station (pylon Number); everything else goes on both bays
	local ONLY_ON = {
		["{B06DD79A-F21E-4EB9-BD9D-AB3844618C93}"] = 1,   -- AGM-88C HARM: pylon 1 only
		["{0519A264-0AB6-11d6-9193-00A0249B6F00}"] = 2,   -- L-081 Fantasmagoria pod: pylon 2 only
	}

	local function add_jdams(planes)
		if type(planes) ~= "table" then return 0 end
		local added = 0
		for _, unit in pairs(planes) do
			if type(unit) == "table" and (unit.Name == F117_UNIT_TYPE or unit.type == F117_UNIT_TYPE)
			   and type(unit.Pylons) == "table" then
				for pidx, pylon in pairs(unit.Pylons) do
					local launchers = type(pylon) == "table" and pylon.Launchers
					local pnum = type(pylon) == "table" and tonumber(pylon.Number) or pidx					if type(launchers) == "table" then
						local has = {}
						local bay = false
						for _, l in pairs(launchers) do
							if type(l) == "table" and l.CLSID then
								has[l.CLSID] = true
								if l.CLSID == GBU27 then bay = true end
							end
						end
						if bay then
							for _, clsid in ipairs(ADD_CLSIDS) do
								local only = ONLY_ON[clsid]
								if not has[clsid] and (only == nil or only == pnum) then
									table.insert(launchers, {CLSID = clsid})
									added = added + 1
								end
							end
							-- take a restricted store off the other station if it is there already
							for i = #launchers, 1, -1 do
								local l = launchers[i]
								local only = type(l) == "table" and ONLY_ON[l.CLSID]
								if only and only ~= pnum then table.remove(launchers, i) end
							end
						end
					end
				end
			end
		end
		return added
	end

	local function patch_db(api)
		if type(api) ~= "table" or api.__f117_jdam then return end
		local function run(where)
			local planes
			pcall(function() planes = api.db and api.db.Units.Planes.Plane end)
			if not planes then pcall(function() planes = _G.db and _G.db.Units.Planes.Plane end) end
			local n = add_jdams(planes)
			say("GBU-31 loadouts added to F-117A stations: " .. n .. " (" .. where .. ")")
		end
		if type(api.create) == "function" then
			local orig_create = api.create
			api.create = function(...)
				local r = {orig_create(...)}
				pcall(run, "after database load")
				return (table.unpack or unpack)(r)
			end
		end
		api.__f117_jdam = true
		pcall(run, "now")
	end

	local patchers = {
		["Input.Loader"] = patch_loader,
		["GameMenu"]     = patch_menu,
		["me_db_api"]    = patch_db,
	}

	local pending = false
	for name, fn in pairs(patchers) do
		local m = package.loaded[name]
		if name == "Input.Loader" and type(m) ~= "table" and type(_G.Input) == "table" then
			m = _G.Input.Loader
		end
		if type(m) == "table" then
			pcall(fn, m)
		else
			pending = true
		end
	end
	if not pending then return end

	-- modules not loaded yet: patch them the moment they are first required.
	-- Only the searchers AFTER this one are asked (the B-1B mod adds the same kind of searcher;
	-- asking from index 2 would make two of them call each other).
	local searchers = package.loaders or package.searchers
	local me
	me = function(name)
		local fn = patchers[name]
		if not fn then return nil end
		local start = #searchers + 1
		for i = 1, #searchers do
			if searchers[i] == me then start = i + 1; break end
		end
		for i = start, #searchers do
			local loader = searchers[i](name)
			if type(loader) == "function" then
				return function(...)
					local res = loader(...)
					local m = package.loaded[name]
					if type(m) ~= "table" then m = res end
					pcall(fn, m)
					return res
				end
			end
		end
		return nil
	end
	table.insert(searchers, 1, me)
end)

-------------------------------------------------------------------------------
-- Cockpit options page data (same as the stock Su-25T). Protected so that a
-- problem here can never stop the controls fix above.
-------------------------------------------------------------------------------
local result = {}
pcall(function()
	local oms = require('optionsModsScripts')
	if not modulelocation then
		local src = debug.getinfo(1, "S").source
		if src:sub(1, 1) == "@" then src = src:sub(2) end
		modulelocation = src:match("^(.*[/\\])[Oo]ptions[/\\][^/\\]+$")
	end
	local tblCPLocalList = oms.getTblCPLocalList(modulelocation)
	if type(tblCPLocalList) == "table" and tblCPLocalList["Cockpit_Su-25T"] then
		result.CPLocalList = tblCPLocalList["Cockpit_Su-25T"]
	end
end)

-- clickable cockpit on/off (entry.lua add_plugin_systems ... 'Clickable_allowed')
pcall(function()
	local DbOption = require('Options.DbOption')
	result.Clickable_allowed = DbOption.new():setValue(true):checkbox()
end)

return result