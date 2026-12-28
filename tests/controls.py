"""Run from this folder with python and lupa. DCS devices have separate Lua states."""
import os
from pathlib import Path
from lupa.lua51 import LuaRuntime

os.chdir(Path(__file__).resolve().parents[1] / "Mods/Aircraft/F-117A NightHawk")
params = {}


class Handle:
    def __init__(self):
        self.value = 0

    def get(self):
        return self.value

    def set(self, value):
        self.value = value


def device(folder, script):
    lua = LuaRuntime()
    lua.globals().get_param_handle = lambda name: params.setdefault(name, Handle())
    lua.globals().path = folder + "/"
    lua.execute("""
        LockOn_Options={script_path=path,common_script_path=''}
        function get_aircraft_type() return 'F-117A' end
        function make_default_activity() end
        function get_base_data() return {} end
        listened = {}
        function GetSelf() return {listen_command=function(self,id) listened[id]=true end} end
        class_type=setmetatable({}, {__index=function(t,k) return k end})
        package.preload.i_18n=function() return {translate=function(s) return s end} end
    """)
    lua.execute(Path(folder,script).read_bytes())
    return lua.globals()


def get(key):
    return params[key].get()


c = "Clickable/Cockpit/Scripts"
g = "Cockpit/Scripts"
stores = device(g, "STORES/stores.lua")
panel = device(c, "clickabledata.lua")
mouse = device(c, "SYSTEMS/clickable.lua")

stores.post_initialize()
knob = panel.elements["PNT_FUEL_BINGO"].action


def forward(device, command, *args):
    assert device is None and stores.listened[command], command
    stores.SetCommand(command, args[0] if args else 1)


mouse.dispatch_action = forward


def turn(control, value=1):
    mouse.SetCommand(knob[control], value)


def press(side, button):
    cmd = stores.MFD_OSB_CMD[side]+button-1
    assert stores.listened[cmd]
    stores.SetCommand(cmd, 1)


assert get("F117_BINGO_LB") == 3000
turn(1)
assert get("F117_BINGO_LB") == 2500
turn(2)
assert get("F117_BINGO_LB") == 3000
turn(3, 0.12)
turn(3, 0)
turn(2, 0)
assert get("F117_BINGO_LB") == 3500
turn(3, -0.1)
for _ in range(30):
    turn(1)
assert get("F117_BINGO_LB") == 500
for _ in range(30):
    turn(2)
assert get("F117_BINGO_LB") == 13000
for side in ("L","R"):
    press(side,13)
    press(side,19)
    press(side,4)
    assert get("F117_BINGO_LB") == 12500
    press(side,5)
    assert get("F117_BINGO_LB") == 13000
    stores.FUEL.used = 1200
    press(side,6)
    assert stores.FUEL.used == 0
    assert get("F117_BINGO_LB") == 13000
print("Bingo knob, wheel, release, stops and both FUEL pages passed")

# Run the actual analog gauge update with shared DCS-style parameters.
sys_lua = LuaRuntime()
sys_lua.globals().get_param_handle = mouse.get_param_handle
sys_lua.execute("""
    BX = {gmin=1, gmax=1, lox=5, cmd_sw={}, cmd_last={}, cmd_still={}}
    update_time_step = 0.02
    speed = 150
    function read(name) return name == "getIndicatedAirSpeed" and speed or 0 end
    function get_aircraft_draw_argument_value() return 0 end
    function clamp(x,min,max) return math.max(min,math.min(max,x)) end
    function set(name,value) get_param_handle(name):set(value) end
    function BX.digits() end
""")
source = Path(g,"SYSTEM/ext_sys.lua").read_bytes().decode("latin1")
for start in ("BX.g_reset =", "function BX.bingo_lbs()", "function BX.f117_cockpit("):
    i = source.index(start)
    end = source.index("\n",i) if start.endswith("=") else source.index("\nend",i)+4
    sys_lua.execute(source[i:end])
system = sys_lua.globals()
assert system.BX.bingo_lbs() == 13000
turn(1)
assert system.BX.bingo_lbs() == 12500


def sample(g_load):
    system.BX.f117_cockpit(0,0,0,0,0,0,6000,g_load,1000)
    return get("F117_G_MIN"),get("F117_G_MAX")


for side in ("L", "R"):
    assert sample(4) == (1,4)
    assert sample(-1) == (-1,4)
    press(side,6)  # FUEL RST
    assert sample(1) == (-1,4)
    press(side,13)
    press(side,17)
    stores.FLT.pk_g, stores.FLT.pk_aoa = 4, 9
    press(side,6)
    assert stores.FLT.pk_g is None and stores.FLT.pk_aoa is None
    assert sample(1.25) == (1.25,1.25)
    assert sample(2) == (1.25,2)
    assert sample(1) == (1,2)
    system.speed = 0
    assert sample(1) == (1,1)
    system.speed = 150
    press(side,13)
    press(side,19)
print("Both FLIGHT resets, peak capture, ground reset and shared warning threshold passed")
