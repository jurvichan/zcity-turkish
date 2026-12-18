-- World cleaner: bounded, low-frequency removal of loose entities for long-running servers.
--
-- Systems register a category; one timer enforces every category, removing at most
-- zb_worldcleaner_max_per_pass entities per pass. A category does nothing while both its
-- max count and its lifetime are 0, and every built-in category defaults to 0, so a
-- server that does not set these convars behaves exactly as before.
--
-- zb.WorldCleaner.Register(name, def)
--   def.match(ent) -> bool         entity belongs to this category; the cleaner then tracks it
--                                  through OnEntityCreated/EntityRemoved (no periodic scans)
--   def.entities() -> {[ent]=any}  OR a set the caller tracks itself (match is then not used)
--   def.max        number|function max loose entities kept; oldest loose ones go first (0 = no cap)
--   def.lifetime   number|function seconds an entity may stay removable before it goes (0 = never)
--   def.canRemove(ent) -> bool     extra predicate; the cleaner's own safety checks always run too
--   def.getAge(ent, now) -> number optional; default is the time the entity has been removable
--   def.radius     number|function don't remove while a living player is this close (0 = no check)
--
-- Safety checks applied to every category: never map-placed entities, never entities with a
-- valid owner or parent (carried, worn, in a container, attached to a ragdoll), never entities
-- a player is holding or carrying with hands, never constrained entities (welded, taped, nailed).

zb = zb or {}
zb.WorldCleaner = zb.WorldCleaner or {}

local WC = zb.WorldCleaner
WC.Categories = WC.Categories or {}
WC.Order = WC.Order or {}

local cvInterval = CreateConVar("zb_worldcleaner_interval", "15", FCVAR_ARCHIVE, "World cleaner: seconds between passes.", 1, 600)
local cvPerPass = CreateConVar("zb_worldcleaner_max_per_pass", "25", FCVAR_ARCHIVE, "World cleaner: most entities removed in one pass.", 1, 500)
local cvRadius = CreateConVar("zb_worldcleaner_player_radius", "512", FCVAR_ARCHIVE, "World cleaner: built-in categories never remove an entity this close to a living player (0 = no check).", 0, 16384)

local function Value(v, ...)
	if isfunction(v) then v = v(...) end
	return tonumber(v) or 0
end

function WC.Register(name, def)
	assert(isstring(name) and name ~= "", "zb.WorldCleaner.Register: bad name")
	assert(istable(def) and (isfunction(def.match) or isfunction(def.entities)), "zb.WorldCleaner.Register: def needs match or entities")

	local old = WC.Categories[name]
	def.name = name
	def.tracked = old and old.tracked or {}
	def.removed = old and old.removed or 0
	def.active = false

	if not old then
		WC.Order[#WC.Order + 1] = name
	end

	WC.Categories[name] = def

	return def
end

function WC.IsActive(cat)
	return Value(cat.max) > 0 or Value(cat.lifetime) > 0
end

-- tracking for match-based categories; only on while at least one of them is active
local pending = {}
local trackingOn = false

local function ClassifyInto(cat, ent)
	if cat.tracked[ent] == nil and cat.match(ent) then
		cat.tracked[ent] = {}
	end
end

local function FlushPending()
	if #pending == 0 then return end

	for i = 1, #pending do
		local ent = pending[i]
		if IsValid(ent) then
			for _, name in ipairs(WC.Order) do
				local cat = WC.Categories[name]
				if cat.match and cat.active then
					ClassifyInto(cat, ent)
				end
			end
		end
	end

	pending = {}
end

hook.Add("OnEntityCreated", "zb_worldcleaner", function(ent)
	if not trackingOn then return end
	-- class, owner and collision group are set right after creation, so classify at the next pass
	pending[#pending + 1] = ent
end)

hook.Add("EntityRemoved", "zb_worldcleaner", function(ent)
	for _, name in ipairs(WC.Order) do
		local tracked = WC.Categories[name].tracked
		if tracked[ent] ~= nil then
			tracked[ent] = nil
		end
	end
end)

local function Rescan(cat)
	cat.tracked = {}
	for _, ent in ipairs(ents.GetAll()) do
		ClassifyInto(cat, ent)
	end
end

-- safety checks shared by every category
local function CarriedSet()
	local set = {}
	for _, ply in player.Iterator() do
		local a, b = ply:GetNetVar("carryent"), ply:GetNetVar("carryent2")
		if IsValid(a) then set[a] = true end
		if IsValid(b) then set[b] = true end
	end
	return set
end

function WC.IsSafeToRemove(ent, carried)
	if not IsValid(ent) or ent:IsPlayer() or ent:IsNPC() or ent:IsVehicle() then return false end
	if ent:MapCreationID() ~= -1 or ent:CreatedByMap() then return false end
	if IsValid(ent:GetOwner()) or IsValid(ent:GetParent()) then return false end
	if ent:IsPlayerHolding() then return false end
	if carried and carried[ent] then return false end
	if constraint.HasConstraints(ent) then return false end

	if ent.CPPIGetOwner then
		local owner = ent:CPPIGetOwner()
		if IsValid(owner) then return false end
	end

	return true
end

local function PlayerNear(pos, radiusSqr, plyPositions)
	for i = 1, #plyPositions do
		if pos:DistToSqr(plyPositions[i]) <= radiusSqr then return true end
	end
	return false
end

local function SortOldestFirst(a, b)
	return a.age > b.age
end

local function RunCategory(cat, now, budget, carried, plyPositions)
	local max = Value(cat.max)
	local lifetime = Value(cat.lifetime)
	local radius = Value(cat.radius)
	local radiusSqr = radius * radius
	local set = cat.entities and cat.entities() or cat.tracked

	local loose = {}

	for ent, state in pairs(set) do
		if not IsValid(ent) then
			if not cat.entities then set[ent] = nil end
			continue
		end

		local st = cat.tracked[ent]
		if not istable(st) then
			st = {}
			cat.tracked[ent] = st
		end

		if WC.IsSafeToRemove(ent, carried) and (not cat.canRemove or cat.canRemove(ent)) then
			st.since = st.since or now
			local age = cat.getAge and cat.getAge(ent, now) or (now - st.since)
			loose[#loose + 1] = {ent = ent, age = age}
		else
			st.since = nil
		end
	end

	if cat.entities then
		-- forget states of entities the owner of the set no longer lists
		for ent in pairs(cat.tracked) do
			if set[ent] == nil then cat.tracked[ent] = nil end
		end
	end

	cat.lastLoose = #loose

	if #loose == 0 or budget <= 0 then return 0 end

	table.sort(loose, SortOldestFirst)

	local over = max > 0 and (#loose - max) or 0
	local removed = 0

	for i = 1, #loose do
		if removed >= budget then break end

		local item = loose[i]
		local expired = lifetime > 0 and item.age >= lifetime
		local capped = over > 0

		if not expired and not capped then
			-- sorted oldest first: nothing later can be expired either
			break
		end

		if radius > 0 and PlayerNear(item.ent:GetPos(), radiusSqr, plyPositions) then continue end

		item.ent:Remove()
		removed = removed + 1
		if capped then over = over - 1 end
	end

	cat.removed = cat.removed + removed

	return removed
end

function WC.Pass()
	local anyMatchActive = false

	for _, name in ipairs(WC.Order) do
		local cat = WC.Categories[name]
		local active = WC.IsActive(cat)

		if cat.match then
			if active and not cat.active then
				cat.active = true
				Rescan(cat)
			elseif not active and cat.active then
				cat.active = false
				cat.tracked = {}
			end
			anyMatchActive = anyMatchActive or active
		else
			cat.active = active
		end
	end

	trackingOn = anyMatchActive
	if trackingOn then
		FlushPending()
	else
		pending = {}
	end

	local budget = cvPerPass:GetInt()
	local now = CurTime()
	local carried, plyPositions

	for _, name in ipairs(WC.Order) do
		if budget <= 0 then break end

		local cat = WC.Categories[name]
		if cat.active then
			carried = carried or CarriedSet()

			if not plyPositions then
				plyPositions = {}
				for _, ply in player.Iterator() do
					if ply:Alive() then plyPositions[#plyPositions + 1] = ply:GetPos() end
				end
			end

			local ok, res = pcall(RunCategory, cat, now, budget, carried, plyPositions)
			if ok then
				budget = budget - res
			else
				ErrorNoHalt("[zb.WorldCleaner] category '" .. name .. "' failed: " .. tostring(res) .. "\n")
			end
		end
	end
end

local function StartTimer()
	timer.Create("zb_worldcleaner", cvInterval:GetFloat(), 0, WC.Pass)
end

StartTimer()
cvars.AddChangeCallback("zb_worldcleaner_interval", StartTimer, "zb_worldcleaner")

-- built-in categories (all off by default)
local function CategoryConVars(name, help)
	local cvMax = CreateConVar("zb_worldcleaner_" .. name .. "_max", "0", FCVAR_ARCHIVE, "World cleaner: most loose " .. help .. " kept on the map (0 = no cap).", 0, 4096)
	local cvLife = CreateConVar("zb_worldcleaner_" .. name .. "_lifetime", "0", FCVAR_ARCHIVE, "World cleaner: seconds loose " .. help .. " may lie before removal (0 = never).", 0, 86400)
	return function() return cvMax:GetInt() end, function() return cvLife:GetFloat() end
end

local function GlobalRadius() return cvRadius:GetFloat() end

do
	local max, life = CategoryConVars("weapons", "weapons")
	WC.Register("weapons", {
		match = function(ent) return ent:IsWeapon() end,
		max = max, lifetime = life, radius = GlobalRadius,
	})
end

do
	local prefixes = {"ent_ammo_", "ent_att_", "ent_armor_"}
	local max, life = CategoryConVars("pickups", "ammo, attachment and armor pickups")
	WC.Register("pickups", {
		match = function(ent)
			local class = ent:GetClass()
			for i = 1, #prefixes do
				if string.StartWith(class, prefixes[i]) then return true end
			end
			return false
		end,
		max = max, lifetime = life, radius = GlobalRadius,
	})
end

do
	-- Server-side debris (gore chunks and similar thrown-away props). Many functional props also
	-- use COLLISION_GROUP_DEBRIS (fake weapons on ragdolls, handcuffs, radios), so this is strict:
	-- they are excluded by the owner/parent/constraint checks and by the flags below.
	local max, life = CategoryConVars("debris", "debris props")
	WC.Register("debris", {
		match = function(ent) return ent:GetClass() == "prop_physics" end,
		canRemove = function(ent)
			if ent:GetCollisionGroup() ~= COLLISION_GROUP_DEBRIS then return false end
			if ent.fakeOwner ~= nil or ent.notprop or ent.dontPickup or ent.inventory ~= nil then return false end
			return true
		end,
		max = max, lifetime = life, radius = GlobalRadius,
	})
end

concommand.Add("zb_worldcleaner_stats", function(ply)
	if IsValid(ply) and not ply:IsSuperAdmin() then return end

	local lines = {}
	lines[#lines + 1] = string.format("%-12s %8s %8s %8s %10s %8s", "category", "tracked", "loose", "max", "lifetime", "removed")

	for _, name in ipairs(WC.Order) do
		local cat = WC.Categories[name]
		local set = cat.entities and cat.entities() or cat.tracked
		lines[#lines + 1] = string.format("%-12s %8d %8s %8d %10g %8d%s",
			name, table.Count(set), cat.active and tostring(cat.lastLoose or 0) or "-",
			Value(cat.max), Value(cat.lifetime), cat.removed or 0, cat.active and "" or "  (off)")
	end

	lines[#lines + 1] = string.format("edicts: %d / 8192, entities: %d", ents.GetEdictCount(), #ents.GetAll())

	for _, line in ipairs(lines) do
		if IsValid(ply) then
			ply:PrintMessage(HUD_PRINTCONSOLE, line)
		else
			print(line)
		end
	end
end)
