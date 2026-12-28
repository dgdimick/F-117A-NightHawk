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

## Proposed work

| Priority | Control | Current behavior | Acceptance test after implementation |
| --- | --- | --- | --- |
| 1 | CDU BIT INH | Key 8 animates. SYSTEM/ext_sys.lua has no dedicated action for it. | If a display test is desired, light all segments temporarily and restore the previous page and entry without changing stored data. |

EDIT, RCRD and TM/SRCH currently animate without assigned commands. Define their intended functions before mapping them. The left and right fuel counters divide total fuel equally. Independent tank readings require a source of per-side fuel data.

These items are proposed work. Keep the installed flight model and avionics settings during cockpit comparisons.
