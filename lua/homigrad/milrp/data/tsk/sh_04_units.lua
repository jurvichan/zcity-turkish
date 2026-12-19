-- TSK starter unit tree (data only). Extend by adding lines; a parent must appear before its children.
-- kind is a unit type id; its display name is the phrase "milrp.unit_kind_<kind>".

local MRP = hg and hg.MRP
if not (MRP and MRP.Units and MRP.Units.Register) then
	ErrorNoHalt("[hg.MRP] data/tsk loaded before milrp/core; TSK units not registered\n")
	return
end

local function unit(branch, id, kind, parent)
	MRP.Units.Register("tsk", branch, id, {nameKey = "milrp.unit_" .. id, kind = kind, parent = parent})
end

-- Kara Kuvvetleri: tabur > bölük > takım > manga
unit("kara", "kara_1_tabur", "tabur")
unit("kara", "kara_1_boluk", "boluk", "kara_1_tabur")
unit("kara", "kara_1_takim", "takim", "kara_1_boluk")
unit("kara", "kara_1_1_manga", "manga", "kara_1_takim")
unit("kara", "kara_1_2_manga", "manga", "kara_1_takim")
unit("kara", "kara_2_takim", "takim", "kara_1_boluk")
unit("kara", "kara_2_1_manga", "manga", "kara_2_takim")
unit("kara", "kara_2_2_manga", "manga", "kara_2_takim")
unit("kara", "kara_destek_takim", "takim", "kara_1_boluk")

-- Hava Kuvvetleri: üs > filo, üs > üs koruma bölüğü > takım > manga
unit("hava", "hava_1_us", "us")
unit("hava", "hava_1_filo", "filo", "hava_1_us")
unit("hava", "hava_koruma_boluk", "boluk", "hava_1_us")
unit("hava", "hava_koruma_takim", "takim", "hava_koruma_boluk")
unit("hava", "hava_koruma_1_manga", "manga", "hava_koruma_takim")
unit("hava", "hava_koruma_2_manga", "manga", "hava_koruma_takim")

-- Jandarma: komando taburu > bölük > takım > manga; karakol on its own
unit("jandarma", "jandarma_komando_tabur", "tabur")
unit("jandarma", "jandarma_komando_boluk", "boluk", "jandarma_komando_tabur")
unit("jandarma", "jandarma_1_takim", "takim", "jandarma_komando_boluk")
unit("jandarma", "jandarma_1_1_manga", "manga", "jandarma_1_takim")
unit("jandarma", "jandarma_1_2_manga", "manga", "jandarma_1_takim")
unit("jandarma", "jandarma_2_takim", "takim", "jandarma_komando_boluk")
unit("jandarma", "jandarma_2_1_manga", "manga", "jandarma_2_takim")
unit("jandarma", "jandarma_2_2_manga", "manga", "jandarma_2_takim")
unit("jandarma", "jandarma_karakol", "karakol")

-- Özel Kuvvetler: grup > tabur > bölük > tim (simplified; the real structure is not public in detail)
unit("ozel_kuvvetler", "okk_1_grup", "grup")
unit("ozel_kuvvetler", "okk_1_tabur", "tabur", "okk_1_grup")
unit("ozel_kuvvetler", "okk_1_boluk", "boluk", "okk_1_tabur")
unit("ozel_kuvvetler", "okk_1_tim", "tim", "okk_1_boluk")
unit("ozel_kuvvetler", "okk_2_tim", "tim", "okk_1_boluk")
