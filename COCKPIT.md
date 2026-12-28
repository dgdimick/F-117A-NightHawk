# Cockpit review

The review covers the active F-117 cockpit in [the aircraft folder](Mods/Aircraft/F-117A%20NightHawk/). All paths below are relative to that folder. These are offline findings. In-game behavior still needs testing.

## Checks on this build

The overlay in `Shapes/F-117-CLICKABLE.edm` has 165 named click points. The original `F-117A` alias matches 162. The other three are intentionally inactive. Keep ECM and IR jamming disabled.

### Earlier aircraft-name experiment

The earlier prototype changed the type to `F-117A-BS`, display name to F-117A (Burning Skies), and RCS from 1 to 0.003. In the first offline test the new name matched only 12 click points. Extending the type alias restored 162 in the prototype. That build also needed a matching cockpit model name, controls profile, radio and export scripts. It would involve server and mission changes, so the playable files here retain the original type, model and aircraft definition.

The active `Cockpit/Scripts/mainpanel_init.lua` registered 293 distinct animation arguments in a simulated panel load. This counts switches, individual digits and lamps as well as gauges. Check actual animation in DCS.

## Proposed cockpit work

| Priority | Control | Current behavior | Acceptance test after implementation |
| --- | --- | --- | --- |
| 1 | G-meter reset | The FLIGHT page resets its own peaks in STORES/flight.lua. SYSTEM/ext_sys.lua resets analog peak hands at rest. | Press FLIGHT RST in level flight after a turn. Confirm the analog peak hands and display reset together and track subsequent loads. |
| 2 | Bingo fuel knob | Clickable/Cockpit/Scripts/SYSTEMS/clickable.lua sends a legacy selector command. STORES/stores.lua owns the displayed threshold. | Turn the knob both ways. Verify 500 lb steps, the same limits as the FUEL buttons, matching displays and a consistent warning. |
| 3 | CDU BIT INH | Key 8 animates. SYSTEM/ext_sys.lua has no dedicated action for it. | If a display test is desired, light all segments temporarily and restore the previous page and entry without changing stored data. |
| 4 | OXY LOW | The oxygen gauge decreases over time. Caution cell 17 only lights during test. | Agree on a threshold, then test the powered lamp above and below it and during lamp test. |

EDIT, RCRD and TM/SRCH currently animate without assigned commands. Define their intended functions before mapping them. The left and right fuel counters divide total fuel equally. Independent tank readings require a source of per-side fuel data.

These items are proposed work. Keep the installed flight model and avionics settings during cockpit comparisons.
