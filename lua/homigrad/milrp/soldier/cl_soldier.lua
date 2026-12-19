-- Military RP soldier (client, data only). Contract: docs/milrp/contracts/soldier.md.
-- No drawing here: the view lane (milrp/soldier/view/) reads these functions and the HG_MRP_UniformChanged hook.

hg = hg or {}
hg.MRP = hg.MRP or {}

local MRP = hg.MRP
-- cl_ sorts before sh_, so this file loads first: create the tables sh_soldier.lua fills in.
MRP.Soldier = MRP.Soldier or {}
MRP.Uniforms = MRP.Uniforms or {}
local S = MRP.Soldier
local U = MRP.Uniforms

local function Phrase(key)
	if not isstring(key) then return nil end
	return (hg.L and hg.L(key)) or key
end

-- Resolved uniform of a player or of a ragdoll (corpse / fake) that carries a uniform key, or nil.
-- Returns a new table each call; cache it per key (uniform.key) if you call it every frame.
function U.GetFor(ent)
	if not IsValid(ent) then return nil end

	local key = ent.MRP_UniformKey
	if not key or key == "" then key = ent:GetNWString(S.NW_UNIFORM, "") end
	if key == "" then return nil end

	return U.ResolveKey(key)
end

function U.GetKey(ent)
	if not IsValid(ent) then return nil end
	local key = ent.MRP_UniformKey
	if not key or key == "" then key = ent:GetNWString(S.NW_UNIFORM, "") end
	return key ~= "" and key or nil
end

-- Called by the class On/Off on this client (sh_mrp_soldier.lua).
function S.SetClientUniform(ply, key)
	if not IsValid(ply) then return end
	key = isstring(key) and key ~= "" and key or nil
	if ply.MRP_UniformKey == key then return end
	ply.MRP_UniformKey = key
	hook.Run("HG_MRP_UniformChanged", ply, key and U.ResolveKey(key) or nil)
end

function S.IsSoldier(ply)
	return IsValid(ply) and ply.PlayerClassName == S.CLASS
end

-- Scoreboard / name tag data for any player with an active character, or nil.
-- { name, rankShort, rankName, rankClass, unitShort, unitName, branchShort, branchName, factionShort, color }
function S.GetPublicLabel(ply)
	local C = MRP.Characters
	local pub = C and C.GetPublic and C.GetPublic(ply)
	if not pub then return nil end

	local faction = MRP.Factions.Get(pub.faction)
	local branch = MRP.Branches.Get(pub.faction, pub.branch)
	local ladder = branch and branch.rankLadder
	local rank = ladder and MRP.Ranks.Get(ladder, pub.rank)
	local unit = pub.unit and MRP.Units.Get(pub.faction, pub.unit)

	local color = (branch and branch.color) or (faction and faction.color) or color_white

	return {
		name = pub.name,
		rankShort = rank and Phrase(rank.shortKey) or pub.rank,
		rankName = rank and Phrase(rank.nameKey) or pub.rank,
		rankClass = rank and rank.class or nil,
		unitShort = unit and Phrase(unit.shortKey or unit.nameKey) or nil,
		unitName = unit and Phrase(unit.nameKey) or nil,
		branchShort = branch and Phrase(branch.shortKey) or pub.branch,
		branchName = branch and Phrase(branch.nameKey) or pub.branch,
		factionShort = faction and Phrase(faction.shortKey) or pub.faction,
		color = color,
	}
end

-- Only the local player's own specialties are known on the client (character view state); others -> false.
function S.HasProfession(ply, name)
	if not IsValid(ply) or not isstring(name) then return false end
	if ply ~= LocalPlayer() then return false end

	local C = MRP.Characters
	local state = C and C.GetViewState and C.GetViewState()
	local active = state and state.active
	if not active then return false end

	local set = S.ProfessionsOf(active.specialties)
	return set[name] == true
end
