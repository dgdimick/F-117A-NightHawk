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
i = source.index("BX.TV_OVERLAY_CMD =")
lua.execute(source[i:source.index("dev:listen_command(BX.POD_C.CMD)", i)])
assert env.dev[11409] and not env.BX.tv_clean
i = source.index("BX.IRADS = {")
lua.execute(source[i:source.index("\nfor c in pairs(BX.IRADS.CMD)",i)])
i = source.index("\t\tlocal W = BX.IRADS\n", source.index("-- IRADS knobs and status lamps"))
lua.execute("function tick()\n"+source[i:source.index("\n\tend",i)]+"\nend")
pod = env.BX.IRADS.FLIR


# Use the aircraft's native knob logic and its Night TV input handler.
i = source.index("function BX.irads_on(")
lua.execute(source[i:source.index("function BX.irads_flush()",i)])
# Load both TV branches independently of the simulator-only shortcut handler.
i = source.index("if command == BX.TV_OVERLAY_CMD then")
j = source.index("\n\tend", source.index("if command == BX.IRADS.TV_NIGHT", i))
lua.execute("function SetCommand(command, value)\n" + source[i:j+5] + "\nend")
assert env.dev[393] and env.BX.IRADS.TV_NIGHT == 393
env.BX.ag_mode = True


def draw(steps=1, with_flight=False):
    for _ in range(steps):
        env.tick()
    visible = {}
    for name, e in env.nodes.items():
        if not with_flight and e.element_params[1] == "F117_MAIN_BUS":
            continue
        text = e.value
        for ctl in e.controllers.values():
            v = env.params[e.element_params[ctl[2] + 1]]
            if ctl[1] == "parameter_in_range":
                if not ctl[3] < v < ctl[4]:
                    break
            elif ctl[1] == "text_using_parameter":
                text = e.formats[ctl[3] + 1] % v
            else:
                raise AssertionError(ctl[1])
        else:
            visible[name] = text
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

# Feed raw simulator units through the original instrument conversion expressions.
def script_line(prefix):
    return next(" ".join(line.split()) for line in source.splitlines()
                if " ".join(line.split()).startswith(prefix))


for key in ("MS_TO_KTS", "M_TO_FT", "RAD_TO_DEG"):
    lua.execute(script_line("local " + key + " ").removeprefix("local "))
lua.execute("function flight()\n" + "\n".join(script_line(prefix) for prefix in (
    "local ias_kts = read(", "local alt_ft ", 'local hdg = (read("getMagneticHeading")',
    'set("F117_IAS_KTS",', 'set("F117_TV_HDG",', 'set("F117_TV_ALT_FT",',
)) + "\nend")


def fly(deg, knots, feet):
    sensors = {"getMagneticHeading": deg / env.RAD_TO_DEG,
               "getIndicatedAirSpeed": knots / env.MS_TO_KTS,
               "getBarometricAltitude": feet / env.M_TO_FT}
    env.read = sensors.__getitem__
    env.flight()
    return draw(with_flight=True)


env.params.F117_MAIN_BUS = 1
env.BX.ag_mode = True
for pos in (0,1,2,3):
    pod.pos = pos
    screen = fly(359.9,0,-120)
    assert screen["F117_TV_HEADING"] == "HDG 000"
    assert screen["F117_TV_AIRSPEED"] == "IAS 0 KT"
    assert screen["F117_TV_ALTITUDE"] == "ALT -120 FT"
env.SetCommand(393, 1)
screen = fly(90, 240, 12000)
assert {**lsr, **night}.items() <= screen.items()
assert screen["F117_TV_HEADING"] == "HDG 090"
screen = fly(8.8,254.8,16500.2)
assert screen["F117_TV_HEADING"] == "HDG 009"
assert screen["F117_TV_AIRSPEED"] == "IAS 255 KT"
assert screen["F117_TV_ALTITUDE"] == "ALT 16500 FT"
assert fly(-1,0,0)["F117_TV_HEADING"] == "HDG 359"
assert fly(0,0,0)["F117_TV_ALTITUDE"] == "ALT 0 FT"
env.params.F117_MAIN_BUS = 0
env.BX.main_on = False
assert draw(with_flight=True) == {}
print("Center TV flight data: north wrap, IAS, signed barometric feet, zero, camera modes, Night TV and power passed")

# CLEAN blanks every custom symbol, including the READY mesh. Device logic keeps running.
def toggle():
    env.SetCommand(11409, 1)
    env.SetCommand(11409, 0)


env.params.F117_MAIN_BUS = 1
env.BX.main_on = env.BX.ag_mode = True
pod.pos = 1
pod.warm = 0
assert draw(with_flight=True)["F117_TV_COUNT"] == "00:45"
toggle()
assert draw(2250, with_flight=True) == {}
assert env.params.F117_FLIR_LAMP_G == 1
toggle()
assert "F117_TV_READY_LIGHT" in draw(with_flight=True)
assert turn(1) == ir
env.SetCommand(393, 1)
full = fly(357, 231, 9000)
assert {**ir, **night}.items() <= full.items()
toggle()
assert fly(123, 271, 13000) == {}
assert pod.pos == 2 and pod.night and env.BX.tv_live()
assert turn(1) == {}
toggle()
restored = draw(with_flight=True)
assert {**lsr, **night}.items() <= restored.items()
assert restored["F117_TV_HEADING"] == "HDG 123"
assert restored["F117_TV_AIRSPEED"] == "IAS 271 KT"
assert restored["F117_TV_ALTITUDE"] == "ALT 13000 FT"
print("Clean view hides the complete overlay and restores current camera, timer and flight data")
