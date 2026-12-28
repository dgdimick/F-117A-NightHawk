dofile(LockOn_Options.script_path.."f117_alias.lua") -- F-117A -> F-15C
dofile(LockOn_Options.script_path.."clickable_defs.lua")
dofile(LockOn_Options.script_path.."command_defs.lua")
dofile(LockOn_Options.script_path.."devices.lua")
local gettext = require("i_18n")
_ = gettext.translate
local  aircraft = get_aircraft_type()
show_element_boxes = true --connector debug




elements = {}

if aircraft~="F-15C"                       then
elements["PNT_COM"]                 = default_button("Communication menu",                                  devices.CLICKABLE,  device_commands.CLIC_COM           )
elements["PNT_COM_R"]               = default_axis_limited("Receive Mode",                                  devices.CLICKABLE,  device_commands.CLIC_COM_R,nil, 0, 1,true,true)
elements["PNT_TGT_L"]               = default_button("Target Designator Left",                              devices.CLICKABLE,  device_commands.CLIC_TGT_L         )
elements["PNT_TGT_R"]               = default_button("Target Designator Right",                             devices.CLICKABLE,  device_commands.CLIC_TGT_R         )
elements["PNT_TGT_U"]               = default_button("Target Designator Up",                                devices.CLICKABLE,  device_commands.CLIC_TGT_U         )
elements["PNT_TGT_D"]               = default_button("Target Designator Down",                              devices.CLICKABLE,  device_commands.CLIC_TGT_D         )
elements["PNT_TRIM_L"]              = default_button("Trim: Left Wing Down",                                devices.CLICKABLE,  device_commands.CLIC_TRIM_L        )
elements["PNT_TRIM_R"]              = default_button("Trim: Right Wing Down",                               devices.CLICKABLE,  device_commands.CLIC_TRIM_R        )
elements["PNT_TRIM_U"]              = default_button("Trim: Nose Down",                                     devices.CLICKABLE,  device_commands.CLIC_TRIM_U        )
elements["PNT_TRIM_D"]              = default_button("Trim: Nose Up",                                       devices.CLICKABLE,  device_commands.CLIC_TRIM_D        )
elements["PNT_AUTO_BARO"]           = default_button("Autopilot - Altitude And Roll Hold",                  devices.CLICKABLE,  device_commands.CLIC_AUTO_BARO     )
elements["PNT_AUTO_RADAR"]          = default_button("Autopilot - Radar Altitude Hold",                     devices.CLICKABLE,  device_commands.CLIC_AUTO_RADAR    )
elements["PNT_AUTO_LEVEL"]          = default_button("Autopilot - Transition To Level Flight Control",      devices.CLICKABLE,  device_commands.CLIC_AUTO_LEVEL    )
elements["PNT_AUTO_NAV"]            = default_button("Autopilot - Route following",                         devices.CLICKABLE,  device_commands.CLIC_AUTO_ROUTE    )
elements["PNT_POWER"]               = default_button("Electric Power Switch",                               devices.CLICKABLE,  device_commands.CLIC_POWER         )
elements["PNT_JAM"]                 = default_button("ECM",                                                 devices.CLICKABLE,  device_commands.CLIC_JAM           )
elements["PNT_ENG_L"]               = default_button("Engine Left Start",                                   devices.CLICKABLE,  device_commands.CLIC_ENG_L_START   )
elements["PNT_ENG_R"]               = default_button("Engine Right Start",                                  devices.CLICKABLE,  device_commands.CLIC_ENG_R_START   )
elements["PNT_ENG_LO"]              = default_button("Engine Left Stop",                                    devices.CLICKABLE,  device_commands.CLIC_ENG_L_STOP    )
elements["PNT_ENG_RO"]              = default_button("Engine Right Stop",                                   devices.CLICKABLE,  device_commands.CLIC_ENG_R_STOP    )
elements["PNT_HUD_FILTER"]          = default_button("HUD Color Filter On/Off",                             devices.CLICKABLE,  device_commands.CLIC_HUD_FILTER    )
elements["PNT_HUD_BRT"]             = default_axis_limited("HUD Brightness Up/Down",                        devices.CLICKABLE,  device_commands.CLIC_HUD_BRT,nil, 0, 1,true,true)
elements["PNT_GEAR"]                = default_button("Landing Gear Up/Down",                                devices.CLICKABLE,  device_commands.CLIC_GEAR          )  
elements["PNT_GEAR"].updatable = true
elements["PNT_CANOPY"]              = default_button("Canopy Open/Close",                                   devices.CLICKABLE,  device_commands.CLIC_CANOPY        )  
elements["PNT_NAVLIGHT"]            = default_button("Navigation lights",                                   devices.CLICKABLE,  device_commands.CLIC_NAVLIGHTS     )  
elements["PNT_JETTINSON"]           = default_button("Weapons Jettison",                                    devices.CLICKABLE,  device_commands.CLIC_JETTINSON     )  
elements["PNT_JETTINSON_EMER"]      = default_button("Emergency Jettison",                                  devices.CLICKABLE,  device_commands.CLIC_JETTINSON_EMER)  
elements["PNT_HUD_COL"]             = default_button("HUD Color",                                           devices.CLICKABLE,  device_commands.CLIC_HUD_COLOR     )
elements["PNT_EMERGENCY_BRAKE"]     = default_button("Emergency Brake",                                     devices.CLICKABLE,  device_commands.CLIC_EMER_BRAKE    )     
elements["PNT_NOSE_WHEEL"]          = default_button("Nose Wheel Steering",                                 devices.CLICKABLE,  device_commands.CLIC_NOSE_WHEEL    )     
elements["PNT_EJECT"]               = default_button("Eject (3 times)",                                     devices.CLICKABLE,  device_commands.CLIC_EJECT         )  
elements["PNT_RWR_MODE"]            = default_button("RWR/SPO Mode Select",                                 devices.CLICKABLE,  device_commands.CLIC_RWR_MODE      )  
elements["PNT_RWR_SOUND"]           = default_axis_limited("RWR/SPO Sound Signals Volume Up/Down",			devices.CLICKABLE,  device_commands.CLIC_RWR_SOUND,nil, 0, 1,true,true)
elements["PNT_WARNING_RST"]         = default_button("Audible Warning Reset",			                    devices.CLICKABLE,  device_commands.CLIC_WARNING_RST   )  
elements["PNT_CLOCK_F"]             = default_button("Flight Clock Start/Stop/Reset",		                devices.CLICKABLE,  device_commands.CLIC_CLOCK_F       )  
elements["PNT_CLOCK_E"]             = default_button("Elapsed Time Clock Start/Stop/Reset",		            devices.CLICKABLE,  device_commands.CLIC_CLOCK_E       )  
elements["PNT_ALTIMETER"]           = default_axis_limited("Altimeter Pressure Increase/Decrease",		    devices.CLICKABLE,  device_commands.CLIC_ALTIMETER,nil, 0, 1,true,true)
elements["PNT_WAYPOINT"]            = default_axis_limited("Next/Previous Waypoint, Airfield",              devices.CLICKABLE,  device_commands.CLIC_WAYPOINT      )  
elements["PNT_LA"]                  = default_button("Launch Permission Override",                          devices.CLICKABLE,  device_commands.CLIC_LA            )
end

if  aircraft=="Su-25T" then
elements["PNT_AUTO_ALT"]            = default_button("Autopilot - Attitude Hold",                           devices.CLICKABLE,  device_commands.CLIC_AUTO_ALT      )
elements["PNT_FLAPS_MULTI"]         = default_button("Flaps Up/Down",                                       devices.CLICKABLE,  device_commands.CLIC_FLAPS_MULTI   )
elements["PNT_FLAPS_MULTI_BIS"]     = default_button("Flaps Up/Down",                                       devices.CLICKABLE,  device_commands.CLIC_FLAPS_MULTI   )
elements["PNT_FLAPS_LAND"]          = default_button("Flaps Landing Position",                              devices.CLICKABLE,  device_commands.CLIC_FLAPS_LAND    )
elements["PNT_JETTINSON_TANK"]      = default_button("Fuel Tanks Jettison",                                 devices.CLICKABLE,  device_commands.CLIC_JETTINSON_TANK)
elements["PNT_JAM_IR"]              = default_button("IR Jamming",                                          devices.CLICKABLE,  device_commands.CLIC_JAM_IR        )
elements["PNT_RIPPLE_INT"]          = default_axis_limited("Ripple Interval Increase/Decrease",             devices.CLICKABLE,  device_commands.CLIC_RIPPLE_INT    )
elements["PNT_RIPPLE_QT"]           = default_button("Ripple Quantity Select/SPPU select",                  devices.CLICKABLE,  device_commands.CLIC_RIPPLE_QT     )
elements["PNT_CUT_BURST"]           = default_button("Cut Of Burst select",                                 devices.CLICKABLE,  device_commands.CLIC_CUTBURST      )
elements["PNT_CHUTE_DEP"]           = default_button("Parachute Deployment",                                devices.CLICKABLE,  device_commands.CLIC_CHUTE_DEP     )  
elements["PNT_CHUTE_REL"]           = default_button("Parachute Release",                                   devices.CLICKABLE,  device_commands.CLIC_CHUTE_REL     )
elements["PNT_AIRBRAKE"]            = default_button("Speed Brake (left throttle)",                                            devices.CLICKABLE,  device_commands.CLIC_AIRBRAKE      )
elements["PNT_CTM_ONCE"]            = default_button("Countermeasures Release",                             devices.CLICKABLE,  device_commands.CLIC_CTM_ONCE      )
elements["PNT_UNLOCK"]              = default_button("Target Unlock",                                       devices.CLICKABLE,  device_commands.CLIC_LOCK_REL      )
elements["PNT_LOCK"]                = default_button("Target Lock",                                         devices.CLICKABLE,  device_commands.CLIC_LOCK          )
elements["PNT_MODE_STICK"]          = default_button("Quick A-A to A-G Switch",                             devices.CLICKABLE,  device_commands.CLIC_MODE_QUICK    )
elements["PNT_AUTO_LEVEL_STICK"]    = default_button("Autopilot - Transition To Level Flight Control",      devices.CLICKABLE,  device_commands.CLIC_AUTO_LEVEL    )
elements["PNT_AUTO_RESET_STICK"]    = default_button("Autopilot Reset",                                     devices.CLICKABLE,  device_commands.CLIC_AUTO_STOP     )
elements["PNT_MIRROR_L"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_R"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_LANDING_LIGHTS"]      = default_button("Gear Light Near/Far/Off",                             devices.CLICKABLE,  device_commands.CLIC_LANDING_LIGHTS)
elements["PNT_LASER"]               = default_button("Laser Ranger On/Off",                                 devices.CLICKABLE,  device_commands.CLIC_LASER        )
elements["PNT_TV"]                  = default_button("LLTV On/Off",                                         devices.CLICKABLE,  device_commands.CLIC_TV            )
elements["PNT_TV_NIGHT"]            = default_button("LLTV Night Vision On/Off",                            devices.CLICKABLE,  device_commands.CLIC_TV_NIGHT      )
elements["PNT_RADAR"]               = default_button("ELINT Pod On/Off",                                    devices.CLICKABLE,  device_commands.CLIC_RADAR_ON_OFF  )
elements["PNT_NAVPROGRAM"]          = default_button("Navigation Modes",                                    devices.CLICKABLE,  device_commands.CLIC_NAVMODES      )  
elements["PNT_ZOOM"]                = default_axis_limited("Display Zoom In/Out",                           devices.CLICKABLE,  device_commands.CLIC_ZOOM,nil, 0, 1,true,true)
elements["PNT_MODE"]                = default_axis_limited("Master Modes Select",                           devices.CLICKABLE,  device_commands.CLIC_MODE)
elements["PNT_GEAR"]                = default_button("Landing Gear Up/Down",                                devices.CLICKABLE,  device_commands.CLIC_GEAR          )  
elements["PNT_GEAR"].updatable = true
elements["PNT_CANOPY"]              = default_button("Canopy Open/Close",                                   devices.CLICKABLE,  device_commands.CLIC_CANOPY        )  


end

if  aircraft=="MiG-29A"or aircraft=="MiG-29G"or aircraft=="MiG-29S" then
elements["PNT_JETTINSON_TANK"]      = default_button("Fuel Tanks Jettison",                                 devices.CLICKABLE,  device_commands.CLIC_JETTINSON_TANK)
elements["PNT_FLAPS_MULTI"]         = default_button("Flaps Up/Down",                                       devices.CLICKABLE,  device_commands.CLIC_FLAPS_MULTI   )
elements["PNT_JETTINSON_EMER_BIS"]  = default_button("Emergency Jettison",                                  devices.CLICKABLE,  device_commands.CLIC_JETTINSON_EMER)  
elements["PNT_SCAN_RDR"]            = default_button("Radar On/Off",                                        devices.CLICKABLE,  device_commands.CLIC_RADAR_ON_OFF  )  
elements["PNT_RADAR_FREQ"]          = default_axis_limited("Radar Pulse Repeat Frequency Select",           devices.CLICKABLE,  device_commands.CLIC_RADAR_FREQ    )  
elements["PNT_SCAN_EOS"]            = default_button("Electro-Optical System On/Off",                       devices.CLICKABLE,  Keys.iCommandPlaneEOSOnOff)
elements["PNT_RADAR_MODE"]          = default_button("Radar RWS/TWS Mode Select",                           devices.CLICKABLE,  Keys.iCommandPlaneRadarChangeMode  )
elements["PNT_RADAR_MODE"].stop_action        = nil
elements["PNT_CTM_CHAFF"]           = default_button("Countermeasures Chaff Dispense",                      devices.CLICKABLE,  device_commands.CLIC_CTM_CHAFF     )
elements["PNT_CTM_FLARE"]           = default_button("Countermeasures Flares Dispense",                     devices.CLICKABLE,  device_commands.CLIC_CTM_FLARE     )
elements["PNT_AUTO_DAMPER"]         = default_button("Autopilot - Damper",                                  devices.CLICKABLE,  device_commands.CLIC_AUTO_DAMPER   )
elements["PNT_AUTO_ATT_HOLD"]       = default_button("Autopilot - Attitude Hold",                           devices.CLICKABLE,  device_commands.CLIC_AUTO_ALT      )
elements["PNT_AUTO_ALT_HOLD"]       = default_button("Autopilot - Transition To Level Flight Control",      devices.CLICKABLE,  device_commands.CLIC_AUTO_LEVEL    )
elements["PNT_AUTO_GCA"]            = default_button("Autopilot - Ground Collision Avoidance",              devices.CLICKABLE,  device_commands.CLIC_AUTO_GCA      )
--elements["PNT_AUTO_PATH"]           = default_button("Autopilot - Path Control",                            devices.CLICKABLE,  device_commands.CLIC_AUTO_PATH     )  --To Test
--elements["PNT_AUTO_REAP"]           = default_button("Autopilot - Reapproach",                              devices.CLICKABLE,  device_commands.CLIC_AUTO_REAP     )  --To Test
elements["PNT_AIRBRAKE"]            = default_button("Speed Brake (left throttle)",                                            devices.CLICKABLE,  device_commands.CLIC_AIRBRAKE      )
elements["PNT_CTM_ONCE"]            = default_button("Countermeasures Release",                             devices.CLICKABLE,  device_commands.CLIC_CTM_ONCE      )
elements["PNT_UNLOCK"]              = default_button("Target Unlock",                                       devices.CLICKABLE,  device_commands.CLIC_LOCK_REL      )
elements["PNT_LOCK"]                = default_button("Target Lock",                                         devices.CLICKABLE,  device_commands.CLIC_LOCK          )
elements["PNT_UNLOCK_STICK"]        = default_button("Target Lock",                                         devices.CLICKABLE,  device_commands.CLIC_LOCK_REL      )
elements["PNT_AUTO_LEVEL_STICK"]    = default_button("Autopilot - Transition To Level Flight Control",      devices.CLICKABLE,  device_commands.CLIC_AUTO_LEVEL    )
elements["PNT_AUTO_RESET_STICK"]    = default_button("Autopilot Reset",                                     devices.CLICKABLE,  device_commands.CLIC_AUTO_STOP     )
elements["PNT_MIRROR_U"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_L"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_R"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_CHUTE_DEP"]           = default_button("Parachute Deployment",                                devices.CLICKABLE,  device_commands.CLIC_CHUTE_DEP     )  
elements["PNT_CHUTE_REL"]           = default_button("Parachute Release",                                   devices.CLICKABLE,  device_commands.CLIC_CHUTE_REL     )  
elements["PNT_CHUTE_REL_BIS"]       = default_button("Parachute Release",                                   devices.CLICKABLE,  device_commands.CLIC_CHUTE_REL     )  
elements["PNT_DSP_ZOOMIN"]          = default_button("Display Zoom In",			                            devices.CLICKABLE,  device_commands.CLIC_DSP_ZOOMIN    )  
elements["PNT_DSP_ZOOMOUT"]         = default_button("Display Zoom Out",		                            devices.CLICKABLE,  device_commands.CLIC_DSP_ZOOMOUT   )  
elements["PNT_LIGHT"]               = default_button("Illumination Cockpit",                                devices.CLICKABLE,  device_commands.CLIC_COCKPITLIGHT  )  
elements["PNT_CTM"]                 = default_button("Countermeasures Continuously Dispense",               devices.CLICKABLE,  device_commands.CLIC_CTM           )
elements["PNT_NAVPROGRAM"]          = default_axis_limited("Navigation Modes",                              devices.CLICKABLE,  device_commands.CLIC_NAVMODES      )  
elements["PNT_MODE"]                = default_axis_limited("Master Modes Select",                           devices.CLICKABLE,  device_commands.CLIC_MODE          )
elements["PNT_LANDING_LIGHTS"]      = default_button("Gear Light Near/Far/Off",                             devices.CLICKABLE,  device_commands.CLIC_LANDING_LIGHTS)
elements["PNT_SCAN_EL"]             = default_axis_limited("Scan Zone Up/Down",                             devices.CLICKABLE,  device_commands.CLIC_SCAN_EL,0,0,100/15,false, false, {-1,1})
elements["PNT_SCAN_EL"].cycle = false
elements["PNT_GEAR"]                = default_button("Landing Gear Up/Down",                                devices.CLICKABLE,  device_commands.CLIC_GEAR          )  
elements["PNT_GEAR"].updatable = true
elements["PNT_CANOPY"]              = default_button("Canopy Open/Close",                                   devices.CLICKABLE,  device_commands.CLIC_CANOPY        )  

end
    

if  aircraft=="Su-33" or aircraft=="Su-27"or aircraft=="J-11A"   then
elements["PNT_AUTO_RESET"]          = default_button("Autopilot Reset",                                     devices.CLICKABLE,  device_commands.CLIC_AUTO_STOP     )
elements["PNT_FUEL_DUMP"]           = default_2_position_tumb("Fuel Dump",                                  devices.CLICKABLE,  device_commands.CLIC_FUEL_DUMP_ON  )
elements["PNT_FLAPS_UP"]            = default_button("Flaps Up",                                            devices.CLICKABLE,  device_commands.CLIC_FLAPS_UP      )
elements["PNT_FLAPS_DOWN"]          = default_button("Flaps Landing Position",                              devices.CLICKABLE,  device_commands.CLIC_FLAPS_DOWN    )
elements["PNT_SCAN_RDR"]            = default_button("Radar On/Off",                                        devices.CLICKABLE,  device_commands.CLIC_RADAR_ON_OFF  )
elements["PNT_SCAN_EOS"]            = default_button("Electro-Optical System On/Off",                       devices.CLICKABLE,  Keys.iCommandPlaneEOSOnOff,nil, 0, 1,true,true)
elements["PNT_SCAN_EOS"].stop_action        = nil
elements["PNT_RADAR_MODE"]          = default_button("Radar RWS/TWS Mode Select",                           devices.CLICKABLE,  Keys.iCommandPlaneRadarChangeMode    )
elements["PNT_RADAR_MODE"].stop_action        = nil
elements["PNT_RADAR_MODE_2"]        = default_button("Radar RWS/TWS Mode Select",                           devices.CLICKABLE,  Keys.iCommandPlaneRadarChangeMode    )
elements["PNT_RADAR_MODE_2"].stop_action      = nil
elements["PNT_RADAR_FREQ"]          = default_button("Radar Pulse Repeat Frequency Select",                 devices.CLICKABLE,  device_commands.CLIC_RADAR_FREQ    )  
elements["PNT_DIRECT_CONTROL"]      = default_button("ASC Direct Control (Cobra)",                          devices.CLICKABLE,  device_commands.CLIC_ASC_DC        )
elements["PNT_AIRBRAKE"]            = default_button("Speed Brake (left throttle)",                                            devices.CLICKABLE,  device_commands.CLIC_AIRBRAKE      )
elements["PNT_CTM_ONCE"]            = default_button("Countermeasures Release",                             devices.CLICKABLE,  device_commands.CLIC_CTM_ONCE      )
elements["PNT_UNLOCK"]              = default_button("Target Unlock",                                       devices.CLICKABLE,  device_commands.CLIC_LOCK_REL      )
elements["PNT_STATION"]             = default_button("Weapon Change",                                       devices.CLICKABLE,  device_commands.CLIC_STATION       )
elements["PNT_AUTO_LEVEL_STICK"]    = default_button("Autopilot - Transition To Level Flight Control",      devices.CLICKABLE,  device_commands.CLIC_AUTO_LEVEL    )
elements["PNT_AUTO_RESET_STICK"]    = default_button("Autopilot Reset",                                     devices.CLICKABLE,  device_commands.CLIC_AUTO_STOP     )
elements["PNT_MIRROR_U"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_L"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_R"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_RWR_SOUND_BIS"]       = default_axis_limited("RWR/SPO Sound Signals Volume Up/Down",			devices.CLICKABLE,  device_commands.CLIC_RWR_SOUND,nil, 0, 1,true,true)
elements["PNT_DSP_ZOOMIN"]          = default_button("Display Zoom In",			                            devices.CLICKABLE,  device_commands.CLIC_DSP_ZOOMIN    )  
elements["PNT_DSP_ZOOMOUT"]         = default_button("Display Zoom Out",		                            devices.CLICKABLE,  device_commands.CLIC_DSP_ZOOMOUT   )  
elements["PNT_HUD_REP"]             = default_button("HDD, HUD Repeater Mode On/Off",                       devices.CLICKABLE,  device_commands.CLIC_HUD_REPEATER  )
elements["PNT_ENG_INLET"]           = default_button("Engine Inlet Grids Auto/Off",                         devices.CLICKABLE,  device_commands.CLIC_ENG_INLET     )  
elements["PNT_SCAN_L"]              = default_button("Scan Zone Left",                                      devices.CLICKABLE,  device_commands.CLIC_SCAN_L        )
elements["PNT_SCAN_R"]              = default_button("Scan Zone Right",                                     devices.CLICKABLE,  device_commands.CLIC_SCAN_R        )
elements["PNT_SCAN_EL"]             = default_axis_limited("Scan Zone Up/Down",                             devices.CLICKABLE,  device_commands.CLIC_SCAN_EL,0,0,100/15,false, false, {-1,1})
elements["PNT_SCAN_EL"].cycle = false
elements["PNT_SCAN_C"]              = default_button("Scan Zone Center",                                    devices.CLICKABLE,  device_commands.CLIC_SCAN_C        )
elements["PNT_LIGHT"]               = default_button("Illumination Cockpit",                                devices.CLICKABLE,  device_commands.CLIC_COCKPITLIGHT  )  
elements["PNT_CTM"]                 = default_button("Countermeasures Continuously Dispense",               devices.CLICKABLE,  device_commands.CLIC_CTM           )
elements["PNT_LANDING_LIGHTS"]      = default_button("Gear Light Near/Far/Off",                             devices.CLICKABLE,  device_commands.CLIC_LANDING_LIGHTS)
elements["PNT_NAVPROGRAM"]          = default_axis_limited("Navigation Modes",                              devices.CLICKABLE,  device_commands.CLIC_NAVMODES      )  
elements["PNT_MODE"]                = default_axis_limited("Master Modes Select",                           devices.CLICKABLE,  device_commands.CLIC_MODE)
elements["PNT_GEAR"]                = default_button("Landing Gear Up/Down",                                devices.CLICKABLE,  device_commands.CLIC_GEAR          )  
elements["PNT_GEAR"].updatable = true
elements["PNT_CANOPY"]              = default_button("Canopy Open/Close",                                   devices.CLICKABLE,  device_commands.CLIC_CANOPY        )  

                                                                                                                              




end
if  aircraft=="Su-27"or aircraft=="J-11A"   then
elements["PNT_CHUTE_DEP"]           = default_button("Parachute Deployment",                                devices.CLICKABLE,  device_commands.CLIC_CHUTE_DEP    )  
elements["PNT_CHUTE_REL"]           = default_button("Parachute Release",                                   devices.CLICKABLE,  device_commands.CLIC_CHUTE_REL    )  
elements["PNT_AA_MODES_STICK"]      = default_button("AA Modes Select",                                     devices.CLICKABLE,  device_commands.CLIC_MODE_AA       )



end
--[Su-33] Specifics
if  aircraft=="Su-33"                       then
elements["PNT_AUTO_GCA"]            = default_button("Autopilot - Ground Collision Avoidance",              devices.CLICKABLE,  device_commands.CLIC_AUTO_GCA      )                                                                                                                                  
elements["PNT_AUTO_THRUST"]         = default_button("Autothrust",                                          devices.CLICKABLE,  device_commands.CLIC_AUTOTHRUST    )                                                                                                                                  
elements["PNT_AUTO_THRUSTI"]        = default_button("Autothrust - Increase Velocity",                      devices.CLICKABLE,  device_commands.CLIC_AUTOTHRUST_I  )                                                                                                                                  
elements["PNT_AUTO_THRUSTD"]        = default_button("Autothrust - Decrease Velocity",                      devices.CLICKABLE,  device_commands.CLIC_AUTOTHRUST_D  )                                                                                                                                  
elements["PNT_ASC_REFUELING"]       = default_button("ASC Refueling Mode",                                  devices.CLICKABLE,  device_commands.CLIC_ASC_REFUEL    )  
elements["PNT_FUEL_PROBE"]          = default_button("Refueling Boom",                                      devices.CLICKABLE,  device_commands.CLIC_RBOOM         )  
elements["PNT_REFUELING_LIGHTS"]    = default_button("Aerial Refueling Lights",                             devices.CLICKABLE,  device_commands.CLIC_RLIGHTS       ) 
elements["PNT_TAIL_HOOK"]           = default_button("Tail Hook",                                           devices.CLICKABLE,  device_commands.CLIC_TAILHOOK      ) 
elements["PNT_TAIL_HOOK_EMER"]      = default_button("Emergency Tail Hook",                                 devices.CLICKABLE,  device_commands.CLIC_TAILHOOK      )
elements["PNT_WINGS_F"]             = default_button("Folding Wings",                                       devices.CLICKABLE,  device_commands.CLIC_WINGSF        )
elements["PNT_AA_MODES_STICK"]      = default_button("AA Modes Select",                                     devices.CLICKABLE,  device_commands.CLIC_MODE_AA       )

end
--[Su-25] Specifics
if  aircraft=="Su-25"                       then
elements["PNT_RIPPLE_INT"]          = default_axis_limited("Ripple Interval Increase/Decrease",             devices.CLICKABLE,  device_commands.CLIC_RIPPLE_INT    )
elements["PNT_RIPPLE_QT"]           = default_button("Ripple Quantity Select/SPPU select",                  devices.CLICKABLE,  device_commands.CLIC_RIPPLE_QT     )
elements["PNT_CUT_BURST"]           = default_button("Cut Of Burst select",                                 devices.CLICKABLE,  device_commands.CLIC_CUTBURST      )
elements["PNT_LANDING_LIGHTS"]      = default_button("Gear Light Near/Far/Off",                             devices.CLICKABLE,  device_commands.CLIC_LANDING_LIGHTS)
elements["PNT_JETTINSON_TANK"]      = default_button("Fuel Tanks Jettison",                                 devices.CLICKABLE,  device_commands.CLIC_JETTINSON_TANK)
elements["PNT_CHUTE"]               = default_button("Parachute Deployment/Release",                        devices.CLICKABLE,  device_commands.CLIC_CHUTE         )  
elements["PNT_CTM_CHAFF"]           = default_button("Countermeasures Chaff Dispense",                      devices.CLICKABLE,  device_commands.CLIC_CTM_CHAFF     )
elements["PNT_CTM_FLARE"]           = default_button("Countermeasures Flares Dispense",                     devices.CLICKABLE,  device_commands.CLIC_CTM_FLARE     )
elements["PNT_FLAPS_MULTI"]         = default_button("Flaps Up/Down",                                       devices.CLICKABLE,  device_commands.CLIC_FLAPS_MULTI   )
elements["PNT_FLAPS_LAND"]          = default_button("Flaps Landing Position",                              devices.CLICKABLE,  device_commands.CLIC_FLAPS_LAND    )
elements["PNT_ASP-17"]              = default_axis_limited("ASP-17 Glass Up/Down",                          devices.CLICKABLE,  device_commands.CLIC_ASP,nil, 0, 1,true,true)
elements["PNT_FLAPS_MULTI_BIS"]     = default_button("Flaps Up/Down",                                       devices.CLICKABLE,  device_commands.CLIC_FLAPS_MULTI   )
elements["PNT_AIRBRAKE"]            = default_button("Speed Brake (left throttle)",                                            devices.CLICKABLE,  device_commands.CLIC_AIRBRAKE      )
elements["PNT_NAVPROGRAM"]          = default_button("Navigation Modes",                                    devices.CLICKABLE,  device_commands.CLIC_NAVMODES      )  
elements["PNT_CTM_ONCE"]            = default_button("Countermeasures Dispense",                            devices.CLICKABLE,  device_commands.CLIC_CTM_ONCE      )
elements["PNT_CTM"]                 = default_button("Countermeasures Continuously Dispense",               devices.CLICKABLE,  device_commands.CLIC_CTM           )
elements["PNT_LASER"]               = default_button("Laser Ranger On/Off",                                 devices.CLICKABLE,  Keys.iCommandPlaneLaserRangerOnOff         )
elements["PNT_LASER"].stop_action        = nil
elements["PNT_LASER_FRONT"]         = default_button("Laser Ranger On/Off",                                 devices.CLICKABLE,  Keys.iCommandPlaneLaserRangerOnOff         )
elements["PNT_LASER_FRONT"].stop_action        = nil
elements["PNT_GRID"]                = default_button("Gunsight Reticle Switch",                             devices.CLICKABLE,  device_commands.CLIC_GRID          )
elements["PNT_MIRROR_L"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_R"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_TGT_C"]               = default_button("Target Designator To Center",                         devices.CLICKABLE,  device_commands.CLIC_TGT_C         )
elements["PNT_MODE_STICK"]          = default_button("Quick A-A to A-G Switch",                             devices.CLICKABLE,  device_commands.CLIC_MODE_QUICK    )
elements["PNT_TARGET_UD"]           = default_axis_limited("Target Designator Up/Down",                     devices.CLICKABLE,  device_commands.CLIC_TARGET_UD,0,0,100/15,false, false, {0,1})
elements["PNT_TARGET_UD"].cycle = false
elements["PNT_TARGET_LR"]           = default_axis_limited("Target Designator Left/Right",                  devices.CLICKABLE,  device_commands.CLIC_TARGET_LR,0,0,100/15,false, false, {0,1})
elements["PNT_TARGET_LR"].cycle = false
elements["PNT_MODE"]                = default_axis_limited("Master Modes Select",                           devices.CLICKABLE,  device_commands.CLIC_MODE)
elements["PNT_UNLOCK"]              = default_button("Target Unlock",                                       devices.CLICKABLE,  device_commands.CLIC_LOCK_REL      )
elements["PNT_LOCK"]                = default_button("Target Lock",                                         devices.CLICKABLE,  device_commands.CLIC_LOCK          )

end

if  aircraft=="A-10A"                       then
elements["PNT_FLAPS_MULTI"]         = default_button("Flaps Up/Down",                                       devices.CLICKABLE,  device_commands.CLIC_FLAPS_MULTI   )
elements["PNT_LANDING_LIGHTS"]      = default_button("Gear Light Near/Far/Off",                             devices.CLICKABLE,  device_commands.CLIC_LANDING_LIGHTS)
elements["PNT_MODE"]                = default_axis_limited("Master Modes Select",                           devices.CLICKABLE,  device_commands.CLIC_MODE)
elements["PNT_TRIM_L"]              = default_button("Trim: Left Wing Down",                                devices.CLICKABLE,  device_commands.CLIC_TRIM_L        )
elements["PNT_TRIM_R"]              = default_button("Trim: Right Wing Down",                               devices.CLICKABLE,  device_commands.CLIC_TRIM_R        )
elements["PNT_TRIM_U"]              = default_button("Trim: Nose Down",                                     devices.CLICKABLE,  device_commands.CLIC_TRIM_U        )
elements["PNT_TRIM_D"]              = default_button("Trim: Nose Up",                                       devices.CLICKABLE,  device_commands.CLIC_TRIM_D        )
elements["PNT_CTM_CHAFF"]           = default_button("Countermeasures Chaff Dispense",                      devices.CLICKABLE,  device_commands.CLIC_CTM_CHAFF     )
elements["PNT_CTM_FLARE"]           = default_button("Countermeasures Flares Dispense",                     devices.CLICKABLE,  device_commands.CLIC_CTM_FLARE     )
elements["PNT_CTM"]                 = default_button("Countermeasures Continuously Dispense",               devices.CLICKABLE,  device_commands.CLIC_CTM           )
elements["PNT_RIPPLE_INT"]          = default_axis_limited("Ripple Interval Increase/Decrease",             devices.CLICKABLE,  device_commands.CLIC_RIPPLE_INT    )
elements["PNT_RIPPLE_QT"]           = default_axis_limited("Ripple Quantity Increase",                      devices.CLICKABLE,  device_commands.CLIC_RIPPLE_QTA10  )
elements["PNT_NAVPROGRAM"]          = default_button("Navigation Modes",                                    devices.CLICKABLE,  device_commands.CLIC_NAVMODES      )
elements["PNT_MIRROR_U"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_L"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_MIRROR_R"]            = default_button("Toggle Mirrors",                                      devices.CLICKABLE,  device_commands.CLIC_MIRROR        )
elements["PNT_FUEL_PROBE"]          = default_button("Refueling Bay",                                       devices.CLICKABLE,  device_commands.CLIC_RBOOM         )  
elements["PNT_BRAKE"]               = default_button_tumb("Emergency Brakes\n(Left Click):Engage\n(Right Click):Disengage",devices.CLICKABLE,  device_commands.CLIC_EMERGENCY_BRAKES_ON,device_commands.CLIC_EMERGENCY_BRAKES_OFF)
elements["PNT_BRAKE"].stop_action   = nil
elements["PNT_PRS_SGL"]             = default_axis_limited("PRS/SGL Release Submodes Cycle",                devices.CLICKABLE,  device_commands.CLIC_PRS_SGL       )
elements["PNT_CYCL01"]              = default_button("Weapon Change",                                       devices.CLICKABLE,  device_commands.CLIC_STATION       ) 
elements["PNT_CYCL02"]              = default_button("Weapon Change",                                       devices.CLICKABLE,  device_commands.CLIC_STATION       ) 
elements["PNT_STATION"]             = default_button("Weapon Change",                                       devices.CLICKABLE,  device_commands.CLIC_STATION       )
elements["PNT_LOCK_STICK"]          = default_button("Target Lock",                                         devices.CLICKABLE,  device_commands.CLIC_LOCK          )
elements["PNT_AIRBRAKE"]            = default_button("Speed Brake (left throttle)",                                            devices.CLICKABLE,  device_commands.CLIC_AIRBRAKE      )
end

if  aircraft=="F-15C"                       then
-- F-117A: ejection removed - ejecting crashes DCS with this mod (known issue)
--elements["PNT_EJECT_BIS"]           = default_button("Eject (3 times)",                                     devices.CLICKABLE,  device_commands.CLIC_EJECT         )
--elements["PNT_EJECT"]               = default_button("Eject (3 times)",                                     devices.CLICKABLE,  device_commands.CLIC_EJECT         )
-- F-117A: no chaff / flares on the stock F-117A, so no countermeasure click spot
--elements["PNT_CTM_F15"]             = default_button("Countermeasures Release",                             devices.CLICKABLE,  device_commands.CLIC_CTM_F15      )
-- F-117A: ECM removed (click spots PNT_JAM / PNT_JAM_BIS stay in the overlay model, unbound)
elements["PNT_AIRBRAKE"]            = default_button("Speed Brake (left throttle)",                                            devices.CLICKABLE,  device_commands.CLIC_AIRBRAKE      )
-- F-117A: flaps on the "FLAPS UP / ON" placard beside the left throttle instead of
--elements["PNT_FLAPS_MULTI_BIS"]     = default_button("Flaps Up/Down",                                       devices.CLICKABLE,  device_commands.CLIC_FLAPS_MULTI   )
-- left click = DOWN ("Flaps Landing Position" keybind), right click = UP ("Flaps Up" keybind) (swapped 2026-11-25, user)
elements["PNT_FLAPS_PLACARD"] = {
	class               = {class_type.BTN, class_type.BTN},
	hint                = "FLIGHT CONTROLS - Flaps DOWN, landing (left click) / UP (right click)",
	device              = devices.CLICKABLE,
	action              = {device_commands.CLIC_FLAPS_LAND, device_commands.CLIC_FLAPS_UP},
	arg                 = {},
	arg_value           = {1, 1},
	arg_lim             = {{0, 1}, {0, 1}},
	use_release_message = {false, false},
	updatable           = true,
	relative            = true,
}
elements["PNT_STATION"]             = default_button("Weapon Change (left throttle)",                        devices.CLICKABLE,  device_commands.CLIC_STATION       )
elements["PNT_STICK_LOCK"]          = default_button("Target Lock",                                         devices.CLICKABLE,  device_commands.CLIC_LOCK          )
elements["PNT_STICK_UNLOCK"]        = default_button("Radar - Return To Search/NDTWS",                      devices.CLICKABLE,  device_commands.CLIC_LOCK_REL      )
elements["PNT_STICK_STATION"]       = default_button("Weapon Change",                                       devices.CLICKABLE,  device_commands.CLIC_STATION       )
elements["PNT_STICK_SHOOT"]         = default_button("Weapon Release",                                      devices.CLICKABLE,  device_commands.CLIC_FIRE          )

elements["PNT_TGT_L"]               = default_button("Target Designator Left",                              devices.CLICKABLE,  device_commands.CLIC_TGT_L         )
elements["PNT_TGT_R"]               = default_button("Target Designator Right",                             devices.CLICKABLE,  device_commands.CLIC_TGT_R         )
elements["PNT_TGT_U"]               = default_button("STarget Designator Up",                                devices.CLICKABLE,  device_commands.CLIC_TGT_U         )
elements["PNT_TGT_D"]               = default_button("Target Designator Down",                              devices.CLICKABLE,  device_commands.CLIC_TGT_D         )
elements["PNT_TRIM_L"]              = default_button("Trim: Left Wing Down",                                devices.CLICKABLE,  device_commands.CLIC_TRIM_L        )
elements["PNT_TRIM_R"]              = default_button("Trim: Right Wing Down",                               devices.CLICKABLE,  device_commands.CLIC_TRIM_R        )
elements["PNT_TRIM_U"]              = default_button("Trim: Nose Down",                                     devices.CLICKABLE,  device_commands.CLIC_TRIM_U        )
elements["PNT_TRIM_D"]              = default_button("Trim: Nose Up",                                       devices.CLICKABLE,  device_commands.CLIC_TRIM_D        )
elements["PNT_CANOPY"]              = default_button("Canopy Open/Close",                                   devices.CLICKABLE,  device_commands.CLIC_CANOPY        )  
elements["PNT_CAS_YAW"]             = default_button("TRIM panel YAW switch (Trim Rudder)",                                             devices.CLICKABLE,  Keys.iCommandHelicopter_PPR_button_H_up       )
elements["PNT_CAS_YAW"].stop_action        = nil
elements["PNT_CAS_ROLL"]            = default_button("TRIM panel BACK UP switch (Trim Reset)",                                            devices.CLICKABLE,  Keys.iCommandHelicopter_PPR_button_K_up       )
elements["PNT_CAS_ROLL"].stop_action        = nil
elements["PNT_CAS_PITCH"]           = default_button("TRIM knob (no function)",                                           devices.CLICKABLE,  Keys.iCommandHelicopter_PPR_button_T_up       )
elements["PNT_CAS_PITCH"].stop_action        = nil
-- F-117A: these toggle the mod's autopilot (10952 = ALT HOLD switch, 10951 = ATT HOLD switch);
-- the switches move with the autopilot state (Cockpit/Scripts/AUTOPILOT/autopilot.lua)
-- (ALT HOLD is the ALT push button on the mode-select panel now: PNT_MP_B0 below)
elements["PNT_CAS_ATT-HOLD"]        = default_button("A/P ROLL - Autopilot Attitude Hold On/Off",                    devices.CLICKABLE,  10951         )
elements["PNT_CAS_ATT-HOLD"].stop_action        = nil
-- F-117A: landing gear handle (click spot PNT_GEAR added to Shapes/F-117A-CLICKABLE.edm)
elements["PNT_GEAR"]                = default_button("Landing Gear Up/Down",                                devices.CLICKABLE,  device_commands.CLIC_GEAR          )
-- F-117A: UHF radio panel (click spots PNT_UHF_* in Shapes/F-117A-CLICKABLE.edm).
-- Left click = down / back, right click = up / next. The commands go to the
-- mod's radio (Cockpit/Scripts/RADIO/radio.lua) through SYSTEMS/clickable.lua.
local function uhf_knob(hint, cmd_down, cmd_up)
	return {
		class               = {class_type.BTN, class_type.BTN},
		hint                = hint,
		device              = devices.CLICKABLE,
		action              = {cmd_down, cmd_up},
		arg                 = {},
		arg_value           = {1, 1},
		arg_lim             = {{0, 1}, {0, 1}},
		use_release_message = {false, false},
		updatable           = true,
		relative            = true,
	}
end
-- F-117A: HUD SYMBOL brightness knob before -> Cockpit/Scripts/SYSTEM/ext_sys.lua (10980 down, 10981 up), which also turns the knob
-- Rotary knobs: mouse wheel (or click-and-drag) turns them. They send 10990 / 10991 with a
-- +/- value; SYSTEMS/clickable.lua turns that into 10981/10980 (brightness up/down) and
-- 10989 (next HUD colour) for ext_sys.lua.
-- Same wheel setup own HUD brightness wheel (line 37): no arg, no limits,
-- relative, so every wheel notch arrives as a signed value.
-- Left click = turn left, right click = turn right (these always work), mouse wheel = turn.
local function rotary_knob(hint, cmd_left, cmd_right, cmd_wheel)
	return {
		class               = {class_type.BTN, class_type.BTN, class_type.LEV},
		hint                = hint,
		device              = devices.CLICKABLE,
		action              = {cmd_left, cmd_right, cmd_wheel},
		arg                 = {},
		arg_value           = {1, 1, 0},
		arg_lim             = {{0, 1}, {0, 1}},
		gain                = {1, 1, 1},
		relative            = {false, false, true},
		use_release_message = {false, false, false},
		updatable           = true,
		use_OBB             = false,
		cycle               = true,
	}
end
elements["PNT_FUEL_BINGO"] = rotary_knob("Bingo fuel - 500 lb steps (left click / wheel down decreases, right click / wheel up increases)", 11498, 11499, device_commands.CLIC_BINGO)
elements["PNT_HUD_BRT"]     = rotary_knob("RTCL/SYM - F-117 HUD Brightness (left click / wheel down = dimmer, right click / wheel up = brighter)", 10980, 10981, 10990)

elements["PNT_HUD_BRT_BIS"] = rotary_knob("HUD SYM - OFF / NIGHT / DAY / AUTO (left click / wheel down = towards OFF, right click / wheel up = towards AUTO)", 10975, 10989, 10991)
-- F-117A: MFD page buttons around the screen - not clickable (user request 2026-11-18).
-- The click spots PNT_MFD_P0-P5 stay in Shapes/F-117A-CLICKABLE.edm, unbound; the pages
-- are still selected with the keybinds (10992-10997) and the page knob. To restore:
--do
--	local PAGE_NAMES = {[0] = "STORES", "FUEL", "ENGINE", "FLIGHT", "NAV", "CAUTION"}
--	for k = 0, 5 do
--		elements["PNT_MFD_P" .. k] = default_button("MFD page - " .. PAGE_NAMES[k], devices.CLICKABLE, 10992 + k)
--		elements["PNT_MFD_P" .. k].stop_action = nil
--	end
--end
-- F-117A: interior lights panel and cautions (Cockpit/Scripts/SYSTEM/ext_sys.lua)
local function f117_click(name, hint, cmd)
	elements[name] = default_button(hint, devices.CLICKABLE, cmd)
	elements[name].stop_action = nil
end
-- COCKPIT LTS panel (left): INST / CONSOLE / FLOOD-STORM rheostats, OFF .. BRT in 5 steps
-- (Cockpit/Scripts/SYSTEM/ext_sys.lua BX.LT_STEP: 11436-11439, 11496 / 11497)
elements["PNT_LT_INST"]    = uhf_knob("COCKPIT LTS INST - Instrument lights (left click dimmer, right click brighter)", 11436, 11437)
elements["PNT_LT_CONSOLE"] = uhf_knob("COCKPIT LTS CONSOLE - Panel lettering lights (left click dimmer, right click brighter)", 11438, 11439)
elements["PNT_LT_FLOOD"]   = uhf_knob("COCKPIT LTS FLOOD/STORM - Flood lights (left click dimmer, right click brighter)", 11496, 11497)
f117_click("PNT_CAUTION_RESET", "PUSH TO CAUTION RESET - Master Caution Reset",               10953)
f117_click("PNT_LAMP_TEST",     "LAMP TEST - Lamp test (steps through each lamp)",        10954)
-- F-117A: controls above each MFD (Cockpit/Scripts/STORES/stores.lua, 2026-11-20): BRT and CONT
-- rockers (upper half = up, lower half = down) and the OFF / NITE / AUTO / DAY / EO knob (NITE = minimum
-- brightness, DAY = maximum, OFF = screen off). Commands 11480-11485 left, 11490-11495 right.
-- (Replaced PNT_VSD_PAGE_KNOB / PNT_VSD_BRT_KNOB / PNT_VSD_RANGE_RING; MAP range is now on the MAP
-- page's RNG+ / RNG- buttons and the keybinds 11402 / 11403.)
for side, base in pairs({L = 11480, R = 11490}) do
	local mfd = (side == "L") and "Left MFD" or "Right MFD"
	local function btn(name, hint, cmd)
		elements[name] = default_button(hint, devices.CLICKABLE, cmd)
		elements[name].stop_action = nil
	end
	btn("PNT_MFD" .. side .. "_BRT_UP",  mfd .. " BRT - Brightness up",   base + 0)
	btn("PNT_MFD" .. side .. "_BRT_DN",  mfd .. " BRT - Brightness down", base + 1)
	btn("PNT_MFD" .. side .. "_CONT_UP", mfd .. " CONT - Contrast up",    base + 2)
	btn("PNT_MFD" .. side .. "_CONT_DN", mfd .. " CONT - Contrast down",  base + 3)
	-- SYM BRT rocker: also the screen brightness (same commands as BRT)
	btn("PNT_MFD" .. side .. "_SYM_UP",  mfd .. " SYM BRT - Brightness up",   base + 0)
	btn("PNT_MFD" .. side .. "_SYM_DN",  mfd .. " SYM BRT - Brightness down", base + 1)
	elements["PNT_MFD" .. side .. "_MODE"] = uhf_knob(mfd .. " OFF / NITE / AUTO / DAY / EO (NITE = dim, DAY = bright; left click anticlockwise, right click clockwise)", base + 5, base + 4)
end
-- F-117A: engine panel (Cockpit/Scripts/SYSTEM/ext_sys.lua)
elements["PNT_EXT_PWR"]             = default_button("BATTERY - Electric Power On/Off",                   devices.CLICKABLE,  10974          )
elements["PNT_EXT_PWR"].stop_action      = nil
elements["PNT_LANDING_LIGHTS"]      = default_button("LDG LT - Off / Taxi / Landing",               devices.CLICKABLE,  10984          )
elements["PNT_LANDING_LIGHTS"].stop_action   = nil
elements["PNT_FUEL_PROBE"]          = default_button("A/R - Refueling Door Open/Close",                     devices.CLICKABLE,  device_commands.CLIC_RBOOM         )
elements["PNT_FUEL_PROBE"].stop_action       = nil
-- F-117A: mode-select panel under the HUD - the grey push buttons above (PNT_MP_T0-6) and
-- below (PNT_MP_B0-6) the legends. Commands 11420-11433, forwarded by SYSTEMS/clickable.lua to
-- Cockpit/Scripts/SYSTEM/ext_sys.lua (BX.MP), which pushes the button in, runs its function
-- and lights the active mode's legend. Release (value 0) is ignored by clickable.lua.
-- (Replaced the legend click spots PNT_MODE_AG / _ADI / _VI and PNT_CAS_ALT-HOLD, 2026-11-19.)
do
	local MP_HINTS = {
		[0] = "SPD - Autopilot Speed Hold On/Off", "TOT - Autopilot POD TRACK On/Off",
		"SNAV - Autopilot Attitude Hold On/Off", "EDIT - Open STEER and edit selected steerpoint (CLR cancels)",
		"TRK SEL - Next Waypoint, Airfield Or Target", "MAP DP - Autopilot Fly To Selected Waypoint (Altitude Hold) On/Off",
		"RCRD - Save current position in the first free steerpoint",
		"ALT - Autopilot Altitude Hold On/Off", "ILS (ILS Autopilot on/off)", "VNAV - Autopilot Radar Altitude Hold On/Off",
		"HNAV - Navigation Modes", "ATK - Air-To-Ground Mode", "STR (Steerpoint Autopilot on/off)", "TM / SRCH - FLIGHT stopwatch: start / stop / reset",
	}
	for i = 0, 13 do
		local name = (i < 7) and ("PNT_MP_T" .. i) or ("PNT_MP_B" .. (i - 7))
		elements[name] = default_button(MP_HINTS[i], devices.CLICKABLE, 11420 + i)
		elements[name].stop_action = nil
	end
end
-- F-117A: MFD bezel push buttons, 20 around each side MFD (PNT_MFDL_OSB1-20 / PNT_MFDR_OSB1-20,
-- numbered 1-5 top left->right, 6-10 right top->bottom, 11-15 bottom right->left, 16-20 left
-- bottom->top). Commands 11440-11459 / 11460-11479 -> Cockpit/Scripts/STORES/stores.lua, which
-- pushes the button in. Button 13 = MENU; on the MENU page the buttons open the page named beside
-- them (MFD_MENU / MFD_MENU_LIST in stores_defs.lua -
-- keep the page names below in step with it).
do
	local OSB_PAGE = {[13] = "MENU"}
	-- buttons that work on one page only (MFD_PAGE_OSB in Cockpit/Scripts/STORES/stores_defs.lua)
	local OSB_EXTRA = {[1] = "JKR- on FUEL", [2] = "JKR+ on FUEL", [4] = "RNG- on MAP / GRND RADAR, BNG- on FUEL", [5] = "RNG+ on MAP / GRND RADAR, BNG+ on FUEL",
	                   [6] = "WPN on STORES, MTI on GRND RADAR, RST on FUEL / ENGINE / FLIGHT", [7] = "QTY on STORES", [8] = "INT on STORES",
	                   [20] = "SINGLE preset on STORES", [19] = "PAIR preset on STORES", [18] = "STICK preset on STORES"}
	for side, base in pairs({L = 11440, R = 11460}) do
		local mfd = (side == "L") and "Left MFD" or "Right MFD"
		for n = 1, 20 do
			local what = OSB_PAGE[n] or OSB_EXTRA[n]
			local hint = mfd .. " - button " .. n .. (what and (": " .. what) or "")
			local name = "PNT_MFD" .. side .. "_OSB" .. n
			elements[name] = default_button(hint, devices.CLICKABLE, base + n - 1)
			elements[name].stop_action = nil
		end
	end
end
elements["PNT_EXT_LT_ANTICOL"]      = default_button("ALL EXT - Exterior Lights (formation, anti-collision) On/Off",           devices.CLICKABLE,  10982          )
elements["PNT_EXT_LT_ANTICOL"].stop_action   = nil
-- NAV LTS switch (EXT LTS panel, left wall): navigation lights (SYSTEM/ext_sys.lua, 2026-11-23)
elements["PNT_EXT_LT_NAV"]          = default_button("NAV LTS - Navigation Lights On/Off",           devices.CLICKABLE,  10983          )
elements["PNT_EXT_LT_NAV"].stop_action   = nil
elements["PNT_MASTER_ARM"]          = default_button("MASTER ARM - Laser On (ARM) / Off (SAFE)",            devices.CLICKABLE,  10978          )
elements["PNT_MASTER_ARM"].stop_action   = nil
-- OFF/NIGHT/DAY knob: no function since 2026-11-18 (ELINT pod moved to the EW panel
-- PODS switch); its click spot PNT_DAY_NIGHT stays in the model but is not bound.
-- EW panel (left console): PODS = ELINT pod, ICS = Fantasmagoria pod (anti-radar mode)
-- IRADS knobs (2026-11-24): OFF / STBY / IR / IR-LSR; a pod must warm up in STBY before IR / IR-LSR (SYSTEM/ext_sys.lua BX.IRADS)
-- (uhf_knob = two click commands like the other panel knobs; the wheel version, rotary_knob, let both knobs
-- creep to STBY by themselves at the start)
-- BAY DOOR knob (2026-11-24): L OPEN / AUTO-CLOSE / R OPEN (SYSTEM/ext_sys.lua BX.bay; model arg 1268)
elements["PNT_BAY_DOOR"]            = uhf_knob("BAY DOOR - L OPEN / AUTO-CLOSE / R OPEN (left click = towards L OPEN, right click = towards R OPEN)", 11984, 11985)
elements["PNT_EW_PODS"]             = uhf_knob("FLIR - TV Pod: OFF / STBY / IR / IR-LSR (warm up in STBY first; IR needs A/G mode). Left click = towards OFF, right click = towards IR-LSR", 11980, 11981)
elements["PNT_EW_ICS"]              = uhf_knob("DLIR - Fantasmagoria Pod (Anti-Radar): OFF / STBY / IR / IR-LSR (warm up in STBY first; IR needs A/G mode). Left click = towards OFF, right click = towards IR-LSR", 11982, 11983)
-- toggle under the up-front panel, above the centre screen: TV pod back to the centre (Target
-- Designator To Center, as RCtrl+I); spring-loaded (SYSTEM/ext_sys.lua BX.POD_C)
-- PARK BRAKE (below LDG LT): ON holds the wheel brakes; starts ON on the ground (SYSTEM/ext_sys.lua BX.PARK)
f117_click("PNT_PARK_BRAKE", "PARK BRAKE - On / Off", 11417)
-- Use the existing two-button helper. Only the left click moves the spring-loaded switch.
elements["PNT_POD_CENTER"] = uhf_knob("Center TV - Left: return camera to center / Right: toggle overlay", 11416, 11409)
-- DCU-20/A37 knob: no function (user, 2026-11-30; was ripple amount). Its click spot PNT_FUEL_DUMP stays in the
-- model but is not bound (nil also drops the earlier "Fuel Dump" definition). Ripple: STORES QTY or LCtrl+Space.
elements["PNT_FUEL_DUMP"] = nil
elements["PNT_ENG_MASTER_L"]        = default_button("L START - Left Engine On/Off",                   devices.CLICKABLE,  10976          )
elements["PNT_ENG_MASTER_L"].stop_action = nil
elements["PNT_ENG_MASTER_R"]        = default_button("R START - Right Engine On/Off",                  devices.CLICKABLE,  10977          )
elements["PNT_ENG_MASTER_R"].stop_action = nil
-- APU switch, left console (2026-11-22): battery on, APU on, wait for the green ENGINE light, then start engines
elements["PNT_APU"]            = default_button("APU - Start / Stop (battery on first; engines can start when the ENGINE button lights green)", devices.CLICKABLE, 11510)
elements["PNT_APU"].stop_action = nil
-- L GEN / R GEN switches, right console ELEC panel (2026-11-24): start OFF, click to switch ON (engine must be running)
elements["PNT_GEN_L"]          = default_button("L GEN - Left Generator On/Off (battery on; engine running)",  devices.CLICKABLE, 11486)
elements["PNT_GEN_L"].stop_action = nil
elements["PNT_GEN_R"]          = default_button("R GEN - Right Generator On/Off (battery on; engine running)", devices.CLICKABLE, 11487)
elements["PNT_GEN_R"].stop_action = nil
-- EXT PWR switch (ELEC panel, right of BATTERY): ground power only powers the jet at NORM
elements["PNT_GND_PWR"]        = uhf_knob("EXT PWR - OFF / NORM / RESET (ground power only works at NORM; RESET is spring loaded). Left click = towards OFF, right click = towards RESET", 11986, 11987)
elements["PNT_GND_PWR"].stop_action = nil
-- TRIM panel (left console, 2026-11-25; build_trim_switches.py): the pitch / roll switch is four spots (hold = trim), the
-- yaw toggle two, the left toggle's BACK UP position is the trim reset (spring loaded, hold)
elements["PNT_TRPNL_DN"]  = default_button("TRIM - Pitch trim: nose DOWN (hold)",        devices.CLICKABLE, device_commands.CLIC_TRIM_U)
elements["PNT_TRPNL_UP"]  = default_button("TRIM - Pitch trim: nose UP (hold)",          devices.CLICKABLE, device_commands.CLIC_TRIM_D)
elements["PNT_TRPNL_L"]   = default_button("TRIM - Roll trim: left wing DOWN (hold)",    devices.CLICKABLE, device_commands.CLIC_TRIM_L)
elements["PNT_TRPNL_R"]   = default_button("TRIM - Roll trim: right wing DOWN (hold)",   devices.CLICKABLE, device_commands.CLIC_TRIM_R)
-- YAW toggle: one spot, left click = L / right click = R, held; springs back to centre on release
elements["PNT_TRYAW"] = {
	class               = {class_type.BTN, class_type.BTN},
	hint                = "TRIM - Yaw trim (hold): left click LEFT / right click RIGHT",
	device              = devices.CLICKABLE,
	-- laid out like ED's springloaded_3_1_pos_tumb (press sends -1 / +1, release sends 0). The arg is a dummy (1279,
	-- unused anywhere): the visible lever is arg 1270 in the cockpit model, driven by param F117_TRIM_YAW.
	action              = {device_commands.CLIC_TRIM_YAW_L, device_commands.CLIC_TRIM_YAW_R},
	stop_action         = {device_commands.CLIC_TRIM_YAW_L, device_commands.CLIC_TRIM_YAW_R},
	arg                 = {1279, 1279},
	arg_value           = {-1, 1},
	arg_lim             = {{-1, 0}, {0, 1}},
	use_release_message = {true, true},
	updatable           = true,
	use_OBB             = true,
}
elements["PNT_TRBKUP"]    = default_button("TRIM - BACK UP: trim reset", devices.CLICKABLE, device_commands.CLIC_TRIM_RESET)
elements["PNT_UHF_CHAN"]  = uhf_knob("UHF preset channel",           10960, 10961)
elements["PNT_UHF_HUND"]  = uhf_knob("UHF frequency 100 MHz knob",  11407, 11408)
elements["PNT_UHF_FREQ1"] = uhf_knob("UHF frequency 10 MHz knob",   10962, 10963)
elements["PNT_UHF_FREQ2"] = uhf_knob("UHF frequency 1 MHz knob",           10964, 10965)
elements["PNT_UHF_TNTH"]  = uhf_knob("UHF frequency 100 kHz knob",  10972, 10973)
elements["PNT_UHF_FREQ3"] = uhf_knob("UHF frequency 25 kHz knob",   10966, 10967)
elements["PNT_UHF_VOL"]   = uhf_knob("UHF VOL - Volume / OFF",      10968, 10969)
elements["PNT_UHF_MODE"]  = uhf_knob("UHF MANUAL / PRESET / GUARD",     10970, 10971)
-- KY-58 panel, right console (Cockpit/Scripts/SYSTEM/ext_sys.lua BX.KY): MODE = RWR/SPO power,
-- VOLUME = RWR/SPO sound volume
elements["PNT_KY_MODE"]   = uhf_knob("KY-58 MODE - RWR/SPO P = Off / C = On", 11418, 11419)
elements["PNT_KY_VOL"]    = uhf_knob("KY-58 VOLUME - RWR/SPO sound volume", 11434, 11435)
-- TACAN panel, right console (2026-11-23; Cockpit/Scripts/SYSTEM/ext_sys.lua BX.TCN): function knob,
-- channel knobs (tens / ones), X/Y button, VOL, TEST; the channel drums show the channel
elements["PNT_TCN_FUNC"]  = uhf_knob("TACAN function - OFF / REC / T/R / A/A REC / A/A T/R", 11951, 11950)
elements["PNT_TCN_TENS"]  = uhf_knob("TACAN channel - tens knob", 11953, 11952)
elements["PNT_TCN_ONES"]  = uhf_knob("TACAN channel - ones knob", 11955, 11954)
elements["PNT_TCN_VOL"]   = uhf_knob("TACAN VOL", 11958, 11957)
elements["PNT_TCN_XY"]    = default_button("TACAN channel X / Y (grey button)", devices.CLICKABLE, 11956)
elements["PNT_TCN_XY"].stop_action = nil
elements["PNT_TCN_TEST"]  = default_button("TACAN TEST", devices.CLICKABLE, 11959)
elements["PNT_TCN_TEST"].stop_action = nil
-- ILS panel, right console (2026-11-23; SYSTEM/ext_sys.lua BX.ILS): PWR knob, frequency wheels, VOL
elements["PNT_ILS_PWR"]   = uhf_knob("ILS PWR - OFF / PWR", 11966, 11967)
elements["PNT_ILS_MHZ"]   = uhf_knob("ILS frequency - MHz wheel", 11960, 11961)
elements["PNT_ILS_TENTH"] = uhf_knob("ILS frequency - 100 kHz wheel", 11962, 11963)
elements["PNT_ILS_HUND"]  = uhf_knob("ILS frequency - 50 kHz wheel", 11964, 11965)
elements["PNT_ILS_VOL"]   = uhf_knob("ILS VOL", 11968, 11969)
-- CDU keypad, right console (2026-11-23; SYSTEM/ext_sys.lua BX.CDU): 12000 + key index (0-5 top row, 6-11 second row,
-- 12-23 number pad); the NAV / ALIGN knob is 12024 (back) / 12025 (next)
do
	local names = {[0]="DATA HOLD (toggle DMM / DMS)", "UP - previous steerpoint (up the list)", "TK CHNG", "SNSR UPDT - TV pod to the selected steerpoint (again = cancel)", nil, "OFS AIM 1",
		"MODE MARK - store present position", "DOWN - next steerpoint (down the list)", "BIT INH - Display test (3 seconds, press again to cancel)", "VIS UPDT", "ELEV MEA", "OFS AIM 2",
		"1", "2 (N)", "3 (ALT)", "4 (W)", "5", "6 (E / LAT LONG)", "7", "8 (S)", "9", "CLR", "0", "ENTR"}
	for k = 0, 23 do
		if names[k] then
			local n = "PNT_CDU_K" .. k
			elements[n] = default_button("CDU - " .. names[k], devices.CLICKABLE, 12000 + k)
			elements[n].stop_action = nil
		end
	end
	elements["PNT_CDU_KNOB"] = uhf_knob("CDU NAV knob - OFF / STBY / GND / STD HDG / AIR / AUTO / MAN / DR / AUX 1 / AUX 2 (left click anticlockwise, right click clockwise)", 12024, 12025)
end
-- F-117A: engines are started and stopped with the ENG MASTER switches only, so the
-- throttle's engine cutoff click spots are switched off
--elements["ENG_CUTOFF_L"]             = default_button("Engine Left Stop",                                    devices.CLICKABLE,  device_commands.CLIC_ENG_L_STOP    )
--elements["ENG_CUTOFF_R"]             = default_button("Engine Right Stop",                                   devices.CLICKABLE,  device_commands.CLIC_ENG_R_STOP    )


end