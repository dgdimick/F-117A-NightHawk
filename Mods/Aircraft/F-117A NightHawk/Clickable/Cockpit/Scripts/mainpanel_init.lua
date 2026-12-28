dofile(LockOn_Options.script_path.."f117_alias.lua") -- F-117A -> F-15C
dofile(LockOn_Options.script_path.."dump.lua")
local  aircraft = get_aircraft_type()

if      aircraft=="Su-27"or aircraft=="J-11A"   then
    shape_name		   = "SU-27-CLICKABLE"
elseif  aircraft=="Su-33"                       then
    shape_name		   = "SU-33-CLICKABLE"
elseif  aircraft=="Su-25T"                       then
    shape_name		   = "SU-25T-CLICKABLE"
elseif  aircraft=="Su-25"                       then
    shape_name		   = "SU-25-CLICKABLE"
elseif  aircraft=="MiG-29A"or aircraft=="MiG-29G"or aircraft=="MiG-29S"      then
    shape_name		   = "MIG-29-CLICKABLE"
elseif  aircraft=="A-10A"                       then
    shape_name		   = "A-10A-CLICKABLE"
elseif  aircraft=="VSN_MirageIIIC"                       then
    shape_name		   = "F-117A-CLICKABLE"
elseif  aircraft=="VSN_MirageIIIS"                       then
    shape_name		   = "F-117A-CLICKABLE"
elseif  aircraft=="F-15C"                       then
    -- F-117A (aliased to F-15C): click spots for the F-117 cockpit model (Shapes/F-117-CLICKABLE.edm,
    -- built 2026-11-19). The old F-15C pit's overlay is still in Shapes/F-117A-CLICKABLE.edm.
    shape_name		   = "F-117-CLICKABLE"
end



local controllers = LoRegisterPanelControls()

THROTTLE_L_PNTS						= CreateGauge("parameter")
THROTTLE_L_PNTS.arg_number			= 780   -- F-117A: was 1 (clashed with cockpit args)
THROTTLE_L_PNTS.input				= {0,1}
THROTTLE_L_PNTS.output				= {-1,0}
THROTTLE_L_PNTS.parameter_name		= "BASE_SENSOR_LEFT_THROTTLE_POS"

THROTTLE_R_PNTS						= CreateGauge("parameter")
THROTTLE_R_PNTS.arg_number			= 781   -- F-117A: was 2 (clashed with cockpit args)
THROTTLE_R_PNTS.input				= {0,1}
THROTTLE_R_PNTS.output				= {-1,0}
THROTTLE_R_PNTS.parameter_name		= "BASE_SENSOR_RIGHT_THROTTLE_POS"


STICK_PITCH_PNTS						= CreateGauge("parameter")
STICK_PITCH_PNTS.arg_number			= 782   -- F-117A: was 3 (clashed with cockpit args)
STICK_PITCH_PNTS.input				= {-1,1}
STICK_PITCH_PNTS.output				= {-1,1}
STICK_PITCH_PNTS.parameter_name		= "BASE_SENSOR_STICK_PITCH_NORMED"

STICK_ROLL_PNTS						= CreateGauge("parameter")
STICK_ROLL_PNTS.arg_number			= 783   -- F-117A: was 4 (clashed with cockpit args)
STICK_ROLL_PNTS.input				= {-1,1}
STICK_ROLL_PNTS.output				= {-1,1}
STICK_ROLL_PNTS.parameter_name		= "BASE_SENSOR_STICK_ROLL_NORMED"

CANOPY_PNTS						    = CreateGauge("parameter")
CANOPY_PNTS.arg_number			    = 784   -- F-117A: was 5 (clashed with cockpit args)
CANOPY_PNTS.input				    = {-1,1}
CANOPY_PNTS.output				    = {-1,1}
CANOPY_PNTS.parameter_name		    = "BASE_SENSOR_CANOPY_POS"

GEARLEVER_PNTS						= CreateGauge("parameter")
GEARLEVER_PNTS.arg_number			= 785   -- F-117A: was 6 (clashed with cockpit args)
GEARLEVER_PNTS.input				= {0,1}
GEARLEVER_PNTS.output				= {100,-100} 
GEARLEVER_PNTS.parameter_name		= "BASE_SENSOR_GEAR_HANDLE"

CANOPYLEVER_PNTS						= CreateGauge("parameter")
CANOPYLEVER_PNTS.arg_number			= 786   -- F-117A: was 7 (clashed with cockpit args)
CANOPYLEVER_PNTS.input				= {-1,1}
CANOPYLEVER_PNTS.output				= {-1,1}
CANOPYLEVER_PNTS.parameter_name		= "CANOPYLEVER_PNTS"

if  aircraft=="F-15C"                       then
    THROTTLE_R_PNTS						= CreateGauge("parameter")
    THROTTLE_R_PNTS.arg_number			= 781   -- F-117A: was 2 (clashed with cockpit args)
    THROTTLE_R_PNTS.input				= {-1,1}
    THROTTLE_R_PNTS.output				= {-1,1}
    THROTTLE_R_PNTS.parameter_name		= "BASE_SENSOR_RIGHT_THROTTLE_POS"

    PSI_CABIN                           = CreateGauge("parameter")
    PSI_CABIN.arg_number                = 114
    PSI_CABIN.input                     = {-1.0, 1.0}
    PSI_CABIN.output                    = {-1.0, 1.0}
    PSI_CABIN.parameter_name            = "PSI_CABIN"

    PSI_OXY                             = CreateGauge("parameter")
    PSI_OXY.arg_number                  = 363
    PSI_OXY.input                       = {-1.0, 1.0}
    PSI_OXY.output                      = {-1.0, 1.0}
    PSI_OXY.parameter_name              = "PSI_OXY"
    
    LIQUID_OXY                          = CreateGauge("parameter")
    LIQUID_OXY.arg_number               = 376
    LIQUID_OXY.input                    = {-1.0, 1.0}
    LIQUID_OXY.output                   = {-1.0, 1.0}
    LIQUID_OXY.parameter_name           = "LIQUID_OXY"


end





--[[
BASE_SENSOR_RADALT:5424.042480\
BASE_SENSOR_NOSE_GEAR_UP:1.000000\
BASE_SENSOR_AOS:0.000000\
BASE_SENSOR_STICK_PITCH_NORMED:0.044524\
BASE_SENSOR_BAROALT:6174.404297\
BASE_SENSOR_AOA:0.038323\
BASE_SENSOR_IAS:188.135193\
BASE_SENSOR_VERTICAL_SPEED:0.000000\
BASE_SENSOR_TAS:256.944458\
BASE_SENSOR_FLAPS_POS:0.000000\
BASE_SENSOR_HELI_CORRECTION:0.000000\
BASE_SENSOR_VERTICAL_ACCEL:1.000000\
BASE_SENSOR_LEFT_THROTTLE_RAW_CONTROL:0.000000\
BASE_SENSOR_MACH:0.812169\
BASE_SENSOR_LEFT_GEAR_UP:1.000000\
BASE_SENSOR_HORIZONTAL_ACCEL:0.000000\
EJECTION_BLOCKED_0:0.000000\
BASE_SENSOR_LATERAL_ACCEL:0.000000\
BASE_SENSOR_ROLL_RATE:0.000000\
BASE_SENSOR_YAW_RATE:0.000000\
BASE_SENSOR_PROPELLER_RPM:0.000000\
BASE_SENSOR_PITCH_RATE:0.000000\
BASE_SENSOR_LEFT_ENGINE_TEMP_BEFORE_TURBINE:320.000000\
BASE_SENSOR_LEFT_ENGINE_FUEL_CONSUPMTION:0.000000\
BASE_SENSOR_LEFT_THROTTLE_POS:0.000000\
BASE_SENSOR_WOW_NOSE_GEAR:0.000000\
BASE_SENSOR_ROLL:-0.000000\
BASE_SENSOR_MAG_HEADING:3.773644\
BASE_SENSOR_LEFT_GEAR_DOWN:0.000000\
BASE_SENSOR_HEADING:2.395708\
BASE_SENSOR_FUEL_TOTAL:6580.000000\
BASE_SENSOR_SPEED_BRAKE_POS:0.000000\
BASE_SENSOR_GEAR_HANDLE:0.000000\
BASE_SENSOR_NOSE_GEAR_DOWN:0.000000\
EJECTION_INITIATED_0:-1.000000\
BASE_SENSOR_RIGHT_ENGINE_FAN_RPM:70.000008\
BASE_SENSOR_WOW_LEFT_GEAR:0.000000\
BASE_SENSOR_WOW_RIGHT_GEAR:0.000000\
BASE_SENSOR_RIGHT_GEAR_DOWN:0.000000\
BASE_SENSOR_RIGHT_GEAR_UP:1.000000\
BASE_SENSOR_ALTIMETER_ATMO_PRESSURE_HG:0.000000\
BASE_SENSOR_STICK_ROLL_POS:4.452443\
BASE_SENSOR_STICK_PITCH_POS:0.000000\
BASE_SENSOR_RIGHT_ENGINE_RPM:70.000008\
BASE_SENSOR_RUDDER_POS:0.000000\
BASE_SENSOR_HELI_COLLECTIVE:0.000000\
BASE_SENSOR_CANOPY_POS:0.000000\
BASE_SENSOR_RIGHT_ENGINE_TEMP_BEFORE_TURBINE:320.000000\
BASE_SENSOR_RIGHT_ENGINE_FUEL_CONSUMPTION:0.000000\
BASE_SENSOR_CANOPY_STATE:0.000000\
BASE_SENSOR_FLAPS_RETRACTED:1.000000\
BASE_SENSOR_STICK_ROLL_NORMED:0.000000\
BASE_SENSOR_RUDDER_NORMED:0.000000\
BASE_SENSOR_PROPELLER_PITCH:0.000000\
BASE_SENSOR_RELATIVE_TORQUE:0.000000\
BASE_SENSOR_PROPELLER_TILT:0.000000\
BASE_SENSOR_LEFT_ENGINE_RPM:70.000008\
BASE_SENSOR_LEFT_ENGINE_FAN_RPM:70.000008\
BASE_SENSOR_RIGHT_THROTTLE_POS:0.000000\
BASE_SENSOR_RIGHT_THROTTLE_RAW_CONTROL:0.000000\

]]
need_to_be_closed  = true -- close lua state after initialization

