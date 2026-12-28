-------------------------------------------------------------------------------
-- F-117A RWR - threat codes shown on the scope
-- Shared by the cockpit (RWR/rwr.lua) and the export bridge
-- (Scripts/F-117A_RWR_Export.lua). Plain Lua, no DCS functions.
--
-- Each entry: {text found in the emitter's DCS type name (lower case), code}.
-- More specific names must come before shorter ones.
-------------------------------------------------------------------------------
RWR_LABELS = {
	-- surface-to-air systems
	{"s-300", "10"}, {"5p85", "10"}, {"40b6", "10"}, {"64h6", "BB"}, {"54k6", "10"},
	{"buk", "11"}, {"9s18", "11"}, {"9a310", "11"}, {"sa-11", "11"}, {"sa-17", "17"},
	{"kub", "6"}, {"1s91", "6"}, {"osa", "8"}, {"9a33", "8"}, {"9a331", "15"}, {"tor", "15"},
	{"tunguska", "S6"}, {"2s6", "S6"}, {"pantsir", "22"}, {"strela", "13"}, {"9a35", "13"},
	{"snr_75", "2"}, {"s-75", "2"}, {"snr s-125", "3"}, {"s-125", "3"}, {"p-19", "3"},
	{"sa-5", "5"}, {"5n62", "5"},
	{"zsu-23", "A"}, {"shilka", "A"}, {"zsu_57", "A"}, {"zu-23", "A"}, {"gepard", "GP"}, {"vulcan", "A"},
	{"hawk", "HA"}, {"patriot", "P"}, {"roland", "RO"}, {"rapier", "RA"}, {"nasams", "NS"},
	{"hq-7", "HQ"}, {"hq7", "HQ"}, {"hq-2", "2"},
	{"1l13", "EW"}, {"55g6", "EW"}, {"ewr", "EW"}, {"fps-117", "EW"},
	-- aircraft
	{"mig-29", "29"}, {"su-27", "29"}, {"su-33", "29"}, {"j-11", "29"}, {"su-30", "30"}, {"su-34", "34"},
	{"su-35", "35"}, {"su-57", "57"}, {"mig-31", "31"}, {"mig-25", "25"}, {"mig-23", "23"}, {"mig-21", "21"},
	{"mig-19", "19"}, {"f-14", "14"}, {"f-15", "15"}, {"f-16", "16"}, {"f/a-18", "18"}, {"fa-18", "18"},
	{"f-18", "18"}, {"f-4", "F4"}, {"f-5", "F5"}, {"mirage", "M2"}, {"m-2000", "M2"}, {"jf-17", "JF"},
	{"j-10", "10"}, {"tornado", "TO"}, {"eurofighter", "EF"}, {"rafale", "RF"}, {"av8", "AV"},
	{"a-50", "50"}, {"e-3", "E3"}, {"e-2", "E2"}, {"kj-2000", "KJ"},
}

-- Every code the scope can show (unique), in a fixed order. The scope draws one
-- fixed text element per code and shows the one whose number matches, so no
-- text ever goes through a cockpit parameter (string parameters can crash DCS).
RWR_GENERIC_CODES = {"EW", "AIR", "GND", "SHP", "MSL", "U"}
RWR_CODES = {}
do
	local seen = {}
	local function add(c)
		if not seen[c] then seen[c] = true; RWR_CODES[#RWR_CODES + 1] = c end
	end
	for _, e in ipairs(RWR_LABELS) do add(e[2]) end
	for _, c in ipairs(RWR_GENERIC_CODES) do add(c) end
end

-- number of a code in RWR_CODES (0 if not there)
function rwr_code_number(code)
	for i, c in ipairs(RWR_CODES) do
		if c == code then return i end
	end
	return 0
end

-- index into RWR_LABELS for a DCS type name, 0 if unknown
function rwr_label_index(type_name)
	local t = string.lower(tostring(type_name or ""))
	if t == "" then return 0 end
	for i, e in ipairs(RWR_LABELS) do
		if string.find(t, e[1], 1, true) then return i end
	end
	return 0
end

-- code for an index, nil if unknown
function rwr_label_text(index)
	local e = RWR_LABELS[math.floor((index or 0) + 0.5)]
	return e and e[2] or nil
end
