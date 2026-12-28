-------------------------------------------------------------------------------
-- 4 x Mk-82 500 lb in one F-117A bay station
-- Uses the stock Mk-82 (wsType {4,5,9,31}) so the Su-25T avionics release it;
-- same pattern as the B-2 Spirit mod's "{B2_MER40_mk-82}" (also old = 54).
-- No rack model: the bombs sit in a 2 x 2 group inside the bay.
-------------------------------------------------------------------------------
local MK82_MASS = 241	-- kg, stock Mk-82

local function mk82(x, z)
	return {
		ShapeName = "mk-82",
		DrawArgs  = {[1] = {1, 1}, [2] = {2, 1}},
		Position  = {x, 0.0, z},
		Rotation  = {0, 0, 0},
	}
end

declare_loadout({
	category    = CAT_BOMBS,
	CLSID       = "F117_MK82x4",
	attribute   = {4, 5, 9, 31},	-- stock Mk-82
	Count       = 4,
	Cx_pil      = 0.00025 * 4,
	Picture     = "mk82.png",
	displayName = _("4 x Mk-82 - 500lb GP Bomb LD"),
	Weight      = MK82_MASS * 4,
	Elements    = {
		mk82( 1.15, -0.17),
		mk82( 1.15,  0.17),
		mk82(-1.15, -0.17),
		mk82(-1.15,  0.17),
	},
})
