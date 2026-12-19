-- TSK faction and its four branches (data only). No Navy by owner decision.
-- Real subordination (MSB / Genelkurmay / İçişleri) is documented in docs/milrp/tsk-structure.md.

local MRP = hg and hg.MRP
if not (MRP and MRP.Factions and MRP.Factions.Register) then
	ErrorNoHalt("[hg.MRP] data/tsk loaded before milrp/core; TSK faction not registered\n")
	return
end

MRP.Factions.Register("tsk", {
	nameKey = "milrp.faction_tsk",
	shortKey = "milrp.faction_tsk_short",
	branches = {"kara", "hava", "jandarma", "ozel_kuvvetler"},
	color = Color and Color(200, 16, 46) or {r = 200, g = 16, b = 46, a = 255},
})

MRP.Branches.Register("tsk", "kara", {
	nameKey = "milrp.branch_kara",
	shortKey = "milrp.branch_kara_short",
	rankLadder = "tsk_standard",
	specialties = {"piyade", "komando", "sihhiyeci", "keskin_nisanci", "surucu", "topcu", "havanci", "zirhli",
		"istihkam", "muhabere", "hava_savunma", "pilot", "iha_operatoru"},
})

MRP.Branches.Register("tsk", "hava", {
	nameKey = "milrp.branch_hava",
	shortKey = "milrp.branch_hava_short",
	rankLadder = "tsk_standard",
	specialties = {"sihhiyeci", "surucu", "muhabere", "hava_savunma", "pilot", "iha_operatoru", "ucak_bakim"},
})

MRP.Branches.Register("tsk", "jandarma", {
	nameKey = "milrp.branch_jandarma",
	shortKey = "milrp.branch_jandarma_short",
	rankLadder = "tsk_jandarma",
	specialties = {"piyade", "komando", "sihhiyeci", "keskin_nisanci", "surucu", "havanci", "muhabere", "pilot",
		"iha_operatoru", "asayis"},
})

MRP.Branches.Register("tsk", "ozel_kuvvetler", {
	nameKey = "milrp.branch_ozel_kuvvetler",
	shortKey = "milrp.branch_ozel_kuvvetler_short",
	rankLadder = "tsk_standard",
	specialties = {"ozel_kuvvetler", "piyade", "komando", "sihhiyeci", "keskin_nisanci", "surucu", "havanci",
		"muhabere"},
})
