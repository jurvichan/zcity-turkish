-- TSK uniforms (data only). Format: docs/milrp/contracts/soldier.md, "Üniforma verisi".
-- This folder loads before milrp/soldier/ (alphabetical), so definitions are queued until the API exists.

local MRP = hg and hg.MRP
if not MRP then
	ErrorNoHalt("[hg.MRP] data/tsk loaded before milrp/core; TSK uniforms not registered\n")
	return
end

local function uniform(branchId, def)
	if MRP.Uniforms and MRP.Uniforms.Register then
		MRP.Uniforms.Register("tsk", branchId, def)
	else
		MRP._uniformQueue = MRP._uniformQueue or {}
		MRP._uniformQueue[#MRP._uniformQueue + 1] = {"tsk", branchId, def}
	end
end

local function rgb(r, g, b)
	return Color and Color(r, g, b) or {r = r, g = g, b = b, a = 255}
end

local natguard = {}
for i = 1, 9 do
	natguard[i] = "models/dejtriyev/enhancednatguard/male_0" .. i .. ".mdl"
end

-- Workshop 3749254767. Keep the complete National Guard model if any mesh is missing.
local function available(path)
	if SERVER then return util.IsValidModel(path) end
	return CLIENT and file.Exists(path, "GAME")
end

local base = "models/eft/pmc/shared/sweater_bear0.mdl"
local function outfit(branch, color, top, pants, head)
	top = "models/eft/pmc/top/" .. top .. ".mdl"
	pants = "models/eft/pmc/pants/" .. pants .. ".mdl"
	head = "models/eft/pmc/head/" .. head .. ".mdl"

	if not (available(base) and available(top) and available(pants) and available(head)) then
		uniform(branch, {model = natguard, playerColor = color, placeholder = true})
		return
	end

	uniform(branch, {
		model = base,
		playerColor = color,
		-- Blank Head, Body and Pants. Group 3 is the pack's permanent shadow mesh.
		bodygroups = {[0] = 1, [1] = 1, [2] = 1},
		parts = {
			top = {model = top},
			legs = {model = pants},
			head = {model = head},
		},
	})
end

outfit("kara", rgb(5, 65, 0), "top_bear_polevoi", "pants_bear_polevoi", "bear_0")
outfit("hava", rgb(70, 85, 110), "top_usec_nightpatrol", "pants_usec_velocity_grey", "usec_1")
outfit("jandarma", rgb(60, 70, 35), "top_bear_sumrak", "pants_bear_sumrak", "bear_1")
outfit("ozel_kuvvetler", rgb(35, 40, 30), "top_usec_carinthiasoftshell_mc", "pants_usec_raider_multicam", "usec_3")
