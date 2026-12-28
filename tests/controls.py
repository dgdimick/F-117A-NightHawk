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


sim_start = source.index("BX.SIM_MARK,")
cdu.execute(source[sim_start:source.index("function BX.mp_update",sim_start)])
handler_start = source.index("function SetCommand(command, value)")
branch_start = source.index("if command >= BX.SIM_MARK",handler_start)
cdu.execute("function sim_press(command, value)\n" +
            source[branch_start:source.index("\n\tend",branch_start)+5] + "\nend")
bx.main_on = True
bx.MP = cdu.table()
assert all(any(b.down == cmd for b in buttons.values())
           for cmd in (12026,12027,12028))


def shortcut(command):
    cdu.globals().sim_press(command,1)
    cdu.globals().sim_press(command,0)


def click_test():
    shortcut(12028)


mouse.dispatch_action = lambda dev, cmd, *args: bx.cdu_cmd(cmd, 1)
state.sp[1] = cdu.table(lat=34.5, lon=-106.5, alt=1500)
bx.cdu_cmd(12014, 1)  # start an altitude entry
bx.cdu_cmd(12012, 1)
bx.cdu_cmd(12013, 1)
original = display(0.2)
assert len(original) == 176 and 0 < sum(original.values()) < 176
mouse.SetCommand(key, 1)
mouse.SetCommand(key, 0)
assert display() == original and bx.CDUD.test_t is None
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

# The unassigned selector position must not invoke a simulator shortcut.
state.knob = 8
bx.cdu_key(25)
assert state.knob == 9 and sum(display(0.2).values()) == 0
assert state.ent.buf == "123" and state.sel == 1 and state.sp[1].alt == 1500
print("AUX 2 remains blank, BIT key leaves pending data intact")

# Exercise the actual mode panel mappings, click forwarding and CDU device together.
mp_start = source.index("BX.MP = {")
cdu.execute(source[mp_start:source.index("\nend",mp_start)+4])
cdu.globals().get_param_handle = mouse.get_param_handle
bx.main_on = True
mode_start = source.index("if command >= BX.MP.CMD0")
cdu.execute("function panel_press(command, value)\n" +
            source[mode_start:source.index("\n\tend",mode_start)+5] + "\nend")
mouse.dispatch_action = lambda dev, cmd, *args: cdu.globals().panel_press(cmd, 1)


def mp(point):
    cmd = panel.elements["PNT_MP_" + point].action[1]
    mouse.SetCommand(cmd, 1)
    mouse.SetCommand(cmd, 0)


state.ent = None
state.knob = 6
publish = screen.__setitem__
mp("T6")
mp("B6")
assert bx.MP.record is None and bx.MP.elapsed is None
mp("T3")
assert get("F117_OPEN_STEER") == 1 and state.ent.field == 1
stores.update()
assert get("F117_MFD_PAGE_L") == 9 and get("F117_OPEN_STEER") == 0
bx.cdu_publish(publish,0.02)
assert screen["F117_SP_EDIT"] == 1 and screen["F117_SP_FIELD"] == 1
assert screen["F117_SP_R1_ACT"] == 1 and screen["F117_SP_ALT_SET"] == 1
# N 35 00, retain longitude. The bridge should still report the saved latitude.
for k in (13,14,16,22,22,23,23):
    bx.cdu_key(k)
assert state.ent.field == 3
bx.cdu_publish(publish,0.02)
assert screen["F117_SPD1_LAT"] == 34.5 and state.edit.lat == 35
bx.cdu_key(21)
assert state.sp[1].lat == 34.5 and state.ent is None and state.edit is None
mp("T3")
for k in (23,23,12,13,22,22,23):
    bx.cdu_key(k)
assert abs(state.sp[1].alt-1200*0.3048)<1e-6 and state.sp[1].lon == -106.5
mp("T3")
bx.cdu_key(23)
bx.cdu_key(23)
bx.cdu_key(23)
assert state.sp[1].lat == 34.5 and state.sp[1].lon == -106.5
print("EDIT routing, retained coordinates, draft isolation, cancel and altitude save passed")

shortcut(12026)
assert bx.MP.record == -1 and state.sp[2] is None
for cmd, v in [(12040,35*60000),(12041,-105*60000),(12042,1200)]:
    bx.cdu_cmd(cmd,v)
shortcut(12026)
assert bx.MP.record == 2 and state.sel == 1
assert (state.sp[2].lat,state.sp[2].lon,state.sp[2].alt)==(35,-105,1200)
assert state.sp[1].lat == 34.5
bx.mp_update(publish,0.01)
assert screen["F117_REC_RESULT"] == 2
bx.mp_update(publish,3)
assert screen["F117_REC_RESULT"] == -2
bx.cdu_publish(publish,4)
shortcut(12026)
assert bx.MP.record == -1 and state.sp[3] is None
bx.cdu_cmd(12042,1200)
for i in range(3,21):
    shortcut(12026)
    assert bx.MP.record == i
shortcut(12026)
assert bx.MP.record == 0 and state.sel == 1 and state.sp[1].lat == 34.5
print("Simulator mark empty slot, coordinates, altitude, feedback, stale feed and full list passed")

shortcut(12027)
bx.mp_update(publish,3661.5)
assert [screen["F117_TM_"+k] for k in ("STATE","H","M","S")] == [1,1,1,1]
shortcut(12027)
bx.mp_update(publish,10)
assert screen["F117_TM_STATE"] == 2 and screen["F117_TM_S"] == 1
shortcut(12027)
bx.mp_update(publish,0.02)
assert all(screen["F117_TM_"+k] == 0 for k in ("STATE","H","M","S"))
bx.main_on = False
shortcut(12027)
assert not bx.MP.running
print("Simulator clock running, hour rollover, stop, reset and power gate passed")

for side in ("L", "R"):
    mfd = LuaRuntime()
    mfd.globals().MFD_SIDE = side
    mfd.execute("""
        LockOn_Options={script_path="Cockpit/Scripts/",common_script_path=""}
        local real_dofile = dofile
        function dofile(f)
            if f=="elements_defs.lua" then return end
            if f:match("indicator/page.lua$") then return end
            return real_dofile(f)
        end
        function SetScale() end
        function GetScale() return 1 end
        function MakeMaterial() return "mat" end
        function MakeFont() return "font" end
        function CreateElement(kind) return {class=kind} end
        nodes={}
        function Add(e) nodes[e.name]=e end
    """)
    mfd.execute(Path(g,"STORES/indicator/page.lua").read_bytes())
    keys = {e.element_params[1] for e in mfd.globals().nodes.values() if e.element_params}
    assert {"F117_SP_EDIT","F117_REC_RESULT","F117_TM_H","F117_TM_M","F117_TM_S","F117_TM_STATE"} <= keys
print("Both MFD indicator trees include EDIT, record feedback and stopwatch")

# Right and left clicks must remain independent, with no duplicate press on release.
center = panel.elements["PNT_POD_CENTER"].action
assert center[1] == 11416 and center[2] is None
routed = []
mouse.dispatch_action = lambda dev, cmd, *args: routed.append(cmd)
for action in (center[1],):
    mouse.SetCommand(action, 1)
    mouse.SetCommand(action, 0)
assert routed == [11416]
assert any(b.down == 11409 for b in buttons.values())
keyboard = profile.execute(Path("Input/F-117A/keyboard/default.lua").read_bytes()).keyCommands
bindings_tv = [b for b in keyboard.values() if b.down == 11409]
assert all(any(b.down == cmd for b in keyboard.values()) for cmd in (12026,12027,12028))
assert all(any(b.down == cmd for b in keyboard.values()) for cmd in (12026, 12027, 12028))
assert len(bindings_tv) == 1
combo = bindings_tv[0].combos[1]
assert combo.key == "T" and set(combo.reformers.values()) == {"RCtrl","RShift"}
print("Center TV recenter-only switch, button release, keyboard shortcut and joystick command passed")
