-- Military RP soldier: uniform registry and pure helpers (shared). Contract: docs/milrp/contracts/soldier.md.
--
-- Load order: milrp/data/<army>/ loads before this folder, so uniform data files queue their definitions in
-- hg.MRP._uniformQueue and this file registers them. After load (autorefresh), data files call Register directly.
-- Nothing here touches players or the network; sv_soldier.lua / cl_soldier.lua do that. Kept free of Garry's Mod
-- calls at load time so tools/milrp/test_soldier.lua can run it in plain Lua.

hg = hg or {}
hg.MRP = hg.MRP or {}

local MRP = hg.MRP
local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber

MRP.Uniforms = MRP.Uniforms or {}
MRP.Soldier = MRP.Soldier or {}

local U = MRP.Uniforms
local S = MRP.Soldier

S.CLASS = "mrp_soldier"           -- player class name (lua/homigrad/playerclass/classes/sh_mrp_soldier.lua)
S.NW_UNIFORM = "mrp_uniform"      -- uniform key on players and their ragdolls (see U.MakeKey)

-- Highest priority first. ply.Profession can hold one value only; the first profession of this list that one
-- of the character's specialties grants wins. Unknown professions (not listed) rank after these, by name.
S.ProfessionPriority = S.ProfessionPriority or {"doctor", "engineer", "builder", "huntsman", "cook"}

-- When several of a character's specialties have a uniform override, the first one listed here wins;
-- specialties not listed come after, by id.
S.UniformSpecialtyPriority = S.UniformSpecialtyPriority or {
	"ozel_kuvvetler", "komando", "pilot", "sihhiyeci", "keskin_nisanci", "zirhli", "asayis",
}

-- Uniform part slots the view lane knows. Data may use other id-like slot names; they are passed through.
U.Slots = {"top", "legs", "head", "headgear"}

local function regError(id, message)
	local text = "[hg.MRP] Uniform '" .. tostring(id) .. "' not registered: " .. message .. "\n"
	if ErrorNoHalt then ErrorNoHalt(text) else io.stderr:write(text) end
	return false
end

local function isId(v)
	return type(v) == "string" and #v <= 32 and v:match("^[a-z][a-z0-9_]*$") ~= nil
end

local function isModel(v)
	return type(v) == "string" and #v <= 260 and v:match("^models/.+%.mdl$") ~= nil and not v:find("..", 1, true)
		and not v:find("\\", 1, true)
end

local function isColor(v)
	return type(v) == "table" and type(v.r) == "number" and type(v.g) == "number" and type(v.b) == "number"
end

local function copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = copy(v) end
	return out
end

-- bodygroups: { [name or 0-based index] = submodel index }
local function checkBodygroups(bg)
	if bg == nil then return true end
	if type(bg) ~= "table" then return false end
	for k, v in pairs(bg) do
		if not (type(k) == "string" or (type(k) == "number" and k >= 0 and k % 1 == 0)) then return false end
		if type(v) ~= "number" or v < 0 or v % 1 ~= 0 then return false end
	end
	return true
end

local function checkPart(part)
	if part == false then return true end -- an override may remove a part
	if type(part) ~= "table" then return false, "a part must be a table or false" end
	if not isModel(part.model) then return false, "part model must be 'models/....mdl'" end
	if part.skin ~= nil and (type(part.skin) ~= "number" or part.skin < 0) then return false, "part skin must be a number" end
	if not checkBodygroups(part.bodygroups) then return false, "part bodygroups must be { [name|index] = number }" end
	if part.bonemerge ~= nil and type(part.bonemerge) ~= "boolean" then return false, "part bonemerge must be a boolean" end
	if part.material ~= nil and type(part.material) ~= "string" then return false, "part material must be a string" end
	return true
end

-- A base definition or an override. Overrides may leave everything out; a base needs a model.
local function checkLayer(layer, isBase)
	if type(layer) ~= "table" then return false, "definition must be a table" end

	local model = layer.model
	if model ~= nil or isBase then
		if type(model) == "table" then
			if #model == 0 then return false, "model list is empty" end
			for _, m in ipairs(model) do
				if not isModel(m) then return false, "model list entry '" .. tostring(m) .. "' is not 'models/....mdl'" end
			end
		elseif not isModel(model) then
			return false, "model must be 'models/....mdl' or a list of them"
		end
	end

	if layer.skin ~= nil and (type(layer.skin) ~= "number" or layer.skin < 0) then return false, "skin must be a number" end
	if not checkBodygroups(layer.bodygroups) then return false, "bodygroups must be { [name|index] = number }" end
	if layer.playerColor ~= nil and not isColor(layer.playerColor) then return false, "playerColor must be a Color" end
	if layer.submaterials ~= nil then
		if type(layer.submaterials) ~= "table" then return false, "submaterials must be { [index] = path }" end
		for k, v in pairs(layer.submaterials) do
			if type(k) ~= "number" or type(v) ~= "string" then return false, "submaterials must be { [index] = path }" end
		end
	end
	if layer.parts ~= nil then
		if type(layer.parts) ~= "table" then return false, "parts must be { [slot] = part }" end
		for slot, part in pairs(layer.parts) do
			if not isId(slot) then return false, "part slot '" .. tostring(slot) .. "' is not an id" end
			local ok, why = checkPart(part)
			if not ok then return false, "parts." .. slot .. ": " .. why end
			if part == false and isBase then return false, "parts." .. slot .. ": a base cannot remove a part" end
		end
	end
	return true
end

-- Merge an override on top of a resolved table: scalar fields replace, bodygroups/submaterials merge per key,
-- parts merge per slot (false removes the slot). Both inputs stay untouched.
local function merge(into, layer)
	for k, v in pairs(layer) do
		if k == "overrides" or k == "placeholder" or k == "note" then
			-- not inherited from overrides
		elseif (k == "bodygroups" or k == "submaterials") and type(v) == "table" then
			into[k] = into[k] or {}
			for bk, bv in pairs(v) do into[k][bk] = bv end
		elseif k == "parts" and type(v) == "table" then
			into.parts = into.parts or {}
			for slot, part in pairs(v) do
				if part == false then into.parts[slot] = nil else into.parts[slot] = copy(part) end
			end
		else
			into[k] = copy(v)
		end
	end
end

U._defs = U._defs or {} -- [factionId] = { [branchId] = def }
local defs = U._defs

--[[ def = {
	model = "models/x.mdl" | { "models/a.mdl", ... },   -- base playermodel; a list gives each character a stable pick
	skin = number, bodygroups = { [name|index] = n }, submaterials = { [index] = "material/path" },
	playerColor = Color,                                  -- optional, for models that tint with the player colour
	parts = { top = part, legs = part, head = part, headgear = part, ... },  -- drawn bonemerged by the view lane
	placeholder = bool, note = string,                    -- documentation only
	overrides = {
		rankClass = { [er|uzman|astsubay|subay|general] = layer },
		rank = { [rankId] = layer },
		specialty = { [specialtyId] = layer },
	},
}   part = { model = "models/x.mdl", skin = n, bodygroups = {...}, material = "path", bonemerge = true } ]]
function U.Register(factionId, branchId, def)
	local label = tostring(factionId) .. "/" .. tostring(branchId)
	if not isId(factionId) or not isId(branchId) then return regError(label, "faction and branch must be ids") end

	local ok, why = checkLayer(def, true)
	if not ok then return regError(label, why) end

	local overrides = def.overrides
	if overrides ~= nil then
		if type(overrides) ~= "table" then return regError(label, "overrides must be a table") end
		for kind, list in pairs(overrides) do
			if kind ~= "rankClass" and kind ~= "rank" and kind ~= "specialty" then
				return regError(label, "unknown override kind '" .. tostring(kind) .. "'")
			end
			if type(list) ~= "table" then return regError(label, "overrides." .. kind .. " must be a table") end
			for id, layer in pairs(list) do
				if not isId(id) then return regError(label, "overrides." .. kind .. " key '" .. tostring(id) .. "' is not an id") end
				ok, why = checkLayer(layer, false)
				if not ok then return regError(label, "overrides." .. kind .. "." .. id .. ": " .. why) end
			end
		end
	end

	defs[factionId] = defs[factionId] or {}
	defs[factionId][branchId] = copy(def)
	return true
end

function U.Get(factionId, branchId)
	if type(factionId) ~= "string" or type(branchId) ~= "string" then return nil end
	local f = defs[factionId]
	return f and f[branchId] or nil
end

-- The specialty whose override applies, or nil. specialties: { [id] = true }.
function U.PickSpecialty(def, specialties)
	local list = def and def.overrides and def.overrides.specialty
	if type(list) ~= "table" or type(specialties) ~= "table" then return nil end

	for _, id in ipairs(S.UniformSpecialtyPriority) do
		if specialties[id] and list[id] then return id end
	end

	local best
	for id in pairs(specialties) do
		if list[id] and (best == nil or id < best) then best = id end
	end
	return best
end

-- Network key: "faction|branch|rankClass|rank|specialty|variant". Empty fields are allowed.
function U.MakeKey(factionId, branchId, rankClass, rankId, specialtyId, variant)
	return table.concat({factionId or "", branchId or "", rankClass or "", rankId or "", specialtyId or "",
		tostring(variant or 1)}, "|")
end

function U.ParseKey(key)
	if type(key) ~= "string" or key == "" or #key > 200 then return nil end
	local f, b, rc, r, sp, v = key:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(%d+)$")
	if not f or f == "" or b == "" then return nil end
	local function opt(x) return x ~= "" and x or nil end
	return {faction = f, branch = b, rankClass = opt(rc), rank = opt(r), specialty = opt(sp), variant = tonumber(v) or 1}
end

-- Resolve a uniform. Layers: base -> rankClass -> rank -> specialty (later layers win). Returns a new table:
-- { model = string, skin, bodygroups, submaterials, playerColor, parts = { [slot] = part }, placeholder,
--   faction, branch, rankClass, rank, specialty, variant, key } or nil when the branch has no uniform.
function U.Resolve(factionId, branchId, rankClass, rankId, specialtyId, variant)
	local def = U.Get(factionId, branchId)
	if not def then return nil end

	-- inputs without a matching override are dropped, so the key only changes when the look changes
	local ov = def.overrides or {}
	if not (ov.rankClass and ov.rankClass[rankClass]) then rankClass = nil end
	if not (ov.rank and ov.rank[rankId]) then rankId = nil end
	if not (ov.specialty and ov.specialty[specialtyId]) then specialtyId = nil end

	local out = {}
	merge(out, def)
	if rankClass then merge(out, ov.rankClass[rankClass]) end
	if rankId then merge(out, ov.rank[rankId]) end
	if specialtyId then merge(out, ov.specialty[specialtyId]) end

	out.parts = out.parts or {}
	out.bodygroups = out.bodygroups or {}
	out.submaterials = out.submaterials or {}

	variant = tonumber(variant) or 1
	if type(out.model) == "table" then
		variant = ((variant - 1) % #out.model) + 1
		out.model = out.model[variant]
	else
		variant = 1
	end

	out.placeholder = def.placeholder == true
	out.faction, out.branch, out.rankClass, out.rank, out.specialty, out.variant =
		factionId, branchId, rankClass, rankId, specialtyId, variant
	out.key = U.MakeKey(factionId, branchId, rankClass, rankId, specialtyId, variant)
	return out
end

function U.ResolveKey(key)
	local k = U.ParseKey(key)
	if not k then return nil end
	return U.Resolve(k.faction, k.branch, k.rankClass, k.rank, k.specialty, k.variant)
end

-- Uniform for a character record ({ id, faction, branch, rank, specialties }). The model variant is stable
-- per character (by database id), so a soldier keeps the same face across spawns.
function U.ResolveChar(char)
	if type(char) ~= "table" then return nil end
	local def = U.Get(char.faction, char.branch)
	if not def then return nil end

	local rankClass
	local ladder = MRP.Branches and MRP.Branches.GetLadderId and MRP.Branches.GetLadderId(char.faction, char.branch)
	local rank = ladder and MRP.Ranks.Get(ladder, char.rank)
	if rank then rankClass = rank.class end

	local variant = 1
	if type(def.model) == "table" then
		variant = ((tonumber(char.id) or 0) % #def.model) + 1
	end

	return U.Resolve(char.faction, char.branch, rankClass, char.rank, U.PickSpecialty(def, char.specialties), variant)
end

-- Every profession the specialties grant, as a set, and the single highest-priority one (or nil).
function S.ProfessionsOf(specialties)
	local set = {}
	if type(specialties) ~= "table" or not (MRP.Specialties and MRP.Specialties.Get) then return set, nil end

	for id in pairs(specialties) do
		local def = MRP.Specialties.Get(id)
		if def and type(def.profession) == "string" then set[def.profession] = true end
	end

	for _, p in ipairs(S.ProfessionPriority) do
		if set[p] then return set, p end
	end
	local best
	for p in pairs(set) do
		if best == nil or p < best then best = p end
	end
	return set, best
end

-- In-world name from a format such as "{rank} {name}". Tokens: {rank} (short rank), {rankfull}, {name}, {unit}.
-- Missing values collapse with their surrounding spaces.
function S.FormatName(format, parts)
	if type(format) ~= "string" or format == "" then format = "{rank} {name}" end
	parts = parts or {}
	local out = format:gsub("{(%a+)}", function(tok)
		local v = parts[tok]
		return type(v) == "string" and v or ""
	end)
	out = out:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if out == "" then out = parts.name or "" end
	return out
end

-- Register what data files queued before this file loaded.
if MRP._uniformQueue then
	for _, args in ipairs(MRP._uniformQueue) do
		U.Register(args[1], args[2], args[3])
	end
	MRP._uniformQueue = nil
end
