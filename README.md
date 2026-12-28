# F-117A NightHawk cockpit project

Private workspace for reviewing the Burning Skies DCS cockpit. The starting point is Chazz Barramundi's F-117A NightHawk v1.1.0 with the external model by JINXX.

**Server setup stays as it is.** The aircraft, scripts and assets in `Mods` and `Scripts` match the original distribution. If you already fly this build, you can keep your installation. No server update, new mission slots or download for other pilots is needed for this review.

## Project history

- [Original release](https://github.com/dgdimick/F-117A-NightHawk/tree/original-v1.1.0) preserves all 380 files in the completed download. The plugin reports 2.0.1 internally. All 373 aircraft files matched the installed mod on DADS.
- [Cockpit audit](COCKPIT.md) identifies switches and gauges to test, traces their Lua connections and records the earlier aircraft-name experiment.
- [Original instructions](F-117A%20README.txt) cover the stock installation, controls and export scripts. Keep the aircraft folder named `F-117A NightHawk`.

## Offline checks

Use Python 3.9 or later with a virtual environment at the project root.

```sh
python -m pip install lupa
python tests/check_cockpit.py
```

The check compiles the Lua files and simulates DCS calls to check the aircraft definition, input profile, flight model, cockpit model, click mappings and panel arguments. Test actual switch motion and gauge response in DCS.

## Credits and license

F-117A NightHawk mod © 2026 Chazz Barramundi. External model by JINXX. Project additions include the cockpit review and offline checks. [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). See [LICENCE.txt](LICENCE.txt) for the original terms.
