# F-117A NightHawk cockpit project

> **Chazz Barramundi created the F-117A NightHawk mod.** This repository is where I develop and test proposed changes. I send them to Chazz for review, and he decides which changes to include in official releases of his mod.

The Burning Skies DCS cockpit project starts from Chazz's F-117A NightHawk v1.1.0 with the external model by JINXX.

## Aircraft Lua changes and radar cross section

The [Burning Skies test files](reference/F-117A-BS/) define a separate aircraft. The [pilot installation](Mods/Aircraft/F-117A%20NightHawk/) keeps the original `F-117A` type for existing missions. The test files are archived outside the installation tree.

| Setting | Pilot installation | Burning Skies test |
| --- | --- | --- |
| Aircraft type in entry.lua | `F-117A` | `F-117A-BS` |
| Aircraft display name in F-117A.lua | F-117A | F-117A (Burning Skies) |
| Radar cross section (RCS) in F-117A.lua | `1` with `0.003` commented out | `0.003` |
| IR emission coefficients (normal / afterburner) | `0.15 / 0` | `0.15 / 0` |
| Model visibility gain | `3` | `3` |
| Flight model and avionics | F-15C / Su-25T | F-15C / Su-25T |

**Which RCS is in effect?** The [original definition](Mods/Aircraft/F-117A%20NightHawk/F-117A.lua#L3) records that DCS rejected the attempt to replace its built-in F-117A. The value `1` describes the Lua file. The effective multiplayer RCS has not been measured. The `0.003` setting belongs to the separate test type. It is a simulation setting, not a measurement of the real aircraft.

- [Test entry.lua](reference/F-117A-BS/entry.lua) changes the unit type used by the logbook, view settings, flyable registration and clickable options. It retains the original plugin ID, input profiles and flight model configuration.
- [Test F-117A.lua](reference/F-117A-BS/F-117A.lua) uses that type for registration, changes the displayed aircraft name and activates the lower RCS value.

The two test files alone are incomplete as an installation. The new type expects `Cockpit/Shape/Cockpit_F-117A-BS.EDM`. Multiplayer use would require the server and mission to support that type. For the existing server, use the regular pilot installation above.

## Client cockpit update

These cockpit changes keep the original aircraft type. Install them on the pilot's PC. Restart the DCS client once after copying the files.

### Toggle the center TV overlay

The switch above the center screen only recenters the camera. Toggle the overlay separately using the keyboard or joystick. The overlay starts visible in a new cockpit.

- Keyboard shortcut: **Right Ctrl + Right Shift + T**.
- Joystick: in the F-117A controls, find **Center TV - Toggle Overlay / Clean View** under **Sensors** and assign a spare button.
- Clean view lasts until you toggle back or start a fresh cockpit. Camera controls, night selection, flight data and warm-up keep running. DCS draws the native video and its built-in symbols independently.

Restart the pilot's DCS client after updating. Test both clicks in the aircraft, try the shortcut and check that video stays visible while the added symbols disappear. No server, mission, camera export or viewport changes are required.

### Center TV camera status

The powered center TV repeats the pilot's local flight instruments along its edges, even in camera OFF and STBY:

- **HDG** at the upper center, below the status row, is magnetic heading in degrees. North reads 000.
- **IAS** at lower left is indicated airspeed in knots.
- **ALT** at lower right is barometric altitude in feet, including negative values below sea level.

The three readings are custom simulator aids. Their exact positions and labels have not been confirmed on a production F-117A. Compare them with the HSI, airspeed indicator and altimeter in DCS. Check the overlay in daylight and night video, including a banked turn. No changes are required on the server.

With power on, check the upper left of the center TV for **CAM OFF**, **CAM STBY**, **CAM IR**, or **CAM IR/LSR**. The last two indicate the selected camera mode. IR/LSR does not confirm that the laser is firing.

In STBY the amber countdown starts at 00:45. The green READY square follows the existing FLIR lamp. OFF pauses the countdown. Removing main power blanks the display, and the mod's engine shutdown logic clears the accumulated warm-up.

Select ATK and turn the warmed FLIR knob to IR. Press **Right Ctrl + O** (default Night TV binding) to toggle **NIGHT TV** at upper right. The existing joystick command uses the same path. Night TV and goggles are separate. The label tracks the pilot's toggle while the camera is active. DCS supplies no direct video-mode confirmation to this script. The selection is hidden in STBY, retained between IR and IR/LSR, and cleared at OFF or power loss.

For an in-game check, confirm the labels are readable with video active, alternate Night TV twice and compare the image to the indicator. The large countdown and READY symbols clear in video mode. This client display uses existing cockpit commands. No new server, mission, export or viewport configuration is needed.

### Mode panel below the HUD

- **EDIT** opens STEER on the left MFD, or uses STEER if already on the right. Select a point with the CDU arrows before pressing EDIT. Press ENTR to accept latitude, longitude, then altitude in feet. A blank ENTR keeps the old field. To change just altitude, press ENTR twice, key in feet and press ENTR once more. CLR cancels the draft. Only the final ENTR commits changes. A selection advance drops the draft. Finish an existing keypad entry before starting a new edit.

### Simulator shortcuts

Under **Simulator shortcuts** in the aircraft keyboard and joystick profiles, bind any of these optional actions. They have no default key combinations. The aircraft needs main power.

- **Sim - Store Present Position in Free Slot** saves the aircraft position and altitude to the first free slot while preserving the selected point. The existing export feed supplies your current position. The RCRD button belongs to the video recorder, which this cockpit does not simulate.
- **Sim - FLIGHT Stopwatch Start / Stop / Reset** cycles the stopwatch shown on the FLIGHT page. TM/SRCH is reserved for terrain monitor and search, currently unavailable.
- **Sim - CDU Display Test** illuminates all four digit windows for three seconds with CDU power on. Press again to cancel. The physical BIT INH key is inactive. Its exact behavior still needs verification.

AUX 2 is the last CDU selector position. Its display remains blank as before. These label corrections cover only the controls listed above. Historical functionality is still incomplete elsewhere.

### OXY LOW

The powered warning panel lights OXY LOW at or below 1.0 L on the 5 L gauge. This is a project setting (20% reserve). The lamp follows the existing simulated liquid oxygen quantity and respects lamp test and loss of power. At the mod's 0.5 L/hour rate it takes about eight hours to reach the threshold from full. Lamp test checks the light immediately.

### Assigning joystick buttons

Open **Options > Controls**, select **F-117A**, and choose **Instruments**. Double-click the cell in your joystick column, press the desired button and confirm. The update leaves all three buttons unassigned until you choose them.

| Command | Action |
| --- | --- |
| G-Meter - Reset Peaks (FLIGHT RST) | Reset both G peak hands to the current load and clear the FLIGHT page G and AoA peaks from any page. |
| Bingo Fuel - Decrease 500 lb | Lower the shared threshold one step per press. |
| Bingo Fuel - Increase 500 lb | Raise the shared threshold one step per press. |

- **G meter**. On either MFD, select MENU, FLIGHT, then RST (button 6). Both peak hands return to the current G reading. The display also clears peak G and angle of attack. The automatic reset at rest still works.
- **Bingo fuel**. Hover over the Bingo knob. Left click or wheel down lowers the threshold. Right click or wheel up raises it. Each step is 500 lb, from 500 to 13,000 lb. The initial setting is 3,000 lb. Both FUEL pages and the caution share the same number.

For a fresh v1.1.0 installation, back up the following files in your Saved Games aircraft folder and copy these ten files into their matching locations. Restart the pilot's DCS client before testing. Restore the backup to roll back.

- `Clickable/Cockpit/Scripts/clickabledata.lua`
- `Clickable/Cockpit/Scripts/SYSTEMS/clickable.lua`
- `Cockpit/Scripts/STORES/stores.lua`
- `Cockpit/Scripts/SYSTEM/ext_sys.lua`
- `Input/F-117A/joystick/default.lua`
- `Cockpit/Scripts/STORES/indicator/page.lua`
- `Cockpit/Scripts/device_init.lua`
- `Cockpit/Scripts/TV/indicator/init.lua` (new)
- `Cockpit/Scripts/TV/indicator/page.lua` (new)
- `Input/F-117A/keyboard/default.lua`

## Project history

- [Original release](https://github.com/dgdimick/F-117A-NightHawk/tree/original-v1.1.0) preserves all 380 files in the completed download. The plugin reports 2.0.1 internally. All 373 aircraft files matched the installed mod on DADS.
- [Cockpit audit](COCKPIT.md) identifies switches and gauges to test, traces their Lua connections and records the earlier aircraft-name experiment.
- [Original instructions](F-117A%20README.txt) cover the stock installation, controls and export scripts. Keep the aircraft folder named `F-117A NightHawk`.

## Submitting changes

I review pull requests and decide which changes to merge into `main`. You can submit a change from your own copy of the repository.

1. Sign in to GitHub and [fork F-117A NightHawk](https://github.com/dgdimick/F-117A-NightHawk/fork).
2. In your fork, create a branch from `main` for one fix or feature. Give it a descriptive name like `fix-fuel-gauge`.
3. Make your changes and run the [offline checks](#offline-checks) below. If you can, try the change in DCS. Commit your work and push the branch to your fork.
4. In your fork, select **Contribute > Open pull request**. Check that the base is `dgdimick/F-117A-NightHawk` on `main` and the compare branch is your branch.
5. Explain what changed, why, and how I can test it. Include your DCS version and test results, and mention anything you couldn't verify. For visual changes, a cockpit screenshot helps. Select **Create pull request**.

If I request revisions, push them to the same branch. GitHub updates the open pull request automatically.

## Offline checks

Use Python 3.9 or later with a virtual environment at the project root.

```sh
python -m pip install lupa
python tests/check_cockpit.py
python tests/controls.py
python tests/center_tv.py
```

The check compiles the Lua files and simulates DCS calls to check the aircraft definition, input profile, flight model, cockpit model, click mappings and panel arguments. Test actual switch motion and gauge response in DCS.

## Credits and license

F-117A NightHawk mod (c) 2026 Chazz Barramundi. External model by JINXX. Project additions include the cockpit review and offline checks. [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). See [LICENCE.txt](LICENCE.txt) for the original terms.
