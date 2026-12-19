-- TSK rank ladders (data only). Sources and simplifications: docs/milrp/tsk-structure.md.
-- One ladder per rank system; branches pick one with rankLadder. Orders run lowest (1) to highest.
-- The ladder puts parallel career tracks (er / uzman / astsubay / subay) in one precedence order;
-- in reality nobody is promoted from one track into the next by a single step (see the doc).

local MRP = hg and hg.MRP
if not (MRP and MRP.Ranks and MRP.Ranks.RegisterLadder) then
	ErrorNoHalt("[hg.MRP] data/tsk loaded before milrp/core; TSK ranks not registered\n")
	return
end

local function rank(id, class)
	return {id = id, nameKey = "milrp.rank_" .. id, shortKey = "milrp.rank_" .. id .. "_short", class = class}
end

-- Kara Kuvvetleri, Hava Kuvvetleri and Özel Kuvvetler share the same rank names (926 and 3269 sayılı Kanun).
local standard = {
	rank("er", "er"),
	rank("onbasi", "er"),
	rank("cavus", "er"),
	rank("uzman_onbasi", "uzman"),
	rank("uzman_cavus", "uzman"),
	rank("astsubay_cavus", "astsubay"),
	rank("astsubay_kidemli_cavus", "astsubay"),
	rank("astsubay_ustcavus", "astsubay"),
	rank("astsubay_kidemli_ustcavus", "astsubay"),
	rank("astsubay_bascavus", "astsubay"),
	rank("astsubay_kidemli_bascavus", "astsubay"),
	rank("astegmen", "subay"),
	rank("tegmen", "subay"),
	rank("ustegmen", "subay"),
	rank("yuzbasi", "subay"),
	rank("binbasi", "subay"),
	rank("yarbay", "subay"),
	rank("albay", "subay"),
	rank("tuggeneral", "general"),
	rank("tumgeneral", "general"),
	rank("korgeneral", "general"),
	rank("orgeneral", "general"),
}

-- Jandarma: the same ladder plus the uzman jandarma grade (3466 sayılı Kanun) above the uzman erbaş ranks.
local jandarma = {}
for _, r in ipairs(standard) do
	jandarma[#jandarma + 1] = r
	if r.id == "uzman_cavus" then jandarma[#jandarma + 1] = rank("uzman_jandarma_cavus", "uzman") end
end

local function withOrder(list)
	local out = {}
	for i, r in ipairs(list) do
		out[i] = {id = r.id, nameKey = r.nameKey, shortKey = r.shortKey, class = r.class, order = i}
	end
	return out
end

MRP.Ranks.RegisterLadder("tsk_standard", withOrder(standard))
MRP.Ranks.RegisterLadder("tsk_jandarma", withOrder(jandarma))
