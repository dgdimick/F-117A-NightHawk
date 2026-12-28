"""Exercise the real IRADS update and center display in a stub DCS cockpit."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

mod = Path(__file__).resolve().parents[1] / "Mods/Aircraft/F-117A NightHawk"
scripts = mod / "Cockpit/Scripts"
source = (scripts / "SYSTEM/ext_sys.lua").read_bytes().decode("latin1")
model = (mod / "Cockpit/Shape/Cockpit_F-117A.EDM").read_bytes()
device = (scripts / "device_init.lua").read_text(encoding="latin1")
lua = LuaRuntime()
env = lua.globals()
env.path = scripts.as_posix() + "/"
lua.execute("""
    LockOn_Options = {script_path=path, common_script_path=""}
    indicators = {}
    function dofile() end
    indicator_types = {COMMON=1}
    render_purpose = {GENERAL=1}
    FOV = 1
    function SetScale(s) assert(s == FOV) end
    function MakeFont(face, color) return color end
    function MakeMaterial(tex, color) return color end
    function CreateElement(kind) return {} end
    nodes = {}
    function Add(e) nodes[e.name] = e end

    BX = {GND={ok=false}, gen_pwr=false, main_on=true}
    function BX.irads_flush() end
    dev = {listen_command=function(self,c) self[c]=true end}
    function send_cmd(c) end
    CMD_EOS=87
    function get_param_handle() return {get=function() return 0 end} end
    update_time_step, elec_switch, gen_online = 0.02, true, true
    params = {}
    function set(name, value) params[name] = value end
""")
i = device.index("local TV_SCREEN =")
lua.execute(device[i:device.index("\n",device.index("indicators[",i))])
indicator = env.indicators[1]
assert indicator[1] == "ccIndicator"
for connector in indicator[4][1].values():
    assert connector.startswith("MFD-PLASHKA-") and connector.encode() in model
lua.execute(Path(indicator[2]).read_bytes())
lua.execute(Path(env.page_subsets[env.pages[env.init_pageID][1]]).read_bytes())
i = source.index("BX.IRADS = {")
lua.execute(source[i:source.index("\nfor c in pairs(BX.IRADS.CMD)",i)])
i = source.index("\t\tlocal W = BX.IRADS\n", source.index("-- IRADS knobs and status lamps"))
lua.execute("function tick()\n"+source[i:source.index("\n\tend",i)]+"\nend")
pod = env.BX.IRADS.FLIR


# Use the aircraft's native knob logic and its Night TV input handler.
i = source.index("function BX.irads_on(")
lua.execute(source[i:source.index("function BX.irads_flush()",i)])
i = source.index("function SetCommand(command, value)")
j = source.index("\n\tend",source.index("if command == BX.IRADS.TV_NIGHT",i))
lua.execute(source[i:j+5] + "\nend")
assert env.dev[393] and env.BX.IRADS.TV_NIGHT == 393
env.BX.ag_mode = True


def draw(steps=1):
    for _ in range(steps):
        env.tick()
    visible = {}
    for name, e in env.nodes.items():
        v = env.params[e.element_params[1]]
        _, _, lo, hi = list(e.controllers[1].values())
        if lo < v < hi:
            visible[name] = e.formats[1] % v if e.formats else e.value
    return visible


off = {"F117_TV_OFF_LABEL":"CAM OFF"}
stby = {"F117_TV_STBY_LABEL":"CAM STBY"}
assert draw(151) == off
env.SetCommand(393, 1)  # ignore the action with the camera off
env.BX.IRADS.DLIR.pos = 1
assert draw() == off
pod.pos = 1
assert draw()["F117_TV_COUNT"] == "00:45"
for second in range(44,0,-1):
    symbols = draw(50)
    assert symbols == {**stby, "F117_TV_WARM":"FLIR WARM UP", "F117_TV_COUNT":f"00:{second:02}"}
    assert env.params.F117_FLIR_LAMP_G == 0
assert draw(49) == {**stby, "F117_TV_READY_TEXT":"READY", "F117_TV_READY_LIGHT":None}
assert env.params.F117_FLIR_LAMP_G == 1


def turn(direction):
    env.BX.irads_turn("FLIR",direction)
    return draw()


ir = {"F117_TV_IR_LABEL":"CAM IR"}
lsr = {"F117_TV_IR_LSR_LABEL":"CAM IR/LSR"}
night = {"F117_TV_NIGHT_LABEL":"NIGHT TV"}
assert turn(1) == ir
env.SetCommand(393, 1)
env.SetCommand(393, 0)
assert draw() == {**ir, **night}
assert turn(1) == {**lsr, **night}
env.SetCommand(393, 1)
assert draw() == lsr
env.SetCommand(393, 1)
assert turn(-1) == {**ir, **night}
assert "F117_TV_READY_LIGHT" in turn(-1)
assert turn(-1) == off
assert "F117_TV_READY_LIGHT" in turn(1)
assert turn(1) == ir
env.BX.main_on = False
assert draw() == {}
env.BX.main_on = True
assert draw() == ir
assert "F117_TV_READY_LIGHT" in turn(-1)
env.gen_online = False
assert draw()["F117_TV_COUNT"] == "00:45"
draw(500)
pod.pos = 0
assert draw(100) == off
pod.pos = 1
assert draw()["F117_TV_COUNT"] == "00:35"
assert turn(1)["F117_TV_COUNT"] == "00:35" and pod.pos == 1
draw(1800)
env.BX.ag_mode = False
assert "F117_TV_READY_LIGHT" in turn(1) and pod.pos == 1
env.BX.ag_mode = True
assert turn(1) == ir
env.SetCommand(393, None)
assert draw() == {**ir, **night}
env.BX.ag_mode = False
assert draw() == {}
print("Center TV: 45 seconds, READY, OFF/STBY, IR, IR/LSR, Night TV press/release, power and A/G gates passed")
