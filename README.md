# F-117A NightHawk cockpit project

Private workspace for reviewing the Burning Skies DCS cockpit. The starting point is Chazz Barramundi's F-117A NightHawk v1.1.0 with the external model by JINXX.

## Client cockpit update

These four Lua changes keep the original F-117A aircraft and use its existing controls. Install on the pilot's PC only. The mission, server and other pilots can use the existing build.

- **G meter**. On either MFD, select MENU, FLIGHT, then RST (button 6). Both peak hands return to the current G reading. The display also clears peak G and angle of attack. The automatic reset at rest still works.
- **Bingo fuel**. Hover over the Bingo knob. Left click or wheel down lowers the threshold. Right click or wheel up raises it. Each step is 500 lb, from 500 to 13,000 lb. The initial setting is 3,000 lb. Both FUEL pages and the caution share the same number.

For v1.1.0, back up the following files in your Saved Games aircraft folder and copy these four files into their matching locations. Restart the pilot's DCS client before testing. Restore the backup to roll back.

- `Clickable/Cockpit/Scripts/clickabledata.lua`
- `Clickable/Cockpit/Scripts/SYSTEMS/clickable.lua`
- `Cockpit/Scripts/STORES/stores.lua`
- `Cockpit/Scripts/SYSTEM/ext_sys.lua`

## Project history

- [Original release](https://github.com/dgdimick/F-117A-NightHawk/tree/original-v1.1.0) preserves all 380 files in the completed download. The plugin reports 2.0.1 internally. All 373 aircraft files matched the installed mod on DADS.
- [Cockpit audit](COCKPIT.md) identifies switches and gauges to test, traces their Lua connections and records the earlier aircraft-name experiment.
- [Original instructions](F-117A%20README.txt) cover the stock installation, controls and export scripts. Keep the aircraft folder named `F-117A NightHawk`.

## Offline checks

Use Python 3.9 or later with a virtual environment at the project root.

```sh
python -m pip install lupa
python tests/check_cockpit.py
python tests/controls.py
```

The check compiles the Lua files and simulates DCS calls to check the aircraft definition, input profile, flight model, cockpit model, click mappings and panel arguments. Test actual switch motion and gauge response in DCS.

## Credits and license

F-117A NightHawk mod © 2026 Chazz Barramundi. External model by JINXX. Project additions include the cockpit review and offline checks. [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). See [LICENCE.txt](LICENCE.txt) for the original terms.
