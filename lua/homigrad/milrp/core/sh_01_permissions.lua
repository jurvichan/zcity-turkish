-- Military RP permission rules (shared, pure). Contract: docs/milrp/contracts/core.md, section 1.
-- Each Can* takes two character tables (see contract section 2) and returns ok, reasonKey.
-- reasonKey is a "milrp.perm_*" phrase key, also returned on success ("milrp.perm_ok") so callers can log it.
-- Staff (superadmin) override is the caller's job; these functions only state the in-character rule.

hg = hg or {}
hg.MRP = hg.MRP or {}

local MRP = hg.MRP
MRP.Permissions = MRP.Permissions or {}

local Perm = MRP.Permissions
local type = type

-- Server settings. Each is a rankId; the actor must hold this rank or higher on their own ladder.
-- If the value is not a rank on the actor's ladder, nobody qualifies (fail closed) and the reason says so.
Perm.Settings = {
	promote = {convar = "hg_mrp_promote_min_rank", default = "albay",
		help = "Lowest rank (rank id) that may promote or demote characters of the same branch"},
	assignUnit = {convar = "hg_mrp_assign_unit_min_rank", default = "yuzbasi",
		help = "Lowest rank (rank id) that may assign characters of the same branch to a unit"},
	grantSpecialty = {convar = "hg_mrp_grant_specialty_min_rank", default = "yuzbasi",
		help = "Lowest rank (rank id) that may grant or revoke specialties for characters of the same branch"},
}

if CreateConVar then
	for _, s in pairs(Perm.Settings) do
		if not ConVarExists or not ConVarExists(s.convar) then
			CreateConVar(s.convar, s.default, {FCVAR_ARCHIVE, FCVAR_REPLICATED}, s.help)
		end
	end
end

-- Tests may set Perm.Overrides[settingName] = rankId to avoid convars.
Perm.Overrides = Perm.Overrides or {}

function Perm.GetMinRank(settingName)
	local s = Perm.Settings[settingName]
	if not s then return nil end
	local over = Perm.Overrides[settingName]
	if type(over) == "string" then return over end
	local cv = GetConVar and GetConVar(s.convar)
	local value = cv and cv:GetString() or s.default
	value = string.lower(string.Trim and string.Trim(value) or value)
	if value == "" then value = s.default end
	return value
end

local function isChar(c)
	return type(c) == "table" and type(c.faction) == "string" and type(c.branch) == "string" and type(c.rank) == "string"
end

local function isActive(c)
	return c.status == nil or c.status == "active"
end

-- Shared checks for every action: both valid and active, not the same character, same faction and branch,
-- actor at or above the configured minimum and strictly above the target. Returns ladderId or nil, reasonKey.
local function baseCheck(actor, target, settingName)
	if not isChar(actor) or not isChar(target) then return nil, "milrp.perm_invalid" end
	if not isActive(actor) or not isActive(target) then return nil, "milrp.perm_inactive" end
	if actor == target or (actor.id ~= nil and actor.id == target.id) then return nil, "milrp.perm_self" end
	if actor.faction ~= target.faction or actor.branch ~= target.branch then return nil, "milrp.perm_other_branch" end

	local ladderId = MRP.Branches.GetLadderId(actor.faction, actor.branch)
	if not ladderId then return nil, "milrp.perm_invalid" end
	if not MRP.Ranks.Get(ladderId, actor.rank) or not MRP.Ranks.Get(ladderId, target.rank) then
		return nil, "milrp.perm_unknown_rank"
	end

	local minRank = Perm.GetMinRank(settingName)
	local cmp = MRP.Ranks.Compare(ladderId, actor.rank, minRank)
	if cmp == nil then return nil, "milrp.perm_config" end
	if cmp < 0 then return nil, "milrp.perm_actor_rank_low" end

	if MRP.Ranks.Compare(ladderId, target.rank, actor.rank) >= 0 then return nil, "milrp.perm_target_outranks" end
	return ladderId
end

-- Promotion or demotion inside the actor's own branch. The new rank must be at least one step below the actor.
function Perm.CanPromote(actorChar, targetChar, newRankId)
	local ladderId, reason = baseCheck(actorChar, targetChar, "promote")
	if not ladderId then return false, reason end
	if not MRP.Ranks.Get(ladderId, newRankId) then return false, "milrp.perm_unknown_rank" end
	if newRankId == targetChar.rank then return false, "milrp.perm_same_rank" end
	if MRP.Ranks.Compare(ladderId, newRankId, actorChar.rank) >= 0 then return false, "milrp.perm_not_below_actor" end
	return true, "milrp.perm_ok"
end

-- unitId nil removes the target from their unit.
function Perm.CanAssignUnit(actorChar, targetChar, unitId)
	local ladderId, reason = baseCheck(actorChar, targetChar, "assignUnit")
	if not ladderId then return false, reason end
	if unitId ~= nil then
		local unit = MRP.Units.Get(targetChar.faction, unitId)
		if not unit then return false, "milrp.perm_unknown_unit" end
		if unit.branch ~= targetChar.branch then return false, "milrp.perm_unit_other_branch" end
	end
	if targetChar.unit == unitId then return false, "milrp.perm_same_unit" end
	return true, "milrp.perm_ok"
end

local function specialtyCheck(actorChar, targetChar, specialtyId)
	local ladderId, reason = baseCheck(actorChar, targetChar, "grantSpecialty")
	if not ladderId then return false, reason end
	if not MRP.Specialties.Get(specialtyId) then return false, "milrp.perm_unknown_specialty" end
	if not MRP.Branches.AllowsSpecialty(targetChar.faction, targetChar.branch, specialtyId) then
		return false, "milrp.perm_specialty_not_allowed"
	end
	return true
end

function Perm.CanGrantSpecialty(actorChar, targetChar, specialtyId)
	local ok, reason = specialtyCheck(actorChar, targetChar, specialtyId)
	if not ok then return false, reason end
	if type(targetChar.specialties) == "table" and targetChar.specialties[specialtyId] then
		return false, "milrp.perm_has_specialty"
	end
	return true, "milrp.perm_ok"
end

-- Not in the contract; added so revoking follows the same rule as granting.
function Perm.CanRevokeSpecialty(actorChar, targetChar, specialtyId)
	local ok, reason = specialtyCheck(actorChar, targetChar, specialtyId)
	if not ok then return false, reason end
	if type(targetChar.specialties) ~= "table" or not targetChar.specialties[specialtyId] then
		return false, "milrp.perm_lacks_specialty"
	end
	return true, "milrp.perm_ok"
end

-- Helpers for other lanes: does this character hold a medic specialty / what profession do their specialties give?
function Perm.IsMedicChar(char)
	if type(char) ~= "table" or type(char.specialties) ~= "table" then return false end
	for id, has in pairs(char.specialties) do
		local s = has and MRP.Specialties.Get(id)
		if s and s.isMedic then return true end
	end
	return false
end
