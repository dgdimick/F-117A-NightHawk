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


assert draw(151) == {}
env.BX.IRADS.DLIR.pos = 1
assert draw() == {}
pod.pos = 1
assert draw()["F117_TV_COUNT"] == "00:45"
for second in range(44,0,-1):
    symbols = draw(50)
    assert symbols == {"F117_TV_WARM":"FLIR WARM UP", "F117_TV_COUNT":f"00:{second:02}"}
    assert env.params.F117_FLIR_LAMP_G == 0
assert draw(49) == {"F117_TV_READY_TEXT":"READY", "F117_TV_READY_LIGHT":None}
assert env.params.F117_FLIR_LAMP_G == 1
for pos in (2,3,0):
    pod.pos = pos
    assert draw() == {}
pod.pos = 1
assert "F117_TV_READY_LIGHT" in draw()
env.BX.main_on = False
assert draw() == {}
env.BX.main_on = True
env.gen_online = False
assert draw()["F117_TV_COUNT"] == "00:45"
draw(500)
pod.pos = 0
assert draw(100) == {}
pod.pos = 1
assert draw()["F117_TV_COUNT"] == "00:35"
print("Center TV: all 45 seconds, READY lamp sync, power, OFF, resume, engine shutdown and both video positions passed")
