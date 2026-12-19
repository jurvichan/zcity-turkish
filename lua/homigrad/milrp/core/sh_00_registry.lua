-- Military RP registry: factions, branches, rank ladders, specialties and units (shared).
-- Contract: docs/milrp/contracts/core.md, section 1. Everything is data; no army-specific logic lives here.
--
-- Load order: lua/autorun/loader.lua includes a folder's files before its sub-folders, both in name order,
-- so milrp/core/ (this file first, "sh_00") runs before milrp/data/<army>/ registers into it.
-- Register* validate their input, print one console error for a bad definition and return false.
-- Get* never throw: any bad argument returns nil (or an empty table for the GetAll/GetLadder style calls).

hg = hg or {}
hg.MRP = hg.MRP or {}

local MRP = hg.MRP
local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring

MRP.Factions = MRP.Factions or {}
MRP.Branches = MRP.Branches or {}
MRP.Ranks = MRP.Ranks or {}
MRP.Specialties = MRP.Specialties or {}
MRP.Units = MRP.Units or {}

-- Storage survives Lua autorefresh; data files simply register again and overwrite.
MRP._registry = MRP._registry or {
	factions = {},     -- [factionId] = def
	branches = {},     -- [factionId] = { [branchId] = def }
	ladders = {},      -- [ladderId] = { list = { rank, ... }, byId = { [rankId] = rank } }
	specialties = {},  -- [specialtyId] = def
	units = {},        -- [factionId] = { [unitId] = def }
}

local store = MRP._registry

local RANK_CLASSES = {er = true, uzman = true, astsubay = true, subay = true, general = true}
MRP.RankClasses = {"er", "uzman", "astsubay", "subay", "general"}

local function regError(what, id, message)
	local text = "[hg.MRP] " .. what .. " '" .. tostring(id) .. "' not registered: " .. message .. "\n"
	if ErrorNoHalt then ErrorNoHalt(text) else io.stderr:write(text) end
	return false
end

-- Ids are stored in the database: lower-case ASCII snake_case, starting with a letter, at most 32 bytes.
local function isId(v)
	return type(v) == "string" and #v <= 32 and v:match("^[a-z][a-z0-9_]*$") ~= nil
end
MRP.IsValidId = isId

local function isKey(v)
	return type(v) == "string" and v ~= "" and #v <= 128
end

local function copyIdList(list)
	if type(list) ~= "table" then return nil end
	local out, seen = {}, {}
	for i, v in ipairs(list) do
		if not isId(v) or seen[v] then return nil end
		seen[v] = true
		out[i] = v
	end
	return out
end

local function shallowCopy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end

--\\ Factions
	function MRP.Factions.Register(id, def)
		if not isId(id) then return regError("Faction", id, "id must be lower-case snake_case (max 32)") end
		if type(def) ~= "table" then return regError("Faction", id, "definition must be a table") end
		if not isKey(def.nameKey) or not isKey(def.shortKey) then return regError("Faction", id, "nameKey and shortKey are required strings") end
		local branches = copyIdList(def.branches or {})
		if not branches then return regError("Faction", id, "branches must be a list of unique ids") end
		if def.color ~= nil and type(def.color) ~= "table" then return regError("Faction", id, "color must be a Color or nil") end

		local out = shallowCopy(def)
		out.id = id
		out.branches = branches
		store.factions[id] = out
		store.branches[id] = store.branches[id] or {}
		store.units[id] = store.units[id] or {}
		return true
	end

	function MRP.Factions.Get(id)
		if type(id) ~= "string" then return nil end
		return store.factions[id]
	end

	function MRP.Factions.GetAll()
		return store.factions
	end

--\\ Rank ladders
	-- Each entry may be keyed ({ id = , nameKey = , shortKey = , class = , order = }) or positional
	-- ({ id, nameKey, shortKey, class, order }); it is stored keyed. Orders must be 1..n with no gaps.
	function MRP.Ranks.RegisterLadder(ladderId, entries)
		if not isId(ladderId) then return regError("Rank ladder", ladderId, "id must be lower-case snake_case (max 32)") end
		if type(entries) ~= "table" or #entries == 0 then return regError("Rank ladder", ladderId, "needs a non-empty list of ranks") end

		local list, byId = {}, {}
		for i, e in ipairs(entries) do
			if type(e) ~= "table" then return regError("Rank ladder", ladderId, "entry " .. i .. " is not a table") end
			local r = {
				id = e.id or e[1],
				nameKey = e.nameKey or e[2],
				shortKey = e.shortKey or e[3],
				class = e.class or e[4],
				order = e.order or e[5],
			}
			for k, v in pairs(e) do
				if type(k) == "string" and r[k] == nil then r[k] = v end
			end
			if not isId(r.id) then return regError("Rank ladder", ladderId, "entry " .. i .. " has an invalid id") end
			if byId[r.id] then return regError("Rank ladder", ladderId, "duplicate rank id '" .. r.id .. "'") end
			if not isKey(r.nameKey) or not isKey(r.shortKey) then return regError("Rank ladder", ladderId, "rank '" .. r.id .. "' needs nameKey and shortKey") end
			if not RANK_CLASSES[r.class] then return regError("Rank ladder", ladderId, "rank '" .. r.id .. "' has unknown class '" .. tostring(r.class) .. "'") end
			if type(r.order) ~= "number" or r.order % 1 ~= 0 or r.order < 1 then return regError("Rank ladder", ladderId, "rank '" .. r.id .. "' needs an integer order >= 1") end
			if list[r.order] then return regError("Rank ladder", ladderId, "two ranks share order " .. r.order) end
			r.ladder = ladderId
			list[r.order] = r
			byId[r.id] = r
		end
		for i = 1, #entries do
			if not list[i] then return regError("Rank ladder", ladderId, "orders must run 1.." .. #entries .. " without gaps (missing " .. i .. ")") end
		end

		store.ladders[ladderId] = {list = list, byId = byId}
		return true
	end

	function MRP.Ranks.Get(ladderId, rankId)
		if type(ladderId) ~= "string" or type(rankId) ~= "string" then return nil end
		local ladder = store.ladders[ladderId]
		return ladder and ladder.byId[rankId] or nil
	end

	-- Ordered array, lowest first. Empty table for an unknown ladder. Treat as read-only.
	function MRP.Ranks.GetLadder(ladderId)
		local ladder = type(ladderId) == "string" and store.ladders[ladderId]
		return ladder and ladder.list or {}
	end

	function MRP.Ranks.LadderExists(ladderId)
		return type(ladderId) == "string" and store.ladders[ladderId] ~= nil
	end

	-- -1 if a is lower than b, 0 if equal, 1 if higher; nil if either rank is not on the ladder.
	function MRP.Ranks.Compare(ladderId, a, b)
		local ra, rb = MRP.Ranks.Get(ladderId, a), MRP.Ranks.Get(ladderId, b)
		if not ra or not rb then return nil end
		if ra.order < rb.order then return -1 end
		if ra.order > rb.order then return 1 end
		return 0
	end

	function MRP.Ranks.Next(ladderId, rankId)
		local r = MRP.Ranks.Get(ladderId, rankId)
		if not r then return nil end
		local up = store.ladders[ladderId].list[r.order + 1]
		return up and up.id or nil
	end

	function MRP.Ranks.Prev(ladderId, rankId)
		local r = MRP.Ranks.Get(ladderId, rankId)
		if not r then return nil end
		local down = store.ladders[ladderId].list[r.order - 1]
		return down and down.id or nil
	end

--\\ Specialties
	function MRP.Specialties.Register(id, def)
		if not isId(id) then return regError("Specialty", id, "id must be lower-case snake_case (max 32)") end
		if type(def) ~= "table" then return regError("Specialty", id, "definition must be a table") end
		if not isKey(def.nameKey) or not isKey(def.shortKey) then return regError("Specialty", id, "nameKey and shortKey are required strings") end
		if def.profession ~= nil and not isId(def.profession) then return regError("Specialty", id, "profession must be an id string or nil") end
		if def.isMedic ~= nil and type(def.isMedic) ~= "boolean" then return regError("Specialty", id, "isMedic must be a boolean") end

		local out = shallowCopy(def)
		out.id = id
		out.isMedic = def.isMedic == true
		store.specialties[id] = out
		return true
	end

	function MRP.Specialties.Get(id)
		if type(id) ~= "string" then return nil end
		return store.specialties[id]
	end

	function MRP.Specialties.GetAll()
		return store.specialties
	end

--\\ Branches
	-- The rank ladder and every listed specialty must be registered first.
	function MRP.Branches.Register(factionId, id, def)
		local label = tostring(factionId) .. "/" .. tostring(id)
		if not store.factions[factionId] then return regError("Branch", label, "faction is not registered") end
		if not isId(id) then return regError("Branch", label, "id must be lower-case snake_case (max 32)") end
		if type(def) ~= "table" then return regError("Branch", label, "definition must be a table") end
		if not isKey(def.nameKey) or not isKey(def.shortKey) then return regError("Branch", label, "nameKey and shortKey are required strings") end
		if not store.ladders[def.rankLadder] then return regError("Branch", label, "rankLadder '" .. tostring(def.rankLadder) .. "' is not registered") end
		local specialties = copyIdList(def.specialties or {})
		if not specialties then return regError("Branch", label, "specialties must be a list of unique ids") end
		for _, s in ipairs(specialties) do
			if not store.specialties[s] then return regError("Branch", label, "specialty '" .. s .. "' is not registered") end
		end

		local out = shallowCopy(def)
		out.id = id
		out.faction = factionId
		out.specialties = specialties
		out.specialtySet = {}
		for _, s in ipairs(specialties) do out.specialtySet[s] = true end
		store.branches[factionId][id] = out

		local fac = store.factions[factionId]
		local listed = false
		for _, b in ipairs(fac.branches) do
			if b == id then listed = true break end
		end
		if not listed then fac.branches[#fac.branches + 1] = id end
		return true
	end

	function MRP.Branches.Get(factionId, id)
		if type(factionId) ~= "string" or type(id) ~= "string" then return nil end
		local branches = store.branches[factionId]
		return branches and branches[id] or nil
	end

	function MRP.Branches.GetAll(factionId)
		return type(factionId) == "string" and store.branches[factionId] or {}
	end

	-- Convenience: the rank ladder id a branch uses, or nil.
	function MRP.Branches.GetLadderId(factionId, id)
		local b = MRP.Branches.Get(factionId, id)
		return b and b.rankLadder or nil
	end

	function MRP.Branches.AllowsSpecialty(factionId, id, specialtyId)
		local b = MRP.Branches.Get(factionId, id)
		return b ~= nil and type(specialtyId) == "string" and b.specialtySet[specialtyId] == true
	end

--\\ Units
	-- A parent must be registered first, in the same faction and branch, so the tree cannot form a cycle.
	function MRP.Units.Register(factionId, branchId, id, def)
		local label = tostring(factionId) .. "/" .. tostring(branchId) .. "/" .. tostring(id)
		if not MRP.Branches.Get(factionId, branchId) then return regError("Unit", label, "faction/branch is not registered") end
		if not isId(id) then return regError("Unit", label, "id must be lower-case snake_case (max 32)") end
		if type(def) ~= "table" then return regError("Unit", label, "definition must be a table") end
		if not isKey(def.nameKey) then return regError("Unit", label, "nameKey is a required string") end
		if not isId(def.kind) then return regError("Unit", label, "kind must be an id such as 'manga', 'takim' or 'boluk'") end
		local existing = store.units[factionId][id]
		if existing and existing.branch ~= branchId then return regError("Unit", label, "id is already used by branch '" .. existing.branch .. "'") end
		if def.parent ~= nil then
			local parent = store.units[factionId][def.parent]
			if not parent then return regError("Unit", label, "parent '" .. tostring(def.parent) .. "' is not registered") end
			if parent.branch ~= branchId then return regError("Unit", label, "parent belongs to another branch") end
			if def.parent == id then return regError("Unit", label, "a unit cannot be its own parent") end
		end

		local out = shallowCopy(def)
		out.id = id
		out.faction = factionId
		out.branch = branchId
		store.units[factionId][id] = out
		return true
	end

	function MRP.Units.Get(factionId, id)
		if type(factionId) ~= "string" or type(id) ~= "string" then return nil end
		local units = store.units[factionId]
		return units and units[id] or nil
	end

	-- { [unitId] = def } for a faction, optionally only one branch. Always a new table.
	function MRP.Units.GetAll(factionId, branchId)
		local out = {}
		local units = type(factionId) == "string" and store.units[factionId]
		if not units then return out end
		for id, u in pairs(units) do
			if branchId == nil or u.branch == branchId then out[id] = u end
		end
		return out
	end

	-- Direct children of a unit (or the top-level units of a branch when unitId is nil), sorted by id.
	function MRP.Units.GetChildren(factionId, branchId, unitId)
		local out = {}
		for _, u in pairs(MRP.Units.GetAll(factionId, branchId)) do
			if u.parent == unitId then out[#out + 1] = u end
		end
		table.sort(out, function(a, b) return a.id < b.id end)
		return out
	end

	-- True when unitId is ancestorId or lies below it.
	function MRP.Units.IsWithin(factionId, unitId, ancestorId)
		local u = MRP.Units.Get(factionId, unitId)
		local guard = 0
		while u and guard < 64 do
			if u.id == ancestorId then return true end
			u = u.parent and MRP.Units.Get(factionId, u.parent) or nil
			guard = guard + 1
		end
		return false
	end
