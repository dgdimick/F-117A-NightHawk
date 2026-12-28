-------------------------------------------------------------------------------
-- F-117A RWR - values shared by the receiver (rwr.lua) and the scope page
-------------------------------------------------------------------------------
RWR_MAX_CONTACTS = 16          -- contacts tracked by avSimpleRWR
RWR_SLOTS        = 8           -- symbols drawn on the scope

-- all numeric: CODE is the threat code's number in RWR_CODES (rwr_labels.lua)
RWR_SLOT_FIELDS  = {"X", "Y", "V", "CODE", "LOCK", "LAUNCH", "AIR", "SHIP"}

-- scope geometry, in scope units (the MFD RWR page draws them x1.25: outer ring 1.0 on a
-- screen that reaches about 1.35)
RWR_RINGS        = {0.80, 0.48, 0.152}   -- range rings, outer to inner
RWR_TICK_R0      = 0.85        -- radial ticks every 15 degrees, from / to
RWR_TICK_R1      = 0.92
RWR_BAR_R0       = 0.74        -- level bars at 3 / 9 o'clock, from / to
RWR_BAR_R1       = 0.91        -- (keeps clear of the left MFD menu labels)
RWR_BAR_GAP      = 0.052       -- half distance between the two bars of a pair
RWR_BAR_DASH     = 0.05        -- short dash between them
RWR_LAUNCH_R     = 0.77        -- flashing launch ring
RWR_R_DOTS       = 0.82        -- (old ring of 30-degree dots, no longer drawn)
RWR_R_OUTER      = 0.70        -- weakest / early-warning radars
RWR_R_INNER      = 0.22        -- strongest signals
-- every line of the scope and its symbols has the same thickness (thin, like the rings)
RWR_TEXT_H       = 0.088       -- symbol text height
RWR_TEXT_LINE_W  = 0.008       -- line thickness of the symbol text (0.011 until 2026-11-22: too bold)
RWR_LINE_W       = 0.011       -- line thickness of rings, ticks, bars, diamonds, hats, circles
RWR_SYMBOL       = 0.85        -- size of diamond / hat / circle around a label (1 = original)

RWR_FLASH_ON     = 0.25
RWR_FLASH_OFF    = 0.15

-- threat kinds (avSimpleRWR GENERAL_TYPE; export uses DCS level1: 1 air, 2 ground, 3 ship, 4 weapon)
RWR_GT_EWR       = 0
RWR_GT_AIRCRAFT  = 1
RWR_GT_SURFACE   = 2
RWR_GT_SHIP      = 3
RWR_GT_MISSILE   = 4

-- Export bridge (Scripts/F-117A_RWR_Export.lua -> cockpit), sent as commands:
--   RWR_EXP_BASE                 = number of threats this update (also a heartbeat)
--   RWR_EXP_BASE + 10*i + 1..5   = threat i: azimuth (rad), kind (level1), signal (1-3),
--                                  power (0-1), label index (RWR_LABELS, 0 = unknown)
RWR_EXP_BASE     = 11000
RWR_EXP_FIELDS   = 5
RWR_EXP_TIMEOUT  = 1.0         -- s without an update -> fall back to avSimpleRWR

-- Direction of the exported azimuth. If threats appear mirrored left/right
-- on the scope (a threat on your right shows on the left), change to -1.
RWR_EXPORT_AZ_SIGN = 1

RWR_SIGNAL_SEARCH = 1
RWR_SIGNAL_LOCK   = 2
RWR_SIGNAL_LAUNCH = 3

RWR_GREEN = {0, 255, 60, 255}
