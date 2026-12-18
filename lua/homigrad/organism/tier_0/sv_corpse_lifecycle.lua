-- Corpse lifecycle for long-running (persistent) servers.
--
-- A corpse here is an entry of hg.organism.list whose owner is a ragdoll with org.alive == false
-- (player corpses from PostPlayerDeath / disconnect, NPC corpses from sv_npcstuff.lua). Round modes
-- get rid of them with game.CleanUpMap(); a server that never resets needs the three tools below.
--
--  * hg_corpse_sleep (default 1): once a corpse has settled (dead for SETTLE_TIME, no external or
--    arterial bleeding left or no blood left to bleed, no internal bleeding, no pulse) the organism
--    loop stops running "Org Think" on it. Its organism table, inventory and netvars stay as they
--    are, so looting and examination keep working. Damage or a new wound wakes it up again.
--  * hg_corpse_lifetime (default 0 = never): remove corpses older than this many seconds.
--  * hg_corpse_max (default 0 = unlimited): when there are more corpses than this, remove the oldest.
--
-- Removal is a plain Entity:Remove() of the ragdoll (plus entities parented to it), i.e. the same path
-- as any other ragdoll removal: CallOnRemove "organism" -> hg.organism.Remove, CallOnRemove
-- "removeBull" (bullseye + hg.queue_ragdolls), EntityRemoved "ZB_clear_net" -> ClearNetVars (Inventory,
-- wounds, arterialwounds, zb.net.sent), plus the cleanup below.

hg.organism = hg.organism or {}
hg.organism.list = hg.organism.list or {}

local hg_corpse_sleep = CreateConVar("hg_corpse_sleep", "1", FCVAR_ARCHIVE, "Stop simulating the organism of a corpse once it has nothing left to simulate (it wakes up again when damaged)", 0, 1)
local hg_corpse_lifetime = CreateConVar("hg_corpse_lifetime", "0", FCVAR_ARCHIVE, "Remove corpses older than this many seconds (0 = never)", 0)
local hg_corpse_max = CreateConVar("hg_corpse_max", "0", FCVAR_ARCHIVE, "Maximum number of corpses; the oldest are removed above it (0 = unlimited)", 0)

local SETTLE_TIME = 120 -- seconds after death before a corpse may sleep (brain/pulse/o2 settle within ~2 min, see sv_lungs.lua)
local RESEND_TIME = 3 -- a sleeping corpse still re-sends its bare info to its PVS, like Org Think "Main" does for non-players
local SWEEP_INTERVAL = 5
local MAX_REMOVALS_PER_SWEEP = 16
local LOOT_DIST_SQR = 150 * 150 -- sv_inventory.lua refuses to take items beyond 125 units

-- [ragdoll] = {since = CurTime() of death, sleeping = bool, wounds = n, arterial = n, wake = bool}
local corpses = hg.organism.corpses or {}
hg.organism.corpses = corpses

local CurTime = CurTime
local IsValid = IsValid

local function count(t)
	return istable(t) and #t or 0
end

local function IsCorpse(ent, org)
	if not IsValid(ent) or org.alive ~= false then return false end
	if ent:IsPlayer() or not ent:IsRagdoll() then return false end
	-- a ragdoll that a living player currently controls is never a corpse
	if hg.RagdollOwner and IsValid(hg.RagdollOwner(ent)) then return false end

	return true
end

local function IsSettled(org, st, now)
	if now - st.since < SETTLE_TIME then return false end
	if (org.pulse or 0) > 0 then return false end

	-- below 10 blood the client stops drawing bleeding (cl_main.lua) and the server cannot lose more
	if (org.blood or 0) > 10 then
		if count(org.wounds) > 0 or count(org.arterialwounds) > 0 then return false end
		if (org.internalBleed or 0) > 0 then return false end
	end

	return true
end

-- Called by the organism Think loop (sv_tier_0.lua) for every entry before "Org Think" runs.
-- Returns true when the entry must not be ticked this time.
function hg.organism.CorpseThink(owner, org)
	if not IsCorpse(owner, org) then
		if corpses[owner] then corpses[owner] = nil end
		return false
	end

	local now = CurTime()
	local st = corpses[owner]
	if not st then
		st = {since = now}
		corpses[owner] = st
	end

	if not st.sleeping then
		if hg_corpse_sleep:GetBool() and IsSettled(org, st, now) then
			-- tick once more with a forced send so clients get the final state, then sleep
			st.sleeping = true
			st.wounds = count(org.wounds)
			st.arterial = count(org.arterialwounds)
			st.wake = nil
			org.sendPlyTime = nil
		end

		return false
	end

	if st.wake or not hg_corpse_sleep:GetBool() or count(org.wounds) ~= st.wounds or count(org.arterialwounds) ~= st.arterial then
		st.sleeping = nil
		st.wake = nil
		return false
	end

	-- the only parts of Org Think "Main" that still matter for a still corpse:
	-- collision group by speed, and the periodic bare info send to players in its PVS
	if not owner.lastFake or owner.lastFake == 0 then
		owner:SetCollisionGroup((owner:GetVelocity():LengthSqr() > (200 * 200)) and COLLISION_GROUP_NONE or COLLISION_GROUP_WEAPON)
	end

	if not org.sendPlyTime or org.sendPlyTime <= now then
		org.sendPlyTime = now + RESEND_TIME
		if hg.send_bareinfo then hg.send_bareinfo(org) end
	end

	return true
end

hook.Add("EntityTakeDamage", "homigrad-corpse-wake", function(ent)
	local st = corpses[ent]
	if st and st.sleeping then st.wake = true end
end)

hook.Add("EntityRemoved", "homigrad-corpse-lifecycle", function(ent)
	corpses[ent] = nil
end)

-- Returns total corpses, sleeping corpses, active (still simulated) corpses.
function hg.organism.GetCorpseCount()
	local total, sleeping = 0, 0

	for owner, org in pairs(hg.organism.list) do
		if IsCorpse(owner, org) then
			total = total + 1
			local st = corpses[owner]
			if st and st.sleeping then sleeping = sleeping + 1 end
		end
	end

	return total, sleeping, total - sleeping
end

local function IsProtected(rag)
	if rag:IsPlayerHolding() then return true end

	local pos = rag:GetPos()
	for _, ply in ipairs(player.GetAll()) do
		if ply.FakeRagdoll == rag then return true end

		if ply:Alive() then
			-- looting it right now
			if ply.lootTarget == rag and ply:GetPos():DistToSqr(pos) < LOOT_DIST_SQR then return true end

			-- carrying it with hands
			local wep = ply:GetActiveWeapon()
			if IsValid(wep) and wep.CarryEnt == rag then return true end
		elseif ply:GetNWEntity("RagdollDeath") == rag then
			-- its owner is still dead and may be watching it
			return true
		end
	end

	return false
end

local function RemoveCorpse(rag)
	for _, child in ipairs(rag:GetChildren()) do
		if not IsValid(child) or child:IsPlayer() then continue end
		local owner = child:GetOwner()
		if IsValid(owner) and owner:IsPlayer() then continue end
		child:Remove()
	end

	rag:Remove()
end

local function Sweep()
	local lifetime = hg_corpse_lifetime:GetFloat()
	local max = hg_corpse_max:GetInt()
	if lifetime <= 0 and max <= 0 then return end

	local now = CurTime()
	local total = 0
	local removable = {}

	for owner, org in pairs(hg.organism.list) do
		if not IsCorpse(owner, org) then continue end
		total = total + 1

		local st = corpses[owner]
		if not st then
			st = {since = now}
			corpses[owner] = st
		end

		removable[#removable + 1] = owner
	end

	if #removable == 0 then return end

	table.sort(removable, function(a, b) return corpses[a].since < corpses[b].since end)

	local removed = 0
	for _, rag in ipairs(removable) do
		if removed >= MAX_REMOVALS_PER_SWEEP then break end

		local expired = lifetime > 0 and now - corpses[rag].since >= lifetime
		local overCap = max > 0 and total > max
		-- sorted oldest first: nothing younger is expired, and total only goes down
		if not expired and not overCap then break end

		if IsProtected(rag) then continue end

		RemoveCorpse(rag)
		total = total - 1
		removed = removed + 1
	end
end

timer.Create("homigrad-corpse-lifecycle", SWEEP_INTERVAL, 0, Sweep)

concommand.Add("hg_corpse_stats", function(ply)
	if IsValid(ply) and not ply:IsSuperAdmin() then return end

	local players, living = 0, 0
	for owner, org in pairs(hg.organism.list) do
		if not IsValid(owner) or IsCorpse(owner, org) then continue end
		if owner:IsPlayer() then
			players = players + 1
		else
			living = living + 1
		end
	end

	local total, sleeping, active = hg.organism.GetCorpseCount()
	local lines = {
		string.format("organisms: %d players, %d other living (NPCs etc.)", players, living),
		string.format("corpses: %d total, %d sleeping, %d active", total, sleeping, active),
		string.format("hg_corpse_sleep %d, hg_corpse_lifetime %g, hg_corpse_max %d", hg_corpse_sleep:GetInt(), hg_corpse_lifetime:GetFloat(), hg_corpse_max:GetInt()),
	}

	for _, line in ipairs(lines) do
		if IsValid(ply) then
			ply:PrintMessage(HUD_PRINTCONSOLE, line)
		else
			print(line)
		end
	end
end)
