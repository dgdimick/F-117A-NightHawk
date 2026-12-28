-------------------------------------------------------------------------------
-- F-117A NightHawk - SRS (SimpleRadio Standalone) plugin
-- SRS loads Mods/Aircraft/<mod>/SRS/autoload.lua by itself; nothing to install.
--
-- Radio 1 is the cockpit UHF radio (Cockpit/Scripts/RADIO/radio.lua), set
-- from the cockpit panel only. It publishes its state on cockpit args:
--   890 on (0/1)   891 MHz/1000   892 kHz/1000   893 guard monitor (0/1)
--   894 volume     895 channel/100
-- Radio 2 is an SRS "expansion" VHF radio, only there if the server allows
-- expansion radios.
-------------------------------------------------------------------------------
local function exportRadioF117A(_data, SR)
	_data.capabilities = { dcsPtt = false, dcsIFF = false, dcsRadioSwitch = false, intercomHotMic = false, desc = "" }

	local on    = SR.getButtonPosition(890) > 0.5
	local mhz   = math.floor(SR.getButtonPosition(891) * 1000 + 0.5)
	local khz   = math.floor(SR.getButtonPosition(892) * 1000 + 0.5)
	local guard = SR.getButtonPosition(893) > 0.5
	local vol   = SR.getButtonPosition(894)

	local uhf = _data.radios[2]
	uhf.name       = "AN/ARC-164 UHF"
	uhf.freq       = on and (mhz * 1000000 + khz * 1000) or 0
	uhf.secFreq    = (on and guard) and 243.0 * 1000000 or 0
	uhf.modulation = 0                       -- AM
	uhf.volume     = math.max(0, math.min(1, vol))
	uhf.freqMin    = 225.000 * 1000000
	uhf.freqMax    = 399.975 * 1000000
	uhf.channel    = nil
	if SR.RadioModels and SR.RadioModels.AN_ARC164 then
		uhf.model = SR.RadioModels.AN_ARC164
	end

	-- expansion radio (server side controlled)
	local vhf = _data.radios[3]
	vhf.name       = "AN/ARC-186(V)"
	vhf.freq       = 124.8 * 1000000
	vhf.modulation = 0
	vhf.secFreq    = 121.5 * 1000000
	vhf.volume     = 1.0
	vhf.freqMin    = 116 * 1000000
	vhf.freqMax    = 151.975 * 1000000
	vhf.expansion  = true
	vhf.volMode    = 1
	vhf.freqMode   = 1
	if SR.RadioModels and SR.RadioModels.AN_ARC186 then
		vhf.model = SR.RadioModels.AN_ARC186
	end

	_data.control  = 0     -- radios are set in the cockpit
	_data.selected = 1

	-- engine noise in SRS
	local engine = SR.getAmbientVolumeEngine and SR.getAmbientVolumeEngine() or 0
	_data.ambient = { vol = (engine > 10) and 0.2 or 0, abType = 'jet' }

	return _data
end

local result = {}
function result.register(SR)
	SR.exporters["F-117A"] = exportRadioF117A
end
return result
