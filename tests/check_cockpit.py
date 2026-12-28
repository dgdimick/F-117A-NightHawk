"""Offline DCS registration, cockpit and click-point checks. Run with Python and lupa."""
import os
import re
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
AIRCRAFT = ROOT / "Mods/Aircraft/F-117A NightHawk"
TYPE = "F-117A"


def load(path, stubs):
    runtime = LuaRuntime()
    runtime.execute(stubs)
    runtime.execute(Path(path).read_bytes())
    return runtime.globals()


def check_type():
    # Capture aircraft registration without loading weapons, views or native DLLs.
    entry = load("entry.lua", """
        current_mod_path = "."
        function _(s) return s end
        function declare_plugin(id, props) plugin = props end
        function mount_vfs_model_path() end
        function mount_vfs_liveries_path() end
        function mount_vfs_texture_path() end
        function make_view_settings() end
        function make_flyable(name, path, fm) flyable = name; model = fm end
        function add_plugin_systems(id, scope, path, opts) clickable = opts end
        function plugin_done() end
        function dofile(path)
            if path == "./FM/config.lua" then F117A = {} end
        end
    """)
    assert entry.flyable == TYPE and entry.clickable[TYPE]
    assert entry.plugin.InputProfiles["f-117"] == "./Input/F-117A"
    assert (entry.model[1], entry.model[2], entry.model.old) == ("F-15C", "F15", 54)
    plane = load("F-117A.lua", f'F117_TYPE_NAME = "{TYPE}"\n' + """
        current_mod_path = "."
        function _(s) return s end
        function verbose_to_dmg_properties(t) return t end
        function pylon(...) return {} end
        function aircraft_task(t) return t end
        function add_aircraft(t) aircraft = t end
    """).aircraft
    assert plane.Name == TYPE and plane.RCS == 1
    assert plane.DisplayName == TYPE
    print("Type, input profile, flight model, avionics and RCS registration passed")


def check_clicks():
    overlay = Path("Shapes/F-117-CLICKABLE.edm").read_bytes()
    # Only count names preceded by their exact little-endian string length.
    points = {m[0].decode() for m in re.finditer(rb"PNT_[A-Za-z0-9_-]+", overlay)
              if m.start() >= 4 and len(m[0]) == int.from_bytes(overlay[m.start()-4:m.start()], "little")}
    stubs = """
        class_type=setmetatable({},{__index=function(t,k) return k end})
        LockOn_Options={script_path='Clickable/Cockpit/Scripts/',common_script_path=''}
        function get_aircraft_type() return 'F-117A' end
        package.preload.i_18n=function() return {translate=function(s) return s end} end
    """

    def bindings(name):
        data = load("Clickable/Cockpit/Scripts/clickabledata.lua", stubs.replace("F-117A", name))
        return {k: dict(data.elements[k].action.items()) for k in points
                if data.elements[k] and data.elements[k].action}

    assert load("Clickable/Cockpit/Scripts/supported.lua", stubs.replace("F-117A", TYPE)).supported
    original, custom = bindings("F-15C"), bindings(TYPE)
    assert original == custom and len(custom) == 162 and len(points) == 165
    print(f"{len(custom)} matching F-15C alias actions across {len(points)} model click points")


def check_panel():
    panel = load("Cockpit/Scripts/mainpanel_init.lua", """
        function LoRegisterPanelControls() return {} end
        gauges = {}
        function CreateGauge(t)
            local gauge = {}
            table.insert(gauges, gauge)
            return gauge
        end
    """)
    assert panel.shape_name == "Cockpit_" + TYPE
    assert Path("Cockpit/Shape", panel.shape_name + ".EDM").is_file()
    args = [g.arg_number for g in panel.gauges.values()]
    assert None not in args and len(set(args)) == len(args) == 293
    print(f"{len(args)} distinct panel arguments and matching cockpit filename")


if __name__ == "__main__":
    os.chdir(AIRCRAFT)
    lua = LuaRuntime()
    files = list(ROOT.rglob("*.lua"))
    for file in files:
        lua.compile(file.read_bytes().removeprefix(b"\xef\xbb\xbf"), name=str(file))
    print(f"{len(files)} Lua files compiled")
    check_type()
    check_clicks()
    check_panel()
