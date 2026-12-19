-- Military RP soldier (server): turns the active character into a soldier in the world.
-- Contract: docs/milrp/contracts/soldier.md. Only active while the persistent world is on (zb_persistent 1);
-- with zb_persistent 0 none of these hooks does anything, so round modes behave as before.
--
-- Uses hg.MRP.Characters (milrp/character/) and the registry only at runtime, never at file load.

hg = hg or {}
hg.MRP = hg.MRP or {}

local MRP = hg.MRP
local S = MRP.Soldier
local U = MRP.Uniforms

local cvNameFormat = CreateConVar("hg_mrp_name_format", "{rank} {name}", FCVAR_ARCHIVE,
	"In-world name of a soldier (Military RP). Tokens: {rank} short rank, {rankfull} full rank, {name}, {unit}.")

local function IsPersistent()
	return (zb and zb.IsPersistent and zb.IsPersistent()) and true or false
end

local function Chars()
	return MRP.Characters
end

local function ActiveChar(ply)
	local C = Chars()
	if not (C and C.GetActive) or not IsValid(ply) then return nil end
	local char = C.GetActive(ply)
	return istable(char) and char or nil
end

local function RankDef(char)
	local ladder = MRP.Branches and MRP.Branches.GetLadderId(char.faction, char.branch)
	return ladder and MRP.Ranks.Get(ladder, char.rank) or nil
end

local function Phrase(key)
	if not isstring(key) then return nil end
	return (hg.L and hg.L(key)) or key
end

function S.IsSoldier(ply)
	return IsValid(ply) and ply.PlayerClassName == S.CLASS
end

--\\ Identity
	-- Built in the server language (hg_language): PlayerName is one string every client sees.
	function S.BuildName(char)
		if not istable(char) then return "" end
		local rank = RankDef(char)
		local unit = char.unit and MRP.Units and MRP.Units.Get(char.faction, char.unit)

		return S.FormatName(cvNameFormat:GetString(), {
			name = char.name,
			rank = rank and Phrase(rank.shortKey) or nil,
			rankfull = rank and Phrase(rank.nameKey) or nil,
			unit = unit and Phrase(unit.shortKey or unit.nameKey) or nil,
		})
	end

	local function ApplyName(ply, char)
		local name = S.BuildName(char)
		if name ~= "" then ply:SetNWString("PlayerName", name) end
	end

	cvars.AddChangeCallback("hg_mrp_name_format", function()
		for _, ply in player.Iterator() do
			local char = S.IsSoldier(ply) and ActiveChar(ply)
			if char then ApplyName(ply, char) end
		end
	end, "hg_mrp_soldier")
--//

--\\ Specialties -> ply.Profession
	-- Existing code checks a single ply.Profession ("doctor", "builder", ...). The highest-priority profession of
	-- the character's specialties goes there (S.ProfessionPriority); HasProfession answers for every one of them.
	local function ApplyProfession(ply, char)
		local set, best = S.ProfessionsOf(char and char.specialties)
		ply.MRP_Professions = set
		if best or ply.MRP_ProfessionSet then
			ply.Profession = best
			ply.MRP_ProfessionSet = best ~= nil or nil
		end
	end

	local function ClearProfession(ply)
		if ply.MRP_ProfessionSet then ply.Profession = nil end
		ply.MRP_ProfessionSet = nil
		ply.MRP_Professions = nil
	end

	function S.HasProfession(ply, name)
		if not IsValid(ply) or not isstring(name) then return false end
		if ply.MRP_Professions then return ply.MRP_Professions[name] == true end
		return ply.Profession == name
	end
--//

--\\ Uniform
	-- Sets the base model, skin, bodygroups, submaterials and player colour on the server. Bonemerged parts are drawn
	-- by the client view lane from the key in NW "mrp_uniform" (hg.MRP.Uniforms.GetFor on the client).
	function S.ApplyUniform(ply, uniform)
		if not IsValid(ply) or not istable(uniform) then return false end

		local mdl = uniform.model
		if isstring(mdl) and util.IsValidModel(mdl) then
			util.PrecacheModel(mdl)
			if ply:GetModel() ~= mdl then ply:SetModel(mdl) end
		elseif isstring(mdl) then
			ErrorNoHalt("[hg.MRP] uniform " .. tostring(uniform.key) .. ": model " .. mdl .. " is missing; keeping " .. ply:GetModel() .. "\n")
		end

		ply:SetSubMaterial()
		ply:SetBodyGroups("00000000000000000000")
		ply:SetSkin(math.Clamp(uniform.skin or 0, 0, math.max(ply:SkinCount() - 1, 0)))

		for k, v in pairs(uniform.bodygroups or {}) do
			local index = isnumber(k) and k or ply:FindBodygroupByName(k)
			if index and index >= 0 and index < ply:GetNumBodyGroups() then
				ply:SetBodygroup(index, math.Clamp(v, 0, math.max(ply:GetBodygroupCount(index) - 1, 0)))
			end
		end

		for index, path in pairs(uniform.submaterials or {}) do
			ply:SetSubMaterial(index, path)
		end

		local clr = uniform.playerColor
		if clr then
			local vec = Vector(clr.r / 255, clr.g / 255, clr.b / 255)
			ply:SetPlayerColor(vec)
			ply:SetNWVector("PlayerColor", vec)
		end

		-- free-choice accessories from the appearance menu do not belong on a uniform
		if ply.SetNetVar then ply:SetNetVar("Accessories", "") end
		return true
	end
--//

--\\ Applying the character
	-- Everything except the class itself: uniform key, name, profession. Safe on a dead or held player.
	local function ApplyData(ply, char)
		local uniform = U.ResolveChar(char)
		ply.MRP_Uniform = uniform
		ply:SetNWString(S.NW_UNIFORM, uniform and uniform.key or "")
		ApplyName(ply, char)
		ApplyProfession(ply, char)
		return uniform
	end

	-- Called by the class On (server). Returns false when there is no active character.
	function S.OnClassOn(ply)
		local char = ActiveChar(ply)
		if not char then return false end

		local uniform = ApplyData(ply, char)
		if uniform then S.ApplyUniform(ply, uniform) end
		return true
	end

	function S.OnClassOff(ply)
		ClearProfession(ply)
		ply.MRP_Uniform = nil
		ply:SetNWString(S.NW_UNIFORM, "")
	end

	-- Give (or give again) the class to a living player with an active character.
	function S.Apply(ply)
		if not IsPersistent() or not IsValid(ply) or not ply:Alive() or ply.MRP_CharHeld then return false end
		local char = ActiveChar(ply)
		if not char then return false end

		local uniform = U.ResolveChar(char)
		ply:SetPlayerClass(S.CLASS, {uniform = uniform and uniform.key or ""})
		return true
	end

	function S.GetLoadoutContext(ply)
		local char = ActiveChar(ply)
		if not char then return nil end

		local rank = RankDef(char)
		local specialties = {}
		for id in pairs(char.specialties or {}) do specialties[id] = true end

		return {
			faction = char.faction,
			branch = char.branch,
			rank = char.rank,
			rankClass = rank and rank.class or nil,
			unit = char.unit,
			specialties = specialties,
		}
	end

	hook.Add("HG_MRP_CharacterLoaded", "hg_mrp_soldier", function(ply, char)
		if not IsPersistent() or not IsValid(ply) then return end

		-- a held (spectating) or dead player gets the class when they spawn
		if ply:Alive() and not ply.MRP_CharHeld then
			S.Apply(ply)
		else
			ApplyData(ply, char)
		end
	end)

	hook.Add("HG_MRP_CharacterUnloaded", "hg_mrp_soldier", function(ply)
		if not IsValid(ply) then return end
		if S.IsSoldier(ply) then
			ply:SetPlayerClass()
		else
			S.OnClassOff(ply)
		end
	end)

	hook.Add("HG_MRP_CharacterChanged", "hg_mrp_soldier", function(ply, char, field)
		if not IsPersistent() or not IsValid(ply) or not istable(char) then return end
		local active = ActiveChar(ply)
		if not active or active.id ~= char.id then return end

		local oldKey = ply:GetNWString(S.NW_UNIFORM, "")
		local uniform = ApplyData(ply, active)
		local newKey = uniform and uniform.key or ""

		-- a promotion or a new specialty can change the look: re-apply the class only then
		if S.IsSoldier(ply) and ply:Alive() and newKey ~= oldKey then
			S.Apply(ply)
		end
	end)

	hook.Add("PlayerSpawn", "hg_mrp_soldier", function(ply)
		-- OverrideSpawn: getting up from a ragdoll re-spawns in place; the class is still set
		if OverrideSpawn or not IsPersistent() or not IsValid(ply) then return end

		-- after GM:PlayerSpawn, the mode and the character hold (all run in this frame)
		timer.Simple(0, function()
			if not IsValid(ply) or OverrideSpawn then return end
			S.Apply(ply)
		end)
	end)

	-- Corpses and fake ragdolls: fake/sv_tier_0.lua already copies NW "PlayerName"; add the uniform key so the
	-- view lane can dress the ragdoll the same way.
	hook.Add("Ragdoll_Create", "hg_mrp_soldier", function(ply, ragdoll)
		if not IsValid(ply) or not ply:IsPlayer() or not IsValid(ragdoll) then return end
		local key = ply:GetNWString(S.NW_UNIFORM, "")
		if key ~= "" then ragdoll:SetNWString(S.NW_UNIFORM, key) end
	end)
--//

--\\ No free appearance while in uniform
	-- Answered for the hook the appearance code is asked to run before changing a player's model or name
	-- (HG_CanChangeAppearance(ply) -> false blocks). See docs/milrp/contracts/soldier.md, "Görünüm kilidi".
	hook.Add("HG_CanChangeAppearance", "hg_mrp_soldier", function(ply)
		if IsPersistent() and S.IsSoldier(ply) then
			if ply.ChatPrintL and (ply.MRP_NextLockHint or 0) < CurTime() then
				ply.MRP_NextLockHint = CurTime() + 5
				ply:ChatPrintL("milrp.soldier_appearance_locked")
			end
			return false
		end
	end)
--//
