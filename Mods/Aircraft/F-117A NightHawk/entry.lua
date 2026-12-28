self_ID = "F-117A"

-- Unit type name: the stock DCS 'F-117A', made flyable by this mod.
-- DCS loads the cockpit model "Cockpit_" .. type name, i.e. Cockpit/Shape/Cockpit_F-117A.EDM (F-15C pit).
F117_TYPE_NAME = "F-117A"

declare_plugin(self_ID,
{
image     	 = current_mod_path .. "F-117A.png",
installed 	 = true, -- if false that will be place holder , or advertising
dirName	  	 = current_mod_path,
displayName     = _("F-117A"),
developerName   =   "ChazzBarramundi/Jinxx",

fileMenuName = _("F-117A"),
version		 = "2.0.1",
state		 = "installed",
info		 = _("The Lockheed F-117 Nighthawk is a single-seat, twin-engine stealth ground-attack aircraft formerly operated by the United States Air Force developed from the Have Blue technology demonstrator and produced by Lockheed's Skunk Works. It is the first operational aircraft to be designed around stealth technology. The maiden flight of the F-117 happened in 1981 and the aircraft achieved initial operating capability status in October 1983. The Nighthawk spent much of its early service life shrouded in secrecy, until it was acknowledged and unveiled to the world in November 1988."),

Skins	=
		{
			{
				name	= _("F-117A"),
				dir		= "Theme"
			},
		},
Missions =
	{
		{
			name		    = _("F-117A"),
			dir			    = "Missions",
  		},
	},
LogBook =
	{
		{
			name		= _("F-117A"),
			type		= F117_TYPE_NAME,
		},
	},
-- Options folder: required for DCS to load Options/optionsDb.lua, which also holds
-- the controls fix (makes the F-117A use its own F-117A input profile).
Options =
	{
		{
			name		= _("F-117A"),
			nameId		= "F-117A",
			dir			= "Options",
			CLSID		= "{F-117A options}"
		},
	},
-- Key = the input name DCS uses for the (stock) F-117A, NOT the type name.
-- Stock units made flyable use lowercase legacy names (cf. the IL-76MD mod: "il-76md");
-- DCS has saved this mod's binds under Config/Input/f-117 before, so "f-117" is used,
-- with "f-117a" as a fallback. name.lua makes both show as one "F-117A" entry.
InputProfiles =
	{
		["f-117"]  = current_mod_path .. '/Input/F-117A',
		["f-117a"] = current_mod_path .. '/Input/F-117A',
	},

})




mount_vfs_model_path	(current_mod_path.."/Shapes")
mount_vfs_liveries_path (current_mod_path.."/Liveries")
mount_vfs_texture_path  (current_mod_path.."/Textures")
mount_vfs_texture_path	(current_mod_path.."/Skins/1/ME")
mount_vfs_texture_path(current_mod_path .. "/Theme/ME")

mount_vfs_texture_path  (current_mod_path ..  "/Cockpit/Textures/F-117A-Cockpit")
mount_vfs_model_path    (current_mod_path ..  "/Cockpit/Shape")

-------------------------------------------------------------------------------------
-- FLIGHT MODEL
--   true  : F-15C flight model DLL (F15.dll) - the mod's original flight model.
--   false : DCS built-in (SFM) flight model of the stock F-117A.
-- (Needle flicker was caused by the Su-25T avionics writing the stock F-15C cockpit
--  args; the cockpit model's gauge args are now renumbered +2000, so either works.)
-- Keep true: with false (DCS built-in model) the landing gear and flaps stop working.
local USE_F15C_FLIGHT_MODEL = true

if USE_F15C_FLIGHT_MODEL then
	local cfg_path = current_mod_path ..  "/FM/config.lua"
	dofile(cfg_path)
	F117A[1] 				= 'F-15C'
	F117A[2] 				= 'F15'
	F117A.config_path 		= cfg_path
else
	F117A = {nil}
end
F117A.old 				= 54	-- Su-25T avionics (A-G sensors / HUD); 6 = F-15C avionics
F117A.user_options 	= F117_TYPE_NAME

dofile(current_mod_path.."/Views.lua")
make_view_settings(F117_TYPE_NAME, ViewSettings, SnapViews)
make_flyable(F117_TYPE_NAME, current_mod_path..'/Cockpit/Scripts/', F117A , current_mod_path..'/comm.lua')--F15 PFM
-------------------------------------------------------------------------------------
dofile(current_mod_path..'/Weapons/gbu-31.lua')
dofile(current_mod_path..'/Weapons/gbu-31v3b.lua')
dofile(current_mod_path..'/Weapons/gbu-38.lua')
dofile(current_mod_path..'/Weapons/mk-82x4.lua')
dofile(current_mod_path..'/F-117A.lua')
-------------------------------------------------------------------------------------
add_plugin_systems('F-117A Clickable', '*', current_mod_path..'/Clickable/Cockpit/Scripts/',
	{
		[F117_TYPE_NAME] = {enable_options_key_for_unit = 'Clickable_allowed'},
	}
)
-------------------------------------------------------------------------------------
plugin_done()
