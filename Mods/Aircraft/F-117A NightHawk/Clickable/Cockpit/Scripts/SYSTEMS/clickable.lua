dofile(LockOn_Options.script_path.."f117_alias.lua") -- F-117A -> F-15C

dofile(LockOn_Options.script_path.."devices.lua")
dofile(LockOn_Options.script_path.."command_defs.lua")
dofile(LockOn_Options.script_path.."utils.lua")
dofile(LockOn_Options.script_path.."dump.lua")
-- F-117A: original read Saved Games/DCS/Config/options.lua only for the


local update_time_step = 0.02 --update will be called 50 times per second
make_default_activity(update_time_step) 
sensor_data = get_base_data()
local dev = GetSelf()
local aircraft = get_aircraft_type()
       
--------------------------------------------------------------------
--Variable declaration
local   mastermode          =   0
local   mastermodeF15       =   0
local   radarScanAreaf15    =   1
local   selecter_timer      =   0
local   selecter_rcl        =   0     
local   radar_pos_az        =   0   
local   planeradar_timer    =   0
local   bingo_timer         =   0
local   null_timer          =   0
local   mod_version         =   "F-117A"

dev:listen_command(Keys.iCommandSelecterRight)
dev:listen_command(Keys.iCommandSelecterLeft)
dev:listen_command(Keys.iCommandPlaneWingtipSmokeOnOff)


local chutestate 
local CLIC_MODE_AA_COUNTER
local CLIC_MODE_QUICK_COUNTER 
local CMD_ONOFF    = 10000
--------------------------------------------------------------------
local CLIC_EMERGENCY_BRAKES     =   get_param_handle("CLIC_EMERGENCY_BRAKES")
local CTM_F15                   =   get_param_handle("CTM_F15")




function post_initialize()
    --print_message_to_user(mod_version)
    --print_message_to_user(aircraft,10)
    get_param_handle("F117_TRIM_YAW"):set(-1)   -- yaw toggle starts at rest (-1 rest / -0.5 L / +1 R)
    get_param_handle("F117_TRIM_P"):set(-1)     -- pitch / roll switch starts at rest (same scheme)
    get_param_handle("F117_TRIM_R"):set(-1)
    dispatch_action(nil,Keys.iCommandCockpitClickModeOnOff)
    chutestate              = 0
    CLIC_MODE_AA_COUNTER    = 0
    CLIC_MODE_QUICK_COUNTER = 0

	local birth = LockOn_Options.init_conditions.birth_place
    --dump("_G", getmetatable(_G))
    if birth=="GROUND_HOT" or birth=="AIR_HOT" then
    elseif birth=="GROUND_COLD" then
    end

	

end
function detect_rusian_air_to_air(aircraft)
    
    
    if aircraft=="Su-33" or aircraft=="Su-27"or aircraft=="J-11A" or aircraft=="MiG-29A"or aircraft=="MiG-29G"or aircraft=="MiG-29S" then
    return true
    else
    return false
    end
    
end




function reset_mastermode(mastermode,AA)
    local   max_mastermode  = 3
        if AA == true then
            max_mastermode  = 7
        end
                
        if mastermode >max_mastermode then
               
    
                return 2
            elseif mastermode <=1 then 
                return 1
            else    
                return mastermode
        end
    
        
    
end

function reset_mastermodeF15(mastermodeF15)
    local   max_mastermodeF15  = 5
                
        if mastermodeF15 >max_mastermodeF15 then
               
    
                return 2
            elseif mastermodeF15 <2 then 
                return 2
            else    
                return mastermodeF15
        end
    
        
    
end

function reset_radarScanAreaf15(radarScanAreaf15)
    local   max_radarScanAreaf15  = 1
                
        if radarScanAreaf15 >max_radarScanAreaf15 then
               
    
                return 1
            elseif radarScanAreaf15 <0 then 
                return 0
            else    
                return radarScanAreaf15
        end
    
        
    
end   


local LMFD_OSB_01 = 10000
dev:listen_command(LMFD_OSB_01)


function SetCommand(command,value)
    -- F-117A: CAS ATT HOLD / ALT HOLD clicks drive the mod's own autopilot
    -- (Cockpit/Scripts/AUTOPILOT/autopilot.lua listens for 10940-10950).
    -- (10951/10952 = CAS hold switches)
    if command >= 10940 and command <= 10959 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- F-117A: UHF radio panel clicks -> Cockpit/Scripts/RADIO/radio.lua (10960-10973),
    -- engine panel EXT PWR / ENG MASTER -> Cockpit/Scripts/SYSTEM/ext_sys.lua (10974, 10976-10977)
    -- (10978/10979 MASTER ARM, DAY/NIGHT; 10982-10985 lights, AUX INST, flaps;
    --  10986-10988 were the A/G, ADI, VI mode spots: now the mode panel buttons, 11420-11433)
    if command >= 10960 and command <= 10989 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- F-117A: rotary knobs (mouse wheel / drag). The value's sign is the turn direction;
    -- it is lost when forwarding, so pick the matching command here.
    -- 10990 HUD SYMBOL brightness -> 10981 up / 10980 down; 10991 STBY RTCL -> 10989 next colour
    -- 10992-10997 MFD page buttons (STORES/stores.lua); 10998 / 10999 console / instrument lights
    -- 11400 / 11401 MFD brightness down / up (BRT knob left of the screen; STORES/stores.lua)
    -- 11402 / 11403 MAP range down / up (outer ring of the upper knob)
    -- 11404 EW panel ICS switch -> Fantasmagoria pod, 11405 / 11406 DUMP/NORM -> ripple less / more (SYSTEM/ext_sys.lua)
    -- 11407 / 11408 UHF hundreds knob down / up (F-117 panel; RADIO/radio.lua)
    if command >= 11400 and command <= 11408 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- 11416 TV pod return-to-centre toggle above the centre screen (SYSTEM/ext_sys.lua BX.POD_C)
    -- 11417 PARK BRAKE switch (SYSTEM/ext_sys.lua BX.PARK)
    -- 11418 / 11419 KY-58 MODE knob to P / C, 11434 / 11435 KY-58 VOLUME down / up (SYSTEM/ext_sys.lua BX.KY)
    -- 11436-11439 COCKPIT LTS INST / CONSOLE knobs dimmer / brighter (BX.LT_STEP; FLOOD = 11496 / 11497 below)
    if command == 11416 or command == 11417 or command == 11418 or command == 11419
       or (command >= 11434 and command <= 11439) then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- 11420-11433 mode-select panel push buttons under the HUD (SYSTEM/ext_sys.lua BX.MP)
    if command >= 11420 and command <= 11433 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- 11980-11983 IRADS FLIR / DLIR knobs left / right, 11984 / 11985 BAY DOOR knob left / right (SYSTEM/ext_sys.lua). NOT in 11500-11599:
    -- those are the export bridge's MAP data (it moved the IRADS knobs by itself while they were 11511-11515)
    if command >= 11980 and command <= 11989 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- 11440-11459 / 11460-11479 left / right MFD bezel buttons OSB 1-20 (STORES/stores.lua)
    -- 11480-11485 / 11490-11495 BRT / CONT rockers and mode knob above the left / right MFD
    -- 11510 APU switch (SYSTEM/ext_sys.lua BX.APU)
    if command >= 11440 and command <= 11519 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- 11950-11959 TACAN panel (SYSTEM/ext_sys.lua BX.TCN), 11960-11969 ILS panel (BX.ILS)
    if command >= 11950 and command <= 11969 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    -- 12000-12025 CDU keypad and NAV knob (SYSTEM/ext_sys.lua BX.CDU)
    if command >= 12000 and command <= 12039 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    if command >= 10992 and command <= 10999 then
        if value ~= 0 then dispatch_action(nil, command) end
        return
    end
    if command == 10990 then
        if value > 0 then dispatch_action(nil, 10981) elseif value < 0 then dispatch_action(nil, 10980) end
        return
    end
    if command == 10991 then
        -- right / up = next colour (10989), left / down = previous colour (10975)
        if value > 0 then dispatch_action(nil, 10989) elseif value < 0 then dispatch_action(nil, 10975) end
        return
    end

    
    
    local AA    = detect_rusian_air_to_air(aircraft)

    if command == device_commands.CLIC_COM_R  then
        dispatch_action(true,Keys.iCommandToggleReceiveMode)
        
    end
    
    if command == device_commands.CLIC_COM  and value == 1 then
        dispatch_action(true,Keys.iCommandToggleCommandMenu)
        
    end

    if command == device_commands.CLIC_RBOOM and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneAirRefuel)
        
    end

    if command == device_commands.CLIC_WHEELBRAKE   then  
        dispatch_action(nil,Keys.iCommandPlaneWheelBrakeOn) 
        if value ~=1 then
            dispatch_action(nil,Keys.iCommandPlaneWheelBrakeOff)	
        end
    end
    

    if command == device_commands.CLIC_GRID and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneModeGrid)
        
    end

    
    if command == device_commands.CLIC_ASP and value >0 then
        dispatch_action(0,Keys.iCommandPlaneHUDFilterOnOff,-1.0)
    end
    if command == device_commands.CLIC_ASP and value <0 then
        dispatch_action(0,Keys.iCommandPlaneHUDFilterOnOff,1.0)
    end
    -- TRIM panel (left console, args 1269-1272, F117_TRIM_BK / _YAW / _P / _R): the switches follow the click while it is held
    -- (the stick's trim hat uses the same commands, so the panel switch moves with it). P: + = forward (DN), R: + = right
    -- F117_TRIM_P / F117_TRIM_R: -1 = rest, -0.5 = negative direction, +1 = positive direction (same scheme as the YAW
    -- toggle below: nothing may sit at gauge output 0 or DCS slides the drawn switch to the far end)
    -- DIAGNOSTIC (2026-11-26): log the four pitch / roll trim clicks
    if (command == device_commands.CLIC_TRIM_L or command == device_commands.CLIC_TRIM_R or command == device_commands.CLIC_TRIM_U
        or command == device_commands.CLIC_TRIM_D) and log and log.write then
        log.write("F117", log.INFO, string.format("TRIM PR click %s value %s",
            (command == device_commands.CLIC_TRIM_L and "ROLL-L") or (command == device_commands.CLIC_TRIM_R and "ROLL-R")
            or (command == device_commands.CLIC_TRIM_U and "PITCH-DN") or "PITCH-UP", tostring(value)))
    end
    if command == device_commands.CLIC_TRIM_L   then
        dispatch_action(nil,Keys.iCommandPlaneTrimLeft)
        get_param_handle("F117_TRIM_R"):set(value == 1 and -0.5 or -1)
        if value ~=1 then
        dispatch_action(nil,Keys.iCommandPlaneTrimStop)
        end
    end
    if command == device_commands.CLIC_TRIM_R   then
        dispatch_action(nil,Keys.iCommandPlaneTrimRight)
        get_param_handle("F117_TRIM_R"):set(value == 1 and 1 or -1)
        if value ~=1 then
        dispatch_action(nil,Keys.iCommandPlaneTrimStop)
        end
    end
    if command == device_commands.CLIC_TRIM_U   then
        dispatch_action(nil,Keys.iCommandPlaneTrimDown)
        get_param_handle("F117_TRIM_P"):set(value == 1 and 1 or -1)
        if value ~=1 then
        dispatch_action(nil,Keys.iCommandPlaneTrimStop)
        end
    end
    if command == device_commands.CLIC_TRIM_D   then
        dispatch_action(nil,Keys.iCommandPlaneTrimUp)
        get_param_handle("F117_TRIM_P"):set(value == 1 and -0.5 or -1)
        if value ~=1 then
        dispatch_action(nil,Keys.iCommandPlaneTrimStop)
        end
    end
    -- yaw toggle: the sim's rudder trim left / right (98 / 99, held; UNTESTED whether the Su-25T flight model has it)
    -- press = L (-1) / R (+1), release = the same command with value 0 (springloaded_3_1_pos_tumb layout)
    if command == device_commands.CLIC_TRIM_YAW_L or command == device_commands.CLIC_TRIM_YAW_R then
        local left = (command == device_commands.CLIC_TRIM_YAW_L)
        if log and log.write then log.write("F117", log.INFO,string.format("TRIM YAW click %s value %s", left and "L" or "R", tostring(value))) end
        if value ~= 0 then
            dispatch_action(nil, left and 98 or 99)
            get_param_handle("F117_TRIM_YAW"):set(left and -0.5 or 1)
        else
            get_param_handle("F117_TRIM_YAW"):set(-1)
            dispatch_action(nil, Keys.iCommandPlaneTrimStop)
        end
    end
    -- F117_TRIM_YAW: -1 = rest, -0.5 = L, +1 = R (arg 1277 keys: -1 rest -2.5 deg, -0.5 L -22.5 deg, +1 R +37.5 deg).
    -- DCS slid the drawn arg to the opposite end whenever the gauge output was the middle of its range (0), but held
    -- exactly at -1 / +1 (dcs.log 2026-11-26) - so nothing sits at arg 0. mainpanel_init.lua lin(1277, ..., -1, 1, -1, 1)
    if command == device_commands.CLIC_TRIM_YAW_C then
        get_param_handle("F117_TRIM_YAW"):set(-1)
        dispatch_action(nil, Keys.iCommandPlaneTrimStop)
    end
    -- BACK UP position of the left toggle = trim reset (the sim's Trim Reset, 97); spring loaded back to NORMAL on release
    if command == device_commands.CLIC_TRIM_RESET then
        if value == 1 then dispatch_action(nil, 97) end
        get_param_handle("F117_TRIM_BK"):set(value == 1 and 1 or 0)
    end


   
    if command == device_commands.CLIC_TGT_L   then 
        dispatch_action(nil,Keys.iCommandPlaneRadarLeft)
        if value ~=1 then
        dispatch_action(nil,Keys.iCommandPlaneRadarStop)	
        end
    end

    if command == device_commands.CLIC_TGT_R   then  
        dispatch_action(nil,Keys.iCommandPlaneRadarRight) 
        if value ~=1 then
            dispatch_action(nil,Keys.iCommandPlaneRadarStop)	
        end
    end

    if command == device_commands.CLIC_TGT_U   then  
        dispatch_action(nil,Keys.iCommandPlaneRadarUp) 
        if value ~=1 then
            dispatch_action(nil,Keys.iCommandPlaneRadarStop)	
        end
    end
    
    if command == device_commands.CLIC_TGT_C and value ==1 then
            dispatch_action(nil,Keys.iCommandPlaneRadarCenter)	
    end

    if command == device_commands.CLIC_TGT_D   then  
        dispatch_action(nil,Keys.iCommandPlaneRadarDown) 
        if value ~=1 then
            dispatch_action(nil,Keys.iCommandPlaneRadarStop)	
        end
    end

    if command == device_commands.CLIC_NAVMODES and value ~=0 then
        dispatch_action(nil,Keys.iCommandPlaneModeNAV)
    end


    if command ==  device_commands.CLIC_STATION and value == 1  then
        dispatch_action(nil,Keys.iCommandPlaneChangeWeapon) 
    end 

    if command ==  device_commands.CLIC_LOCK and value == 1  then
        dispatch_action(nil,Keys.iCommandPlaneChangeLock) 
    end 

    if command ==  device_commands.CLIC_LOCK_REL and value == 1  then
        dispatch_action(nil,Keys.iCommandSensorReset) 
    end  

    if command ==  device_commands.CLIC_CTM_ONCE and value == 1  then
        dispatch_action(nil,Keys.iCommandPlaneDropSnarOnce) 
    end    

    if command ==  device_commands.CLIC_AIRBRAKE and value == 1  then
        dispatch_action(nil,Keys.iCommandPlaneAirBrake) 
    end

    if command ==  device_commands.CLIC_WAYPOINT and  value >0 then
        dispatch_action(nil,Keys.iCommandPlaneChangeTarget) 
        --print_message_to_user("Next Waypoint, Airfield Or Target")
    elseif command ==  device_commands.CLIC_WAYPOINT and  value <0 then
        dispatch_action(nil,Keys.iCommandPlaneUFC_STEER_DOWN) 
        --print_message_to_user("Previous Waypoint, Airfield Or Target")
    end

    if command == device_commands.CLIC_MODE  and  value >0 then
        mastermode = mastermode +1
        
    elseif  command == device_commands.CLIC_MODE  and  value <0 then
        mastermode = mastermode -1
        
    end
    mastermode = reset_mastermode(mastermode,AA)
   

    if command == device_commands.CLIC_MODE_AA  and value ==1 then
        CLIC_MODE_AA_COUNTER = CLIC_MODE_AA_COUNTER +1
        if mastermode == 8 then
            dispatch_action(nil,Keys.iCommandPlaneModeGrid)
            
        end
        mastermode = 0

        if CLIC_MODE_AA_COUNTER == 1 then
            dispatch_action(nil,Keys.iCommandPlaneModeBVR)
        end
        if CLIC_MODE_AA_COUNTER == 2 then
            dispatch_action(nil,Keys.iCommandPlaneModeVS)
            CLIC_MODE_AA_COUNTER = 0
        end
        
    end

    if command == device_commands.CLIC_MODE_QUICK  and value ==1 then
        CLIC_MODE_QUICK_COUNTER = CLIC_MODE_QUICK_COUNTER +1
        if mastermode == 6 then
            dispatch_action(nil,Keys.iCommandPlaneModeGrid)
            
        end
        mastermode = 0

        if CLIC_MODE_QUICK_COUNTER == 1 then
            dispatch_action(nil,Keys.iCommandPlaneModeFI0)
        end
        if CLIC_MODE_QUICK_COUNTER == 2 then
            dispatch_action(nil,Keys.iCommandPlaneModeGround)
            CLIC_MODE_QUICK_COUNTER = 0
        end
        
    end


    if command == device_commands.CLIC_MODE then
        

        if AA == true then
            
            if      mastermode == 2 then
            dispatch_action(nil,Keys.iCommandPlaneModeBVR)
            elseif  mastermode == 3 then
            dispatch_action(nil,Keys.iCommandPlaneModeVS)
            elseif  mastermode == 4 then
            dispatch_action(nil,Keys.iCommandPlaneModeBore)
            elseif  mastermode == 5 then
            dispatch_action(nil,Keys.iCommandPlaneModeHelmet)
            elseif  mastermode == 6 then
            dispatch_action(nil,Keys.iCommandPlaneModeFI0)
            elseif  mastermode == 7 then
            dispatch_action(nil,Keys.iCommandPlaneModeGround)
            end      
        else 
            
            if      mastermode == 2 then
                dispatch_action(nil,Keys.iCommandPlaneModeFI0)
            elseif  mastermode == 3 then
                dispatch_action(nil,Keys.iCommandPlaneModeGround)
            end 
            if command == device_commands.CLIC_LASER and  value ==1  then
                dispatch_action(nil, Keys.iCommandPlaneLaserRangerOnOff)
            end
            if command == device_commands.CLIC_TV_NIGHT and  value == 1 then
                dispatch_action(nil, Keys.iCommandPlaneNightTVOnOff)
            end
            if command == device_commands.CLIC_ZOOM and value >0 then
                dispatch_action(nil,Keys.iCommandPlaneZoomIn)
            elseif command == device_commands.CLIC_ZOOM and  value <0 then
                dispatch_action(nil,Keys.iCommandPlaneZoomOut) 
            end
        end


    end
    if command == device_commands.CLIC_LASER and  value ==1  then
        dispatch_action(nil, Keys.iCommandPlaneLaserRangerOnOff)
    end
    --One-button parachute control
    if command == device_commands.CLIC_CHUTE        and  value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneParachute)
    end
    --Two-button parachute control
    if aircraft=="Su-27"or aircraft=="J-11A" or aircraft=="MiG-29A"or aircraft=="MiG-29G"or aircraft=="MiG-29S" or aircraft=="Su-25T" then
        
        if command == device_commands.CLIC_CHUTE_DEP then	
            if value == 1 then
                if chutestate == 0 then
                    dispatch_action(true, Keys.iCommandPlaneParachute)
                    chutestate = 1
                end
            end
        elseif command == device_commands.CLIC_CHUTE_REL then	
            if value == 1 then
                if chutestate == 1 then
                    dispatch_action(true, Keys.iCommandPlaneParachute)
                    chutestate = -1
                end
            end
        end

    end
    
    if  aircraft~="MiG-29A"or aircraft~="MiG-29G"or aircraft~="MiG-29S" and command == device_commands.CLIC_RADAR_FREQ  and  value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneChangeRadarPRF)
    end
    if  aircraft=="MiG-29A"or aircraft=="MiG-29G"or aircraft=="MiG-29S" and command == device_commands.CLIC_RADAR_FREQ   then
        dispatch_action(nil,Keys.iCommandPlaneChangeRadarPRF)
    end 

    
    if command == device_commands.CLIC_FLAPS_MULTI and  value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneFlaps)
    end 
    if command == device_commands.CLIC_FLAPS_UP then
        dispatch_action(nil,Keys.iCommandPlaneFlapsOff)    
    end 
             
    if command == device_commands.CLIC_FLAPS_DOWN or command == device_commands.CLIC_FLAPS_LAND then
    dispatch_action(nil,Keys.iCommandPlaneFlapsOn)    
    end         
    if command == device_commands.CLIC_LANDING_LIGHTS and value ==1 then
    dispatch_action(nil,Keys.iCommandPlaneHeadLightOnOff)   
    end   
    
    if command == device_commands.CLIC_ASC_DC and value ==1 then
        dispatch_action(nil,Keys.iCommandPlaneCobra)   
    end    
    if command == device_commands.CLIC_FUEL_DUMP_ON  then
        dispatch_action(nil,Keys.iCommandPlaneFuelOn)
    end
    if command == device_commands.CLIC_FUEL_DUMP_OFF      then
        dispatch_action(nil,Keys.iCommandPlaneFuelOff)
    end  
    if command == device_commands.CLIC_AUTO_GCA and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneSAUHRadio)
        
    end
    if command == device_commands.CLIC_AUTO_PATH and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneRouteAutopilot)
        
    end
    if command == device_commands.CLIC_AUTO_REAP and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneStabHrad)
        
    end
    if command == device_commands.CLIC_AUTO_DAMPER    then
        dispatch_action(nil,Keys.iCommandPlaneStabHbarBank)
    end         
        
    if command == device_commands.CLIC_AUTO_STOP    then
        dispatch_action(nil,Keys.iCommandPlaneStabCancel)
    end         
    if command == device_commands.CLIC_AUTO_BARO and value ==1 then
    dispatch_action(nil,Keys.iCommandPlaneStabHbarBank)
    end  
    
    if command == device_commands.CLIC_AUTO_RADAR and value ==1 then
        dispatch_action(nil,Keys.iCommandPlaneStabHrad)
        end  
             
    if command == device_commands.CLIC_AUTO_LEVEL and value ==1 then
        dispatch_action(nil,Keys.iCommandPlaneStabHorizon) 
    end      
    if command == device_commands.CLIC_AUTO_ROUTE  and value ==1 then
        dispatch_action(nil,Keys.iCommandPlaneRouteAutopilot) 
    end  
    if command == device_commands.CLIC_AUTO_ALT  and value ==1 then
        dispatch_action(nil,Keys.iCommandPlaneStabTangBank) 
    end      
    if command == device_commands.CLIC_HUD_REPEATER and value ==1 then
        dispatch_action(nil,Keys.iCommandPlaneRightMFD_OSB1) 
    end     
    if command == device_commands.CLIC_POWER  and value ==1 then
        dispatch_action(nil,Keys.iCommandPowerOnOff) 
    end            
    if command == device_commands.CLIC_ENG_L_START  and value ==1 then  
        dispatch_action(nil,Keys.iCommandLeftEngineStart) 
    end    
    if command == device_commands.CLIC_ENG_R_START  and value ==1 then  
        dispatch_action(nil,Keys.iCommandRightEngineStart) 
    end
    if command == device_commands.CLIC_ENG_L_STOP   then  
        dispatch_action(nil,Keys.iCommandLeftEngineStop)  
    end  
    if command == device_commands.CLIC_ENG_R_STOP    then  
        dispatch_action(nil,Keys.iCommandRightEngineStop)  
    end   
 
    if command == device_commands.CLIC_CTM and value ==1 then 
        dispatch_action(nil,Keys.iCommandPlaneDropSnar) 
        
    end    
    if command == device_commands.CLIC_CTM_CHAFF and value ==1 then 
        dispatch_action(nil,Keys.iCommandPlaneDropChaffOnce) 
    end 
    if command == device_commands.CLIC_CTM_FLARE and value ==1 then 
        dispatch_action(nil,Keys.iCommandPlaneDropFlareOnce) 
    end
    -- F-117A: ECM / IR jamming removed

    if command == device_commands.CLIC_HUD_FILTER  and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneHUDFilterOnOff) 
    end 

    if command == device_commands.CLIC_GEAR   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneGear) 
    end     
    if command == device_commands.CLIC_CANOPY   and value ==1 then 
          
        dispatch_action(nil,Keys.iCommandPlaneFonar)

    end 
    if command == device_commands.CLIC_NAVLIGHTS   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneLightsOnOff) 
        
    end  
    if command == device_commands.CLIC_COCKPITLIGHT   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneCockpitIllumination) 
    end 
    if command == device_commands.CLIC_JETTINSON_TANK   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneJettisonFuelTanks) 
    end 
    if command == device_commands.CLIC_JETTINSON   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons) 
    end
    if command == device_commands.CLIC_JETTINSON_EMER   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons) 
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
        dispatch_action(nil,Keys.iCommandPlaneJettisonWeapons)
    end
    if command == device_commands.CLIC_RADAR_ON_OFF   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneRadarOnOff) 
    end
 
    if command == device_commands.CLIC_TV   and value ==1 then  
        dispatch_action(nil,Keys.iCommandPlaneEOSOnOff) 
    end
    if command == device_commands.CLIC_SCAN_L   then 
        dispatch_action(nil,Keys.iCommandSelecterLeft)
       if value ~=1 then
        dispatch_action(nil,Keys.iCommandSelecterStop)	
        end
    end

    if command == device_commands.CLIC_SCAN_R   then  
        dispatch_action(nil,Keys.iCommandSelecterRight)
       
        if value ~=1 then
        dispatch_action(nil,Keys.iCommandSelecterStop)	
        end
    end
    if command == device_commands.CLIC_SCAN_C   then 
        if value ==1 then
        --print_message_to_user("Scan Zone Center\nIn development\nNot implemented yet",2)	
        end
    end
        if command ==  device_commands.CLIC_SCAN_EL then
            selecter_timer = 0.025
        
            if command ==  device_commands.CLIC_SCAN_EL and value ==-1  then 
                dispatch_action(nil,Keys.iCommandSelecterDown)   
                --print_message_to_user("iCommandSelecterDown")
            end
            if command ==  device_commands.CLIC_SCAN_EL and value ==1  then
                dispatch_action(nil,Keys.iCommandSelecterUp) 
                --print_message_to_user("iCommandSelecterUp")   
            end
        end
    if command == device_commands.CLIC_HUD_COLOR and value == 1 then
        dispatch_action(nil,Keys.iCommandBrightnessILS)
        
    end

    -- F-117A (2026-11-20): the jet's own HUD brightness is fixed at minimum (SYSTEM/ext_sys.lua
    -- BX.HUD_MIN); the old HUD brightness spot (CLIC_HUD_BRT) no longer sends anything.
    -- The RTCL/SYM knob (10980 / 10981) sets the green F-117 HUD's brightness instead.
    if command == device_commands.CLIC_MIRROR and value == 1 then
        dispatch_action(nil,Keys.iCommandToggleMirrors)
        
    end

    if command == device_commands.CLIC_ENG_INLET and value == 1 then
        dispatch_action(nil,Keys.iCommandPlane_HOTAS_ChinaHatForward)
        
    end

    if command == device_commands.CLIC_NOSE_WHEEL and value == 1 then
        dispatch_action(nil,Keys.iCommandPlane_HOTAS_NoseWheelSteeringButton)
        
    end

    if command == device_commands.CLIC_EJECT and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneEject)
        
    end

    if command == device_commands.CLIC_RWR_MODE and value == 1 then
        dispatch_action(nil,Keys.iCommandChangeRWRMode)
        
    end

    if command == device_commands.CLIC_RWR_SOUND and value >0 then
        dispatch_action(nil,Keys.iCommandPlaneThreatWarnSoundVolumeUp)
        dispatch_action(nil,Keys.iCommandPlaneThreatWarnSoundVolumeUp)
    elseif command == device_commands.CLIC_RWR_SOUND and  value <0 then
        dispatch_action(nil,Keys.iCommandPlaneThreatWarnSoundVolumeDown) 
        dispatch_action(nil,Keys.iCommandPlaneThreatWarnSoundVolumeDown)  
    end

    if command == device_commands.CLIC_WARNING_RST and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneResetMasterWarning)
        
    end

    if command == device_commands.CLIC_DSP_ZOOMIN and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneZoomIn)
        
    end
    if command == device_commands.CLIC_DSP_ZOOMOUT and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneZoomOut)
        
    end
    if command == device_commands.CLIC_CLOCK_F and value == 1 then
        dispatch_action(nil,Keys.iCommandFlightClockReset)
        
    end
    if command == device_commands.CLIC_CLOCK_E and value == 1 then
        dispatch_action(nil,Keys.iCommandClockElapsedTimeReset)
        
    end
    if command == device_commands.CLIC_ALTIMETER and value >0 then
        dispatch_action(nil,Keys.iCommandAltimeterPressureIncrease)
        dispatch_action(nil,Keys.iCommandAltimeterPressureIncrease)
        dispatch_action(nil,Keys.iCommandAltimeterPressureIncrease)
    elseif command == device_commands.CLIC_ALTIMETER and  value <0 then
        dispatch_action(nil,Keys.iCommandAltimeterPressureDecrease) 
        dispatch_action(nil,Keys.iCommandAltimeterPressureDecrease) 
        dispatch_action(nil,Keys.iCommandAltimeterPressureDecrease) 
    end


    --Brake control specific to Flankers and derivatives
    if aircraft=="Su-33" or aircraft=="Su-27"or aircraft=="J-11A" then

        

        if command == device_commands.CLIC_EMER_BRAKE and value == 1 then
            dispatch_action(nil,Keys.iCommandPlaneWheelParkingBrake)
            
        end
    end
    --Su-33 Specifics   
    if aircraft=="Su-33" then
        if command == device_commands.CLIC_AUTOTHRUST and value == 1 then
            dispatch_action(nil,Keys.iCommandPlaneAUTOnOff)
            
        end

        if command == device_commands.CLIC_AUTOTHRUST_I and value == 1 then
            dispatch_action(0,Keys.iCommandPlaneAUTIncrease,1.0)
        elseif value == 0 then
            dispatch_action(0,Keys.iCommandPlaneAUTIncrease,0.0)
                
            
        end

        if command == device_commands.CLIC_AUTOTHRUST_D and value == 1 then
            dispatch_action(0,Keys.iCommandPlaneAUTIncrease,-1.0)
        elseif value == 0 then
            dispatch_action(0,Keys.iCommandPlaneAUTIncrease,0.0)
            
        end

        if command == device_commands.CLIC_ASC_REFUEL and value == 1 then
            dispatch_action(nil,Keys.iCommandPlane_ADF_Mode_change)
            
        end

        if command == device_commands.CLIC_AFTERURN_S and value == 1 then
            dispatch_action(nil,Keys.iCommandPlane_P_51_WarEmergencyPower)
            
        end

        if command == device_commands.CLIC_RLIGHTS and value == 1 then
            dispatch_action(nil,Keys.iCommandPlane_ADF_Test)
            
        end

        if command == device_commands.CLIC_TAILHOOK and value == 1 then
            dispatch_action(nil,Keys.iCommandPlaneHook)
            
        end

        if command == device_commands.CLIC_WINGSF and value == 1 then
            dispatch_action(nil,Keys.iCommandPlanePackWing)
            
        end
    end
    

    if command == device_commands.CLIC_RIPPLE_INT  and  value >0 then
        dispatch_action(nil,Keys.iCommandChangeRippleInterval)



    elseif command == device_commands.CLIC_RIPPLE_INT and  value <0 then
        dispatch_action(nil,Keys.iCommandChangeRippleIntervalDown)  

    end

    if command == device_commands.CLIC_RIPPLE_QT  and value == 1 then
        dispatch_action(nil,Keys.iCommandChangeRippleQuantity)
        
    end

    if command == device_commands.CLIC_RIPPLE_QTA10  then
        dispatch_action(nil,Keys.iCommandChangeRippleQuantity)
        
    end

    if command == device_commands.CLIC_CUTBURST and value == 1 then
        dispatch_action(nil,Keys.iCommandChangeGunRateOfFire)
        
    end

    if command == device_commands.CLIC_PRS_SGL  then
        dispatch_action(nil,Keys.iCommandChangeReleaseMode)
        
    end
    if command ==  device_commands.CLIC_RADAR_EL  then
            selecter_timer = 0.3
            if      value   ==1 then
            dispatch_action(nil,Keys.iCommandSelecterUp) 
                 
            elseif  value   ==0 then
            dispatch_action(nil,Keys.iCommandSelecterDown)        
        end
    end
    if command ==   device_commands.CLIC_TARGET_UD then
        planeradar_timer = 0.15
        if      value   ==1 then
        dispatch_action(nil,Keys.iCommandPlaneRadarUp) 
             
        elseif  value   ==0 then
        dispatch_action(nil,Keys.iCommandPlaneRadarDown)        
        end
    end
    if command ==   device_commands.CLIC_TARGET_LR then
        planeradar_timer = 0.20
        if      value   ==1 then
        dispatch_action(nil,Keys.iCommandPlaneRadarLeft) 
             
        elseif  value   ==0 then
        dispatch_action(nil,Keys.iCommandPlaneRadarRight)        
        end
    end 
    


  
    if command == device_commands.CLIC_EMERGENCY_BRAKES_ON and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneWheelBrakeOn)
        --print_message_to_user("Emergency Brakes\nEngaged")
        CLIC_EMERGENCY_BRAKES:set(1)
        
    end
    if command == device_commands.CLIC_EMERGENCY_BRAKES_OFF and value == 1 then 
        dispatch_action(nil,Keys.iCommandPlaneWheelBrakeOff)
        --print_message_to_user("Emergency Brakes\nDisengaged")
        CLIC_EMERGENCY_BRAKES:set(0)
    end
    
    if command == device_commands.CLIC_LA and value == 1 then
        dispatch_action(nil,Keys.iCommandPlaneLaunchPermissionOverride)
        --print_message_to_user("Launch Permission Override")
    end
    --F-15C Specifics
    if aircraft=="F-15C" then

                if  command     ==  device_commands.CLIC_CTM_F15        and value == 1 then 
                    dispatch_action(nil,CMD_ONOFF)     
                        --print_message_to_user("CTM_F15")  
                end
                if  command  == device_commands.CLIC_COL_LIGHTS     and 
                    value    == 1                                   then
                                dispatch_action(nil,Keys.iCommandPlaneAntiCollisionLights)              
                end
                if command == device_commands.CLIC_TAKEOFFTRIMF15  then
                    if      value == 1 then
                            dispatch_action(nil,Keys.iCommandPlaneTrimOn)
                    elseif  value == 0 then
                            dispatch_action(nil,Keys.iCommandPlaneTrimOff)
                    end
                        
                end
                
                if command == device_commands.CLIC_HUD_COLOR_F15  then
                    dispatch_action(nil,Keys.iCommandBrightnessILS)              
                end
                if command == device_commands.CLIC_COCKPITLIGHT_F15    then  
                dispatch_action(nil,Keys.iCommandPlaneCockpitIllumination) 
                end
                if command == device_commands.CLIC_FIRE and value == 1 then
                    dispatch_action(nil,Keys.iCommandPlanePickleOn)
                else
                    dispatch_action(nil,Keys.iCommandPlanePickleOff)
                end

                if command == device_commands.CLIC_LANDING_LIGHTS_F15 and value == 1 then
                    dispatch_action(nil,Keys.iCommandPlaneHeadLightOnOff)   
                end  

                if command ==  device_commands.CLIC_BINGO then
                    bingo_timer = 0.25

                    if  value ==-1  then 
                        dispatch_action(0,Keys.iCommandPlaneFSQuantityIndicatorSelectorINT,-1)   
                    elseif  value ==1  then
                        dispatch_action(0,Keys.iCommandPlaneFSQuantityIndicatorSelectorINT,1) 
                    end
                end
                
            end
            -- Master Combat Mode Controls
            -- To be reworked to implement the Navigation mod which has two sub mods, which causes problems.
                if command == device_commands.CLIC_MODE_F15  and  value >0 then
                    mastermodeF15 = mastermodeF15 +1
                    
                elseif  command == device_commands.CLIC_MODE_F15  and  value <0 then
                    mastermodeF15 = mastermodeF15 -1
                    
                end
                if command == device_commands.CLIC_MODE_F15 then
                    if          mastermodeF15 == 2 then
                        dispatch_action(nil,Keys.iCommandPlaneModeBVR)
                        elseif  mastermodeF15 == 3 then
                        dispatch_action(nil,Keys.iCommandPlaneModeVS)
                        elseif  mastermodeF15 == 4 then
                        dispatch_action(nil,Keys.iCommandPlaneModeBore)
                        elseif  mastermodeF15 == 5 then
                        dispatch_action(nil,Keys.iCommandPlaneModeFI0)
                    end 
                mastermodeF15 = reset_mastermodeF15(mastermodeF15)
                end
           
            

                     
            
    
    
        
    
            --Radar Controls
                if command == device_commands.CLIC_ZOOM_F15 and value >0 then
                    dispatch_action(nil,Keys.iCommandPlaneZoomIn)
                elseif command == device_commands.CLIC_ZOOM_F15 and  value <0 then
                    dispatch_action(nil,Keys.iCommandPlaneZoomOut) 
                end
                if command == device_commands.CLIC_RADAR_FREQ_F15 then
                    dispatch_action(nil,Keys.iCommandPlaneChangeRadarPRF)
                end
                if command == device_commands.CLIC_RADAR_ON_OFF_F15  then  
                    dispatch_action(nil,Keys.iCommandPlaneRadarOnOff) 
                end
                if command == device_commands.CLIC_RADAR_AZ and value >0 then

                    radarScanAreaf15 = radarScanAreaf15 +1
                    
                elseif command == device_commands.CLIC_RADAR_AZ and  value <0 then
                    radarScanAreaf15 = radarScanAreaf15 -1
                     
                end
                if command == device_commands.CLIC_RADAR_AZ then
                    if      radarScanAreaf15    ==  1 then
                        dispatch_action(nil,Keys.iCommandIncreaseRadarScanArea)                 
                    elseif  radarScanAreaf15    ==  0 then
                        dispatch_action(nil,Keys.iCommandDecreaseRadarScanArea) 
                    end
                end
            radarScanAreaf15 = reset_radarScanAreaf15(radarScanAreaf15)
            
    end


 
    





function update()
--print_message_to_user(CTM_F15:get())
    -- DIAGNOSTIC (yaw toggle, 2026-11-26): log every change of F117_TRIM_YAW. Globals, not locals: upvalue limit.
    F117_YAW_DBG_T = (F117_YAW_DBG_T or 0) + update_time_step
    F117_YAW_DBG_V = get_param_handle("F117_TRIM_YAW"):get()
    if F117_YAW_DBG_V ~= F117_YAW_DBG_LAST and log and log.write then
        log.write("F117", log.INFO, string.format("TRIM YAW param now %s at t=%.2f", tostring(F117_YAW_DBG_V), F117_YAW_DBG_T))
        F117_YAW_DBG_LAST = F117_YAW_DBG_V
    end
    if null_timer > 0 then
        null_timer = null_timer - update_time_step
        if null_timer <= 0 then
            null_timer = 0
        end
    end
    if selecter_timer > 0 then
        selecter_timer = selecter_timer - update_time_step
        if selecter_timer <= 0 then
            selecter_timer = 0
            dispatch_action(nil,Keys.iCommandSelecterStop)
        end
    end
    if planeradar_timer > 0 then
        planeradar_timer = planeradar_timer - update_time_step
        if planeradar_timer <= 0 then
            planeradar_timer = 0
            dispatch_action(nil,Keys.iCommandPlaneRadarStop)
        end
    end
    if bingo_timer > 0 then
        bingo_timer = bingo_timer - update_time_step
        if bingo_timer <= 0 then
            bingo_timer = 0
            dispatch_action(0,Keys.iCommandPlaneFSQuantityIndicatorSelectorINT,0) 

        end
    end

end

need_to_be_closed = false -- close lua state after initialization


