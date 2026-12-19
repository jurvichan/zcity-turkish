-- Military RP characters (shared part). Contract: docs/milrp/contracts/character.md
-- Logic only; the create/select screen lives in lua/homigrad/milrp/character/view/ (another lane).
--
-- Load order: lua/autorun/loader.lua includes lua/homigrad/ alphabetically, files before sub-folders, so
-- milrp/character/ loads BEFORE milrp/core/ (the registry). Nothing here touches the registry at load
-- time: every hg.MRP.Factions / Branches / Ranks / Specialties / Units / Permissions access happens inside
-- a function at call time, and tolerates the registry being absent.
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Characters = hg.MRP.Characters or {}

local C = hg.MRP.Characters

C.NET_CREATE = "hg_mrp_char_create" -- client -> server
C.NET_SELECT = "hg_mrp_char_select" -- client -> server
C.NET_DELETE = "hg_mrp_char_delete" -- client -> server
C.NET_SYNC = "hg_mrp_char_sync" -- client -> server: send me my state
C.NET_STATE = "hg_mrp_char_state" -- server -> client: own characters and options
C.NET_RESULT = "hg_mrp_char_result" -- server -> client: answer to one request

C.NW_NAME = "mrp_char_name"
C.NW_FACTION = "mrp_faction"
C.NW_BRANCH = "mrp_branch"
C.NW_RANK = "mrp_rank"
C.NW_UNIT = "mrp_unit"

C.OP_CREATE, C.OP_SELECT, C.OP_DELETE = 1, 2, 3
C.OP_NAMES = {"create", "select", "delete"}

C.STATUS = {active = true, kia = true, discharged = true}

local hg_mrp_whitelist_all = CreateConVar("hg_mrp_whitelist_all", "0", {FCVAR_ARCHIVE, FCVAR_REPLICATED},
	"1: every faction and branch needs a whitelist entry to create a character (Military RP).", 0, 1)

-- Registry pieces, or nil when the registry (lua/homigrad/milrp/core/) is not loaded.
function C.Registry()
	local MRP = hg.MRP
	if not (MRP and MRP.Factions and MRP.Branches and MRP.Ranks) then return nil end

	return MRP
end

-- def or nil; never errors, even without a registry.
function C.GetFaction(factionId)
	local reg = C.Registry()
	if not reg or not isstring(factionId) then return nil end

	local ok, def = pcall(reg.Factions.Get, factionId)
	return ok and istable(def) and def or nil
end

function C.GetBranch(factionId, branchId)
	local reg = C.Registry()
	if not reg or not isstring(factionId) or not isstring(branchId) then return nil end

	local ok, def = pcall(reg.Branches.Get, factionId, branchId)
	return ok and istable(def) and def or nil
end

-- The rank a new character starts with: branch.startRank if it is on the ladder, else the lowest rank.
function C.GetStartRank(factionId, branchId)
	local reg = C.Registry()
	local branch = C.GetBranch(factionId, branchId)
	if not reg or not branch or not isstring(branch.rankLadder) then return nil end

	if isstring(branch.startRank) then
		local ok, def = pcall(reg.Ranks.Get, branch.rankLadder, branch.startRank)
		if ok and istable(def) then return branch.startRank end
	end

	local ok, ladder = pcall(reg.Ranks.GetLadder, branch.rankLadder)
	if not ok or not istable(ladder) or not istable(ladder[1]) then return nil end

	return ladder[1].id
end

local hg_mrp_whitelist_branches = CreateConVar("hg_mrp_whitelist_branches", "", {FCVAR_ARCHIVE, FCVAR_REPLICATED},
	"Space-separated faction/branch pairs that need a whitelist entry, e.g. \"tsk/ozel_kuvvetler\"; a bare faction id covers all its branches (Military RP).")

local function InConvarList(factionId, branchId)
	for entry in string.gmatch(hg_mrp_whitelist_branches:GetString(), "[^%s,;]+") do
		if entry == factionId or entry == factionId .. "/" .. tostring(branchId) then return true end
	end

	return false
end

-- Whitelist-only when: hg_mrp_whitelist_all is 1, the pair is in hg_mrp_whitelist_branches, or the data says so
-- (faction.whitelist / branch.whitelist = true in the registry definition).
function C.IsWhitelistOnly(factionId, branchId)
	if hg_mrp_whitelist_all:GetBool() then return true end
	if isstring(factionId) and InConvarList(factionId, branchId) then return true end

	local faction = C.GetFaction(factionId)
	if faction and faction.whitelist == true then return true end

	local branch = C.GetBranch(factionId, branchId)
	return (branch and branch.whitelist == true) and true or false
end

-- Every { faction = id, branch = id } pair of the registry, sorted by faction then by the faction's branch order.
function C.ListBranches()
	local reg = C.Registry()
	if not reg then return {} end

	local ok, factions = pcall(reg.Factions.GetAll)
	if not ok or not istable(factions) then return {} end

	local factionIds = {}
	for id in pairs(factions) do
		if isstring(id) then factionIds[#factionIds + 1] = id end
	end
	table.sort(factionIds)

	local list = {}
	for _, factionId in ipairs(factionIds) do
		local def = factions[factionId]
		local seen = {}

		-- the faction's own order first, then anything registered but not listed there
		for _, branchId in ipairs(istable(def) and istable(def.branches) and def.branches or {}) do
			if isstring(branchId) and not seen[branchId] and C.GetBranch(factionId, branchId) then
				seen[branchId] = true
				list[#list + 1] = {faction = factionId, branch = branchId}
			end
		end

		local okAll, all = pcall(reg.Branches.GetAll, factionId)
		if okAll and istable(all) then
			local rest = {}
			for branchId in pairs(all) do
				if isstring(branchId) and not seen[branchId] then rest[#rest + 1] = branchId end
			end
			table.sort(rest)

			for _, branchId in ipairs(rest) do
				list[#list + 1] = {faction = factionId, branch = branchId}
			end
		end
	end

	return list
end

-- Public view of any player's active character, read from NW variables (both realms).
-- Returns nil when the player has no active character.
function C.GetPublic(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return nil end

	local name = ply:GetNWString(C.NW_NAME, "")
	if name == "" then return nil end

	local unit = ply:GetNWString(C.NW_UNIT, "")

	return {
		name = name,
		faction = ply:GetNWString(C.NW_FACTION, ""),
		branch = ply:GetNWString(C.NW_BRANCH, ""),
		rank = ply:GetNWString(C.NW_RANK, ""),
		unit = unit ~= "" and unit or nil,
	}
end
