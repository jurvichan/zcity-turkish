-- Military RP server side: one endless session, players respawn at the base after a delay.
-- Started by the round system when zb_persistent is 1 (see libraries/sh_persistent.lua).
-- Docs: docs/milrp/persistent-mode.md
local MODE = MODE

MODE.Chance = 0 -- never picked by the random mode rotation
MODE.OverrideSpawn = true -- GM:PlayerSpawn does not put players into T/CT
MODE.randomSpawns = true -- fallback placement: "Spawnpoint" points, then the map's info_player_* entities
MODE.LootSpawn = false -- no random loot; weapons come from the armory later
MODE.ForBigMaps = false
MODE.start_time = 1
MODE.end_time = 1
-- MODE.GuiltDisabled is left unset on purpose: karma in the persistent world belongs to the systems lane.

local cvRespawnDelay = CreateConVar("zb_milrp_respawn_delay", "10", FCVAR_ARCHIVE,
	"Seconds a dead player waits before respawning at the base (Military RP)", 0, 600)

-- Networked respawn time read by the client view state (docs/milrp/contracts/respawn.md).
local NW_RESPAWN_AT = "mrp_respawn_at"

-- Only offered while the persistent world is on; the round system starts it by itself then.
function MODE:CanLaunch()
	return zb.IsPersistent and zb.IsPersistent() or false
end

function MODE:ShouldRoundEnd()
	return false
end

function MODE:OverrideBalance()
	return true
end

function MODE:Intermission()
	-- clean the map once when the world starts; never again (an admin !endround must not wipe the world)
	if not zb.MRP_InitialCleanupDone then
		zb.MRP_InitialCleanupDone = true
		game.CleanUpMap()
	end
end

function MODE:RoundStart()
end

function MODE:GiveEquipment()
end

function MODE:RoundThink()
end

function MODE:EndRound()
end

-- Base spawn (MRP_BASE_SPAWN points). nil -> the core falls back to randomSpawns above.
function MODE:SelectSpawnPos(ply)
	local points = zb.GetMapPoints("MRP_BASE_SPAWN")
	if not istable(points) then return end

	local list = {}
	for _, point in ipairs(points) do
		if istable(point) and isvector(point.pos) then
			list[#list + 1] = point.pos
		end
	end

	if #list == 0 then return end

	-- a free point first, so players do not spawn inside each other
	local pos = zb:FurthestFromEveryone(list)
	if not pos then return end

	for _, point in ipairs(points) do
		if istable(point) and point.pos == pos then
			return pos, isangle(point.ang) and point.ang or nil
		end
	end

	return pos
end

function MODE:CanSpawn(ply)
	if not IsValid(ply) or ply:Team() == TEAM_SPECTATOR then return false end

	return CurTime() >= (ply.MRP_RespawnAt or 0)
end

-- Runs for Kill and KillSilent alike.
function MODE:PostPlayerDeath(ply)
	if not IsValid(ply) then return end

	if ply:Team() == TEAM_SPECTATOR then
		ply.MRP_RespawnAt = nil
		ply:SetNWFloat(NW_RESPAWN_AT, 0)
		return
	end

	local respawnAt = CurTime() + math.max(cvRespawnDelay:GetFloat(), 0)
	ply.MRP_RespawnAt = respawnAt
	ply:SetNWFloat(NW_RESPAWN_AT, respawnAt)
end

function MODE:PlayerSpawn(ply)
	-- getting up from a ragdoll re-spawns the player in place with their gear: leave that alone
	if OverrideSpawn then return end

	ply.MRP_RespawnAt = nil
	ply:SetNWFloat(NW_RESPAWN_AT, 0)

	-- one side for now; armies and units come with the character system
	if ply:Team() ~= TEAM_SPECTATOR and ply:Team() ~= 0 then
		ply:SetTeam(0)
	end

	-- unarmed except hands; given after the homigrad "Player Spawn" inventory reset, like other modes do
	timer.Simple(0.1, function()
		if not IsValid(ply) or not ply:Alive() then return end

		ply:SetSuppressPickupNotices(true)
		ply.noSound = true

		ply:Give("weapon_hands_sh")
		ply:SelectWeapon("weapon_hands_sh")

		ply:SetSuppressPickupNotices(false)

		timer.Simple(0.1, function()
			if IsValid(ply) then ply.noSound = false end
		end)
	end)
end
