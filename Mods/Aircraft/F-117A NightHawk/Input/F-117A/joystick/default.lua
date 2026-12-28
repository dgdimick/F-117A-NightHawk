local res = external_profile("Config/Input/Aircrafts/base_joystick_binding.lua")
join(res.keyCommands,{

-- UHF radio (Cockpit/Scripts/RADIO/radio.lua) - no default keys
{down = 10960, name = _('UHF Radio - Channel Down'), category = _('UHF Radio')},
{down = 10961, name = _('UHF Radio - Channel Up'), category = _('UHF Radio')},
{down = 11407, name = _('UHF Radio - Frequency Hundreds Down'), category = _('UHF Radio')},
{down = 11408, name = _('UHF Radio - Frequency Hundreds Up'), category = _('UHF Radio')},
{down = 10962, name = _('UHF Radio - Frequency Tens Down'), category = _('UHF Radio')},
{down = 10963, name = _('UHF Radio - Frequency Tens Up'), category = _('UHF Radio')},
{down = 10964, name = _('UHF Radio - Frequency Units Down'), category = _('UHF Radio')},
{down = 10965, name = _('UHF Radio - Frequency Units Up'), category = _('UHF Radio')},
{down = 10966, name = _('UHF Radio - Frequency Decimals Down (25 kHz)'), category = _('UHF Radio')},
{down = 10967, name = _('UHF Radio - Frequency Decimals Up (25 kHz)'), category = _('UHF Radio')},
{down = 10968, name = _('UHF Radio - Volume Down / Off'), category = _('UHF Radio')},
{down = 10969, name = _('UHF Radio - Volume Up / On'), category = _('UHF Radio')},
{down = 10970, name = _('UHF Radio - Mode Back (CHAN/MAN/GUARD)'), category = _('UHF Radio')},
{down = 10972, name = _('UHF Radio - Frequency Decimals Down (100 kHz)'), category = _('UHF Radio')},
{down = 10973, name = _('UHF Radio - Frequency Decimals Up (100 kHz)'), category = _('UHF Radio')},
{down = 10974, name = _('EXT PWR - Electric Power OFF/NORM'), category = _('Engine Panel')},
{down = 10976, name = _('L ENG MASTER - Left Engine On/Off'), category = _('Engine Panel')},
{down = 10977, name = _('R ENG MASTER - Right Engine On/Off'), category = _('Engine Panel')},
{down = 11510, name = _('APU - Start/Stop (battery first; engines start when the ENGINE button is green)'), category = _('Engine Panel')},
{down = 11486, name = _('L GEN - Left Generator On/Off (engine running, then switch ON)'), category = _('Engine Panel')},
{down = 11487, name = _('R GEN - Right Generator On/Off (engine running, then switch ON)'), category = _('Engine Panel')},
{down = 11488, name = _('EXT PWR - Ground Power switch OFF/NORM (ground power only works at NORM)'), category = _('Engine Panel')},
{down = 10984, name = _('LDG/TAXI LIGHT Switch - Off/Taxi/Landing'), category = _('Engine Panel')},{down = 10971, name = _('UHF Radio - Mode Next (CHAN/MAN/GUARD)'), category = _('UHF Radio')},
-- MFD pages (Cockpit/Scripts/STORES/stores.lua)
{down = 10955, name = _('MFD - Next Page'), category = _('MFD')},
{down = 10956, name = _('MFD - Previous Page'), category = _('MFD')},
{down = 10992, name = _('MFD - STORES Page'), category = _('MFD')},
{down = 10993, name = _('MFD - FUEL Page'), category = _('MFD')},
{down = 10994, name = _('MFD - ENGINE Page'), category = _('MFD')},
{down = 10995, name = _('MFD - FLIGHT Page'), category = _('MFD')},
{down = 10996, name = _('MFD - NAV Page'), category = _('MFD')},
{down = 10997, name = _('MFD - CAUTION Page'), category = _('MFD')},
{down = 11403, name = _('MFD MAP - Range Increase'), category = _('MFD')},
{down = 11402, name = _('MFD MAP - Range Decrease'), category = _('MFD')},
-- Client instruments. No default assignments.
{down = 11489, name = _('G-Meter - Reset Peaks (FLIGHT RST)'), category = _('Instruments')},
{down = 11498, name = _('Bingo Fuel - Decrease 500 lb'), category = _('Instruments')},
{down = 11499, name = _('Bingo Fuel - Increase 500 lb'), category = _('Instruments')},
-- Cautions, interior lights, HUD knobs (Cockpit/Scripts/SYSTEM/ext_sys.lua)
{down = 10953, name = _('WARNING/CAUTION - Master Caution Reset'), category = _('Cautions')},
{down = 10954, name = _('LT TEST - Lamp Test (next lamp)'), category = _('Cautions')},
{down = 10958, name = _('Model Part Test (next unknown animation)'), category = _('Cautions')},
{down = 10999, name = _('COCKPIT LTS INST - Instrument Lights (next step, BRT -> OFF)'), category = _('Interior Lights')},
{down = 10998, name = _('COCKPIT LTS CONSOLE - Panel Lettering Lights (next step, BRT -> OFF)'), category = _('Interior Lights')},
{down = 11436, name = _('COCKPIT LTS INST - Instrument Lights Dimmer'), category = _('Interior Lights')},
{down = 11437, name = _('COCKPIT LTS INST - Instrument Lights Brighter'), category = _('Interior Lights')},
{down = 11438, name = _('COCKPIT LTS CONSOLE - Panel Lettering Lights Dimmer'), category = _('Interior Lights')},
{down = 11439, name = _('COCKPIT LTS CONSOLE - Panel Lettering Lights Brighter'), category = _('Interior Lights')},
{down = 10957, name = _('COCKPIT LTS FLOOD/STORM - Flood Lights (next step, BRT -> OFF)'), category = _('Interior Lights')},
{down = 11496, name = _('COCKPIT LTS FLOOD/STORM - Flood Lights Dimmer'), category = _('Interior Lights')},
{down = 11497, name = _('COCKPIT LTS FLOOD/STORM - Flood Lights Brighter'), category = _('Interior Lights')},
{down = 10981, name = _('HUD RTCL/SYM - F-117 HUD Brightness Up'), category = _('HUD')},
{down = 10980, name = _('HUD RTCL/SYM - F-117 HUD Brightness Down'), category = _('HUD')},
{down = 10989, name = _('HUD STBY RTCL - Next Color'), category = _('HUD')},
{down = 10975, name = _('HUD STBY RTCL - Previous Color'), category = _('HUD')},
-- Autopilot
-- the F-117A's own autopilot (Cockpit/Scripts/AUTOPILOT/autopilot.lua)
{down = 10940, name = _('Autopilot - On/Off (Attitude Hold)'), category = _('Autopilot')},
{down = 10950, name = _('Autopilot - Barometric Altitude Hold \'H\''), category = _('Autopilot')},
{down = 10947, up = 10948, name = _('Autopilot override'), category = _('Autopilot')},
{down = 10941, name = _('Autopilot - Attitude Hold'), category = _('Autopilot')},
{down = 10942, name = _('Autopilot - Altitude And Roll Hold'), category = _('Autopilot')},
{down = 10943, name = _('Autopilot - Transition To Level Flight Control'), category = _('Autopilot')},
{down = 10944, name = _('Autopilot - Barometric Altitude Hold'), category = _('Autopilot')},
{down = 10945, name = _('Autopilot - Radar Altitude Hold'), category = _('Autopilot')},
{down = 10946, name = _('Autopilot - Heading Hold'), category = _('Autopilot')},
{down = 11410, name = _('Autopilot - POD TRACK (turn towards ELINT pod lock, hold altitude)'), category = _('Autopilot')},
{down = 10949, name = _('Autopilot Disengage'), category = _('Autopilot')},

-- Systems
{down = iCommandPlaneJettisonFuelTanks, name = _('Jettison Fuel Tanks'), category = _('Systems')},
{pressed = iCommandAltimeterPressureIncrease,	up = iCommandAltimeterPressureStop, name = _('Altimeter Pressure Increase'), category = _('Systems')},
{pressed = iCommandAltimeterPressureDecrease, up = iCommandAltimeterPressureStop, name = _('Altimeter Pressure Decrease'), category = _('Systems')},

-- Systems F15
{down = iCommandPlane_HOTAS_NoseWheelSteeringButton, up = iCommandPlane_HOTAS_NoseWheelSteeringButton, name = _('Nose Gear Maneuvering Range'), category = _('Systems')},
{down = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, up = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, name = _('Nose Wheel Steering'), category = _('Systems')},
-- Systems Su33
{down = iCommandPlaneAirRefuel, name = _('Refueling Boom'), category = _('Systems')},
{down = iCommandPlaneWheelBrakeLeftOn, up = iCommandPlaneWheelBrakeLeftOff, name = _('Wheel Brake Left On/Off'), category = _('Systems')},
{down = iCommandPlaneWheelBrakeRightOn, up = iCommandPlaneWheelBrakeRightOff, name = _('Wheel Brake Right On/Off'), category = _('Systems')},
-- Bomb bay doors: custom commands handled by Cockpit/Scripts/SYSTEM/ext_sys.lua
{down = 10900, name = _('Bomb Bay Doors - Toggle'), category = _('Systems')},
{down = 10901, name = _('Bomb Bay Doors - Open'), category = _('Systems')},
{down = 10902, name = _('Bomb Bay Doors - Close'), category = _('Systems')},
-- DUMP/NORM switch: ripple amount (1 / 2) down / up
{down = 11405, name = _('DUMP/NORM Switch - Ripple Amount Decrease'), category = _('Weapons')},
{down = 11406, name = _('DUMP/NORM Switch - Ripple Amount Increase'), category = _('Weapons')},
{down = 10910, name = _('RWR Self Test'), category = _('Countermeasures')},
{down = iCommandPlanePackWing, name = _('Folding Wings'), category = _('Systems')},

-- Modes
{down = iCommandPlaneModeFI0, name = _('(6) Longitudinal Missile Aiming Mode'), category = _('Modes')},
{down = iCommandPlaneModeGround, name = _('(7) Air-To-Ground Mode'), category = _('Modes')},
{down = iCommandPlaneModeGrid, name = _('(8) Gunsight Reticle Switch'), category = _('Modes')},

-- Sensors
{down = iCommandPlaneChangeLock, up = iCommandPlaneChangeLockUp, name = _('Target Lock'), category = _('Sensors')},
{down = iCommandSensorReset, name = _('Target Unlock'), category = _('Sensors')},
{down = iCommandPlaneRadarCenter, name = _('Target Designator To Center'), category = _('Sensors')},
-- F-117A: the "ELINT pod" view is the electro-optical (TV camera) system.
{down = iCommandPlaneEOSOnOff, name = _('ELINT Pod On/Off'), category = _('Sensors')},
{down = 12003, name = _('ELINT Pod Slew To Steerpoint (CDU SNSR UPDT)'), category = _('Sensors')},
-- Su-25T anti-radar mode: the L-081 Fantasmagoria pod (needs the pod loaded and an
-- anti-radiation missile selected).
{down = iCommandPlaneRadarOnOff, name = _('ICS Switch - Anti-Radar Mode (Fantasmagoria Pod) On/Off'), category = _('Sensors')},
{down = iCommandPlaneLaserRangerOnOff, name = _('Laser Ranger On/Off'), category = _('Sensors')},
{down = iCommandPlaneNightTVOnOff, name = _('Night Vision (FLIR or LLTV) On/Off'), category = _('Sensors')},
{down = 11409, name = _('Center TV - Toggle Overlay / Clean View'), category = _('Sensors')},
{down = 12026, name = _('Sim - Store Present Position in Free Slot'), category = _('Simulator shortcuts')},
{down = 12027, name = _('Sim - FLIGHT Stopwatch Start / Stop / Reset'), category = _('Simulator shortcuts')},
{down = 12028, name = _('Sim - CDU Display Test'), category = _('Simulator shortcuts')},
{pressed = iCommandPlaneRadarUp, up = iCommandPlaneRadarStop, name = _('Target Designator Up'), category = _('Sensors')},
{pressed = iCommandPlaneRadarDown, up = iCommandPlaneRadarStop, name = _('Target Designator Down'), category = _('Sensors')},
{pressed = iCommandPlaneRadarLeft, up = iCommandPlaneRadarStop, name = _('Target Designator Left'), category = _('Sensors')},
{pressed = iCommandPlaneRadarRight, up = iCommandPlaneRadarStop, name = _('Target Designator Right'), category = _('Sensors')},

{down = iCommandPlaneZoomIn, name = _('Display Zoom In'), category = _('Sensors')},
{down = iCommandPlaneZoomOut, name = _('Display Zoom Out'), category = _('Sensors')},
{down = iCommandDecreaseRadarScanArea, name = _('Target Size / Gunpod Elevation Decrease Stepping'), category = _('Sensors')},
{down = iCommandIncreaseRadarScanArea, name = _('Target Size / Gunpod Elevation Increase Stepping'), category = _('Sensors')},
{pressed = iCommandPlaneIncreaseBase_Distance, up = iCommandPlaneStopBase_Distance, name = _('Target Size / Gunpod Elevation Increase'), category = _('Sensors')},
{pressed = iCommandPlaneDecreaseBase_Distance, up = iCommandPlaneStopBase_Distance, name = _('Target Size / Gunpod Elevation Decrease'), category = _('Sensors')},
{down = iCommandChangeRWRMode, name = _('RWR/SPO Mode Select'), category = _('Sensors')},
{down = iCommandPlaneThreatWarnSoundVolumeDown, name = _('RWR/SPO Sound Signals Volume Down'), category = _('Sensors')},
{down = iCommandPlaneThreatWarnSoundVolumeUp, name = _('RWR/SPO Sound Signals Volume Up'), category = _('Sensors')},

-- Weapons                                                                        
{down = iCommandPlaneSalvoOnOff, name = _('Salvo Mode'), category = _('Weapons')},
-- Weapon release goes through the mod (2026-11-24, user): 10903 / 10904 = Weapon Fire down / up; SYSTEM/ext_sys.lua BX.FIRE only passes it on to the sim (iCommandPlaneFire 84)
-- once the bay door of the station that will release is open. The stock Weapon Fire / Weapon Release commands are unbound (rebind your trigger to this one).
{down = 10903, up = 10904, name = _('Weapon Fire'), category = _('Weapons')},
{down = iCommandChangeGunRateOfFire, name = _('Cut Of Burst select'), category = _('Weapons')},
{down = iCommandChangeRippleQuantity, name = _('Ripple Quantity Select/SPPU select'), category = _('Weapons')},
{down = iCommandChangeRippleInterval, name = _('Ripple Interval Increase'), category = _('Weapons')},
{down = iCommandChangeRippleIntervalDown, name = _('Ripple Interval Decrease'), category = _('Weapons')},

})
-- joystick axes 
join(res.axisCommands,{
{action = iCommandPlaneSelecterHorizontalAbs, name = _('Targeting Sensor Slew Horizontal')},
{action = iCommandPlaneSelecterVerticalAbs	, name = _('Targeting Sensor Slew Vertical')},
{action = iCommandPlaneMFDZoomAbs 			, name = _('Targeting Sensor Zoom')},
{action = iCommandPlaneBase_DistanceAbs 	, name = _('Target Box Size / Funnel target wing span / Gunpod Elevation')},
-- wheel brake axes: custom axes reversed in Cockpit/Scripts/SYSTEM/ext_sys.lua and passed on to
-- DCS's wheel brake commands, so toe brakes / sliders need no "Invert" in Axis Tune
{action = 10920, name = _('Wheel Brake')},
{combos = defaultDeviceAssignmentFor("left_wheel_brake"),  action = 10921, name = _('Wheel Brake Left')},
{combos = defaultDeviceAssignmentFor("right_wheel_brake"), action = 10922, name = _('Wheel Brake Right')},
})
-- F-117A: the stock F-117A has no chaff / flare dispensers, so the shared
-- countermeasure dispense bindings are removed (ECM / IR jamming are kept)
do
	local drop = {[iCommandPlaneDropSnar] = true, [iCommandPlaneDropSnarOnce] = true,
	              [iCommandPlaneDropFlareOnce] = true, [iCommandPlaneDropChaffOnce] = true,
	              -- ejection removed: ejecting crashes DCS with this mod (known issue)
	              [iCommandPlaneEject] = true,
	              -- no air-to-air radar modes on the F-117A
	              [iCommandPlaneModeBVR] = true}
	-- binds for things the F-117A does not have: air-to-air radar and gun modes, radar
	-- controls, scan zone, tail hook, fuel tank jettison, gun rate, wingtip smoke
	local function unbind(c) if c then drop[c] = true end end
	unbind(iCommandPlaneModeVS)
	unbind(iCommandPlaneModeBore)
	unbind(iCommandPlaneModeHelmet)
	unbind(iCommandPlaneModeGrid)
	unbind(iCommandPlaneRadarChangeMode)
	unbind(iCommandPlaneChangeRadarPRF)
	unbind(iCommandSelecterUp)
	unbind(iCommandSelecterDown)
	unbind(iCommandSelecterLeft)
	unbind(iCommandSelecterRight)
	unbind(iCommandDecreaseRadarScanArea)
	unbind(iCommandIncreaseRadarScanArea)
	unbind(iCommandPlaneHook)
	unbind(iCommandPlaneJettisonFuelTanks)
	unbind(iCommandChangeGunRateOfFire)
	unbind(iCommandPlaneWingtipSmokeOnOff)
	unbind(iCommandPlaneFire)          -- replaced by 10903 / 10904 (bay door interlock)
	unbind(iCommandPlanePickleOn)
	-- names that match the cockpit labels
	local rename = {}
	local function label(cmd, text) if cmd then rename[cmd] = text end end
	label(iCommandPlaneModeNAV,          _('VI - Navigation Modes'))
	label(iCommandPlaneModeFI0,          _('ADI - Longitudinal Missile Aiming Mode'))
	label(iCommandPlaneModeGround,       _('A/G - Air-To-Ground Mode'))
	label(iCommandPlaneLaserRangerOnOff, _('MASTER ARM - Laser Ranger On/Off'))
	label(iCommandPlaneEOSOnOff,         _('PODS Switch - ELINT Pod On/Off'))
	label(iCommandPlaneLightsOnOff,      _('NAV LTS Switch - Navigation Lights On/Off'))
	label(iCommandPlaneHeadLightOnOff,   _('LDG/TAXI LIGHT - Gear Light Off/Near/Far'))
	label(iCommandPlaneAirBrake,         _('Airbrake (tail fins) On/Off'))
	for i = #res.keyCommands, 1, -1 do
		local c = res.keyCommands[i]
		if c and ((c.down and drop[c.down]) or (c.pressed and drop[c.pressed])) then
			table.remove(res.keyCommands, i)
		elseif c and c.down and rename[c.down] then
			c.name = rename[c.down]
		end
	end
end
return res
