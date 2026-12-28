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

# Resolve commands from the completed joystick profile after filtering and renaming.
profile = LuaRuntime()
profile.execute("""
    function external_profile() return {keyCommands={}, axisCommands={}} end
    function defaultDeviceAssignmentFor() return {} end
    -- Supply distinct stand-ins for the stock DCS commands filtered by the profile.
    setmetatable(_G, {__index=function(_, k)
        if k:match("^iCommand") then return k end
    end})
    function _(name) return name end
    function join(t,rows) for _,row in ipairs(rows) do table.insert(t,row) end end
""")
buttons = profile.execute(Path("Input/F-117A/joystick/default.lua").read_bytes()).keyCommands
bindings = {b.name:b.down for b in buttons.values() if b.category == "Instruments"}
assert len(bindings) == 3


def joystick(name):
    cmd = bindings[name]
    assert stores.listened[cmd]
    stores.SetCommand(cmd, 1)
    stores.SetCommand(cmd, 0)


joystick("Bingo Fuel - Decrease 500 lb")
assert get("F117_BINGO_LB") == 12000
joystick("Bingo Fuel - Increase 500 lb")
assert get("F117_BINGO_LB") == 12500
assert sample(3) == (1,3)
assert sample(-0.5) == (-0.5,3)
stores.FLT.pk_g, stores.FLT.pk_aoa = 3, 8
joystick("G-Meter - Reset Peaks (FLIGHT RST)")
assert stores.FLT.pk_g is None and stores.FLT.pk_aoa is None
assert sample(1.1) == (1.1,1.1)
assert sample(2) == (1.1,2)
print("Joystick profile and all three command routes passed")

# Exercise the real caution-panel block with a powered/unpowered test cockpit.
i = source.index("BX.OXY_LOW_L =")
sys_lua.execute(source[i:source.index("\n",i)])
i = source.index("local cell = {}")
j = source.index('\n\tend',source.index('set("F117_CAUT_CELL_"',i))
sys_lua.execute("""
    BX.APU = {on=true}
    BX.EGT_WARN, BX.LIMIT_MACH = 900, 1
    fuel_lbs, FUEL_LOW_LBS, hyd_pc1, hyd_pc2 = 6000, 1000, 3000, 3000
    ftit_l, ftit_r, oil_l, oil_r, mach = 0, 0, 30, 30, 0
    function panel_step(have_power, test)
        BX.lamp_test = test
""" + source[i:j] + "\nend")
for level, power, test, expected in (
    (5, True, 0, 0), (1.01, True, 0, 0), (1, True, 0, 1),
    (0, True, 0, 1), (0, False, 0, 0), (5, True, 1, 1),
    (5, False, 1, 0), (5, True, 0, 0),
):
    system.BX.lox = level
    system.panel_step(power, test)
    assert get("F117_CAUT_CELL_17") == expected
print("OXY LOW threshold, lamp test, power and recovery passed")

# Use the real CDU keypad, digit encoder and display cache in a separate Lua device.
cdu = LuaRuntime()
cdu.execute("""
    BX = {}
    dev = {listen_command = function() end}
    function get_param_handle() return {get=function() return 0 end} end
""")
cdu.execute(source[source.index("BX.CDU = {"):source.index("BX.LT_TEST ")])
bx = cdu.globals().BX
state = bx.CDU
screen = {}
info = cdu.table(dt=0.02, batt=True, hdg=87, tas=370, alt=5120)
key = panel.elements["PNT_CDU_K8"].action[1]
assert key == 12008


def display(dt=0.02):
    info.dt = dt
    bx.cdud_publish(screen.__setitem__, info)
    return {k:v for k,v in screen.items() if k != "F117_CDUD_GHOST"}


def click_test():
    mouse.SetCommand(key, 1)
    mouse.SetCommand(key, 0)


mouse.dispatch_action = lambda dev, cmd, *args: bx.cdu_cmd(cmd, 1)
state.sp[1] = cdu.table(lat=34.5, lon=-106.5, alt=1500)
bx.cdu_cmd(12014, 1)  # start an altitude entry
bx.cdu_cmd(12012, 1)
bx.cdu_cmd(12013, 1)
original = display(0.2)
assert len(original) == 176 and 0 < sum(original.values()) < 176
click_test()
assert sum(display().values()) == 176
assert sum(display(2.9).values()) == 176
assert display(0.1) == original
assert state.ent.buf == "12" and state.sp[1].alt == 1500 and state.sel == 1
click_test()
assert sum(display().values()) == 176
click_test()
assert display() == original
click_test()
bx.cdu_cmd(12014, 1)
assert state.ent.buf == "123" and sum(display().values()) < 176
state.alt_show = 2
click_test()
assert sum(display().values()) == 176 and state.alt_show == 2
info.batt = False
assert sum(display().values()) == 0
info.batt = True
assert display(0.2) != original and bx.CDUD.test_t is None
state.knob = 0
click_test()
assert sum(display().values()) == 0 and bx.CDUD.test_t is None
state.knob = 1
click_test()
assert sum(display().values()) == 176
bx.cdu_cmd(12025, 1)
assert state.knob == 2 and sum(display().values()) == 0
print("CDU display test: all 176 segments, timeout, cancel, entry, knob and power passed")
