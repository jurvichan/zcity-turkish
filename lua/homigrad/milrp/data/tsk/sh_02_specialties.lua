-- TSK specialties (branş / sınıf), data only. Which branch may hold which is set in sh_03_faction.lua.
-- profession: value the character lane may copy to ply.Profession ("doctor" turns on the existing medic bonuses).

local MRP = hg and hg.MRP
if not (MRP and MRP.Specialties and MRP.Specialties.Register) then
	ErrorNoHalt("[hg.MRP] data/tsk loaded before milrp/core; TSK specialties not registered\n")
	return
end

local function specialty(id, extra)
	local def = {nameKey = "milrp.spec_" .. id, shortKey = "milrp.spec_" .. id .. "_short"}
	for k, v in pairs(extra or {}) do def[k] = v end
	MRP.Specialties.Register(id, def)
end

specialty("piyade")
specialty("komando")
specialty("ozel_kuvvetler")
specialty("sihhiyeci", {profession = "doctor", isMedic = true})
specialty("keskin_nisanci")
specialty("surucu")
specialty("topcu")
specialty("havanci")
specialty("zirhli")
specialty("istihkam")
specialty("muhabere")
specialty("hava_savunma")
specialty("pilot")
specialty("iha_operatoru")
specialty("ucak_bakim")
specialty("asayis")
