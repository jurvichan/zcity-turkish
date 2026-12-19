-- TSK uniforms (data only). Format: docs/milrp/contracts/soldier.md, "Üniforma verisi".
--
-- PLACEHOLDER. Every branch uses the "enhanced National Guard" models that the gamemode's content already ships
-- for the nationalguard / commanderforces classes (lua/homigrad/playerclass/classes/sh_nationalguard.lua), the most
-- soldier-like player models available today. The intended look is a modular ValveBiped clothing set (separate top,
-- legs and head models bonemerged onto a base body, see `parts`) with a custom TSK camouflage; replace the models and
-- add `parts` here when those assets exist. No code change is needed for that.
--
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

-- TEST: when the modular EFT clothing pack (Workshop 3749254767) is installed on the server, use its ValveBiped base
-- body instead, so the owner can check it against Z-City's ragdoll, wound and corpse systems. That pack's own script
-- attaches the clothing parts when a player has this model. Falls back to the placeholder when the pack is missing.
local eftBase = "models/eft/pmc/shared/sweater_bear0.mdl"
if SERVER and util.IsValidModel(eftBase) then
	natguard = eftBase
elseif CLIENT and file.Exists(eftBase, "GAME") then
	natguard = eftBase
end

-- Example of the final shape (not active):
-- uniform("kara", {
-- 	model = "models/tsk/body_male_01.mdl",                -- bare ValveBiped body
-- 	parts = {
-- 		top = {model = "models/tsk/top_m_dpm.mdl", skin = 0},
-- 		legs = {model = "models/tsk/legs_m_dpm.mdl"},
-- 		headgear = {model = "models/tsk/helmet_m.mdl", bodygroups = {cover = 1}},
-- 	},
-- 	overrides = {
-- 		rankClass = {subay = {parts = {headgear = {model = "models/tsk/beret_m.mdl"}}}},
-- 		specialty = {sihhiyeci = {parts = {armband = {model = "models/tsk/armband_medic.mdl"}}}},
-- 	},
-- })

uniform("kara", {
	placeholder = true,
	note = "enhancednatguard placeholder, olive player colour",
	model = natguard,
	playerColor = rgb(5, 65, 0),
})

uniform("hava", {
	placeholder = true,
	note = "enhancednatguard placeholder, grey-blue player colour",
	model = natguard,
	playerColor = rgb(70, 85, 110),
})

uniform("jandarma", {
	placeholder = true,
	note = "enhancednatguard placeholder, green-brown player colour",
	model = natguard,
	playerColor = rgb(60, 70, 35),
})

uniform("ozel_kuvvetler", {
	placeholder = true,
	note = "enhancednatguard placeholder, dark player colour",
	model = natguard,
	playerColor = rgb(35, 40, 30),
})
