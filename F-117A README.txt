# F-117A

Flyable F-117A mod for DCS World, by Chazz Barramundi (Burning Skies DCS servers) / External model by JINXX

INSTALL (do not skip steps 2 and 3!)
-------
1. Copy the "Mods" folder from this archive into your
   Saved Games\DCS folder.

   The aircraft folder must keep the name "F-117A NightHawk":
   Saved Games\DCS\Mods\aircraft\F-117A NightHawk\entry.lua

2. Export bridge (needed for the STORES, NAV, STEER and MAP pages, RWR
   threats, GRDR ground radar, POD TRACK, pod slew, TACAN, ILS and the HUD
   cues).
   Add this as ONE line at the end of Saved Games\DCS\Scripts\Export.lua
   (create the file if you do not have one):

pcall(function() local lfs=require('lfs'); dofile(lfs.writedir()..'Mods/aircraft/F-117A NightHawk/Scripts/F-117A_RWR_Export.lua'); end)

3. Laser hook (keeps laser-guided bombs guiding after the pod loses lock).
   Copy
     Mods\aircraft\F-117A NightHawk\Scripts\Hooks\F-117A_LaserHook.lua
   to
     Saved Games\DCS\Scripts\Hooks\
   (create the Hooks folder if needed). Works in single player and on the
   host of a multiplayer game.

FEATURES
-------
Cockpit
- Clickable F-117 cockpit with moving switches, knobs, stick, throttles,
  rudder pedals, gear handle and canopy.
- Two MFDs with 20 bezel buttons each. Pages: STORES, FUEL, ENGINE, FLIGHT,
  NAV, STEER, GRDR, CAUTION, MAP, HUD and RWR.
- Green HUD with flight path marker, pitch ladder, heading tape, navigation
  cues and weapon release cues.
- FLIGHT CONTROLS text display with start-up prompts, and CDU displays.
- Caution panel, MASTER CAUTION and adjustable cockpit lighting.
- Night vision goggles.

Systems
- Cold start with battery, APU, engine start, left and right generators and
  external ground power. Battery power is limited.
- Parking brake, trim panel, refuelling door and exterior lights
  (navigation, formation, anti-collision, taxi and landing).
- Individual control of the left and right bomb bay doors, or automatic
  opening and closing on weapon release.

Autopilot
- Attitude, barometric altitude, radar altitude and heading hold.
- Speed hold.
- Steering to the route, your own steerpoints, an ILS station or the
  targeting pod's target. ILS steering does not descend or land the jet.

Navigation and radios
- CDU keypad for entering and storing up to 20 steerpoints.
- Moving map showing the route and airfields (10 to 160 nm).
- TACAN and ILS with HUD cues.
- UHF radio with 20 presets and guard channel, with SRS support.
- Radar warning receiver.
- Ground radar page (GRDR): ground units and ships ahead as unidentified
  blips, with terrain masking, a moving-target mode, 5 to 40 nm ranges and a
  reticle where the TV pod is looking. It is simulated by the mod. In
  multiplayer the server must allow object export.

Sensors and weapons
- TV targeting pod (FLIR knob) with zoom, point or unit lock, night TV and
  laser. The pod needs 45 seconds to warm up.
- TV pod slew to the selected CDU steerpoint (SNSR UPDT key or RAlt+O).
- Anti-radar targeting (DLIR knob) with the L-081 pod and AGM-88C.
- HUD release countdown and steering line for bombs.
- Two bomb bays, with single or paired release.
    Laser guided:  GBU-10, GBU-12, GBU-16, GBU-24, GBU-27
    GPS guided:    GBU-31, GBU-31 penetrator, GBU-38
    Unguided:      Mk-82, Mk-82 x4, Mk-84
    Cluster:       CBU-87, CBU-97
    Anti-radar:    AGM-88C (left bay), L-081 pod (right bay)
  Not every weapon has been fully tested on this aircraft.
- Weapons only release through an open bay door. Bind your trigger to the
  "Weapon Fire" command under Options > Controls > F-117A (Space on the
  keyboard).

Extras
- Nine liveries: USAF 49th FW, USAF ED 813, RAF 617 Sqn, RAF black,
  RAF grey, British DPM woodland, JAF Iga Sqn, JAF Koka Sqn and winter camo.
- In-game kneeboard with 17 pages.

Flight model and limitations
- Uses the DCS F-15C flight model. You need Flaming Cliffs or the F-15C
  module.
- No chaff, flares, ECM, air-to-air radar or gun.
- DO NOT EJECT. Ejecting crashes DCS.


OPTIONS
-------
Clickable cockpit: on by default (Clickable_allowed in
  Options\optionsDb.lua).

UHF radio presets: edit
  Cockpit\Scripts\RADIO\radio_presets.lua

SRS (SimpleRadio Standalone) support is automatic.


MANUAL
------
The in-game kneeboard holds the cockpit guide, start-up, landing, autopilot,
navigation, ground radar and weapon delivery pages. The same pages are PNG files in
  Cockpit\Scripts\KNEEBOARD\pages


UNINSTALL
---------
Delete the "F-117A NightHawk" folder, remove the line you added to
Export.lua, and delete F-117A_LaserHook.lua from Scripts\Hooks.


Licence
---------
F-117A NightHawk mod © 2026 Chazz Barramundi

Except for the third-party material listed below, this mod is licensed under
Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International
(CC BY-NC-SA 4.0): https://creativecommons.org/licenses/by-nc-sa/4.0/

You may copy, share, edit and fork this mod, provided that:

- You credit "Chazz Barramundi", link to the licence and state what you changed.
- You do not sell it or use it commercially.
- You release your edited versions under the same licence.

This mod is free. If you paid for it, you should not have.

DCS World and its assets are the property of Eagle Dynamics. This is an
unofficial mod, not affiliated with or endorsed by Eagle Dynamics or
Lockheed Martin.
