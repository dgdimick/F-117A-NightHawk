# F-117A NightHawk cockpit project

Private workspace for reviewing the Burning Skies DCS cockpit. The starting point is Chazz Barramundi's F-117A NightHawk v1.1.0 with the external model by JINXX.

## Client cockpit update

These cockpit changes keep the original aircraft type. Install them on the pilot's PC. Restart the DCS client once after copying the files.

### Center TV warm-up and READY lamp

With the main bus powered, turn the FLIR knob to STBY. The center TV shows FLIR WARM UP and counts down in amber from 00:45. A green square and READY replace the count when the existing FLIR lamp turns green. READY means the warm-up is complete. The existing A/G requirement still applies to the operating positions.

Selecting IR or IR/LSR clears the overlay for the native video. OFF hides the display and retains the mod's partial warm-up. Switching back to STBY resumes the count. Loss of main power blanks the symbols. The existing engine shutdown logic clears the accumulated warm-up. This display uses cockpit state only, with no new mission, server, export or viewport setup.

In the simulator, check text orientation and brightness at STBY, confirm READY agrees with the green panel lamp and check the video in both operating positions. For rollback, restore the two previous scripts and remove only the two added TV scripts listed below.

### Mode panel below the HUD

- **EDIT** opens STEER on the left MFD, or uses STEER if already on the right. Select a point with the CDU arrows before pressing EDIT. Press ENTR to accept latitude, longitude, then altitude in feet. A blank ENTR keeps the old field. To change just altitude, press ENTR twice, key in feet and press ENTR once more. CLR cancels the draft. Only the final ENTR commits changes. A selection advance drops the draft. Finish an existing keypad entry before starting a new edit.
- **RCRD** saves the aircraft position and altitude in the first available steerpoint slot without moving the selection. Both side displays show the slot for three seconds. FULL means no free slot. NO POS means no current own-aircraft coordinates from the mod's existing client export bridge. This works with servers that allow the existing position feed. Marks last for this cockpit session.
- **TM / SRCH** cycles through start, stop and reset. Open FLIGHT on either side to see hours, minutes and seconds at upper right. The timer runs in simulation time across page changes. Its panel lamp lights while running. FLIGHT RST remains the peak reset.

For in-game testing, record a point, open the saved slot, try an altitude change and cancel it with CLR. Check the original altitude before repeating with ENTR. Check the timer while changing pages. All three buttons use existing cockpit click points. No server scripts, mission changes or new export hooks are required.

### CDU display test

With cockpit power on and the CDU NAV selector out of OFF, press **BIT INH** between DOWN and VIS UPDT. All four CDU windows light every digit segment and decimal point for three seconds. Press BIT INH again to cancel. A different key or a NAV selector turn ends the test and carries out the selected action. Loss of power or switching to OFF also ends the test.

For a quick check in AUTO or MAN, start typing an altitude, run the test and check the same digits reappear. The test leaves the selected steerpoint, saved coordinates and entry buffer intact. It uses local cockpit parameters only.

### OXY LOW

The powered warning panel lights OXY LOW at or below 1.0 L on the 5 L gauge. This is a project setting (20% reserve). The lamp follows the existing simulated liquid oxygen quantity and respects lamp test and loss of power. At the mod's 0.5 L/hour rate it takes about eight hours to reach the threshold from full. Lamp test checks the light immediately.

### Assigning joystick buttons

Open **Options ÃƒÂ¢Ã¢â‚¬Â Ã¢â‚¬â„¢ Controls**, select **F-117A**, and choose **Instruments**. Double-click the cell in your joystick column, press the desired button and confirm. The update leaves all three buttons unassigned until you choose them.

| Command | Action |
| --- | --- |
| G-Meter - Reset Peaks (FLIGHT RST) | Reset both G peak hands to the current load and clear the FLIGHT page G and AoA peaks from any page. |
| Bingo Fuel - Decrease 500 lb | Lower the shared threshold one step per press. |
| Bingo Fuel - Increase 500 lb | Raise the shared threshold one step per press. |

- **G meter**. On either MFD, select MENU, FLIGHT, then RST (button 6). Both peak hands return to the current G reading. The display also clears peak G and angle of attack. The automatic reset at rest still works.
- **Bingo fuel**. Hover over the Bingo knob. Left click or wheel down lowers the threshold. Right click or wheel up raises it. Each step is 500 lb, from 500 to 13,000 lb. The initial setting is 3,000 lb. Both FUEL pages and the caution share the same number.

For a fresh v1.1.0 installation, back up the following files in your Saved Games aircraft folder and copy these nine files into their matching locations. Restart the pilot's DCS client before testing. Restore the backup to roll back.

- `Clickable/Cockpit/Scripts/clickabledata.lua`
- `Clickable/Cockpit/Scripts/SYSTEMS/clickable.lua`
- `Cockpit/Scripts/STORES/stores.lua`
- `Cockpit/Scripts/SYSTEM/ext_sys.lua`
- `Input/F-117A/joystick/default.lua`
- `Cockpit/Scripts/STORES/indicator/page.lua`
- `Cockpit/Scripts/device_init.lua`
- `Cockpit/Scripts/TV/indicator/init.lua` (new)
- `Cockpit/Scripts/TV/indicator/page.lua` (new)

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
python tests/center_tv.py
```

The check compiles the Lua files and simulates DCS calls to check the aircraft definition, input profile, flight model, cockpit model, click mappings and panel arguments. Test actual switch motion and gauge response in DCS.

## Credits and license

F-117A NightHawk mod Ãƒâ€šÃ‚Â© 2026 Chazz Barramundi. External model by JINXX. Project additions include the cockpit review and offline checks. [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). See [LICENCE.txt](LICENCE.txt) for the original terms.
