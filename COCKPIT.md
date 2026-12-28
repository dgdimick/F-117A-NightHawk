# Cockpit review

The review covers the active F-117 cockpit in [the aircraft folder](Mods/Aircraft/F-117A%20NightHawk/). All paths below are relative to that folder. These are offline findings. In-game behavior still needs testing.

## Checks on this build

The overlay in `Shapes/F-117-CLICKABLE.edm` has 165 named click points. The original `F-117A` alias matches 162. The other three are intentionally inactive. Keep ECM and IR jamming disabled.

### Earlier aircraft-name experiment

The earlier prototype changed the type to `F-117A-BS`, display name to F-117A (Burning Skies), and RCS from 1 to 0.003. In the first offline test the new name matched only 12 click points. Extending the type alias restored 162 in the prototype. That build also needed a matching cockpit model name, controls profile, radio and export scripts. It would involve server and mission changes, so the playable files here retain the original type, model and aircraft definition.

The active `Cockpit/Scripts/mainpanel_init.lua` registered 293 distinct animation arguments in a simulated panel load. This counts switches, individual digits and lamps as well as gauges. Check actual animation in DCS.

## Client tests in DCS

| Priority | Control | Current behavior | Acceptance test after implementation |
| --- | --- | --- | --- |
| 1 | G-meter reset | FLIGHT RST now clears the digital peaks and sets the analog hands to the current load. | After a turn, press RST in level flight on either display. Verify the peak needles return to about 1 G and can record fresh peaks. FUEL RST should only clear fuel used. |
| 2 | Bingo fuel knob | The knob and FUEL buttons share the same setting. | Verify a 3,000 lb start, 500 lb steps and stops at 500 and 13,000 lb. Set the threshold just above and below remaining fuel to check the warning. |
| 3 | OXY LOW | Caution cell 17 follows the oxygen gauge at or below 1 litre with panel power. | Check lamp test with full oxygen, then verify the lamp clears when test ends. The offline test injects low oxygen and checks both sides of the threshold. |
| 4 | Joystick commands | The joystick profile shares the FLIGHT reset and Bingo actions with the cockpit. | Bind all three under Instruments. Check reset from another page and confirm one 500 lb change per press on either FUEL page. |
| 5 | Simulator CDU display test | The standalone binding lights 22 digits including decimal points for three seconds. | With a partial altitude entry, check all four windows, wait for the entry to return and type the next digit. Repeat with early cancellation. |

## Mode panel

EDIT uses a temporary CDU entry and opens STEER. The standalone position shortcut uses the existing MAP mark allocator. The stopwatch runs in the cockpit device so selecting another MFD page leaves it running. See [the controls guide](README.md) for the in-game checks.

The left and right fuel counters divide total fuel equally. Independent tank readings require a source of per-side fuel data.

## Cockpit label corrections

The mode-panel recorder and terrain buttons no longer store positions or control a stopwatch. The CDU inhibit key no longer initiates a segment test. The TV switch only recenters the camera. Separate keyboard and joystick actions preserve the conveniences. Offline tests check the click routing and action bindings. In the cockpit verify that these controls leave the steerpoints, stopwatch, center TV overlay and any pending CDU entry alone.

Reference: [F-117A flight manual supplement, section IV, printed page 4-42](https://studylib.net/doc/28008143/lockheed-f-117a-nighthawk-utility-flight-manual-text). The recorder and terrain modes are not implemented. The CDU auxiliary mode description in [the utility flight manual, p. 4-72](https://pdfcoffee.com/1992-to-1f-117a-1-utility-flight-manual-usaf-series-f-117a-aircraft-3-pdf-free.html) is unclear in the available scan. AUX 2 remains unassigned.
