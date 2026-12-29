local MODE = MODE

MODE.start_time = 8
MODE.end_time = 10
MODE.ROUND_TIME = MODE.start_time + MODE.HeadStart + 600 -- counted from the start screen, he hunts for ten minutes

MODE.GuiltDisabled = true
MODE.randomSpawns = true
MODE.LootSpawn = true -- the loot of Homicide, it gets better with time
MODE.LootOnTime = true
MODE.LootDivTime = 400
MODE.ForBigMaps = false
MODE.Chance = 0.06

MODE.MinPlayers = 3

-- How much damage he takes before he dies. A rifle bullet is about 40.
MODE.Endurance = 2500
MODE.EndurancePerSurvivor = 500

-- He kills a player with this much damage, no matter which organs it hit.
local LETHAL_DAMAGE = 100

-- The powers and the looks are Workshop addons, this repository contains neither of them:
--   powers  Homelander SWEP [THE BOYS] by Zenius07 (3720595282, needs 3723540354)
--   looks   CoD x The Boys - Homelander [PM/NPC] by Bread (3005565357)
local weaponConvar = CreateConVar("zb_homelander_weapon", "", FCVAR_ARCHIVE, "Weapon class with Homelander's powers. Empty: the first installed weapon with 'homelander' in its class or name.")
local modelConvar = CreateConVar("zb_homelander_model", "models/bread/cod/characters/the_boys/homelander.mdl", FCVAR_ARCHIVE, "Player model of Homelander. He keeps his own looks if it is not installed.")

util.AddNetworkString("homelander_start")
util.AddNetworkString("homelander_end")

-- Everything that belongs to one round lives in MODE.saved, the round system empties it before Intermission.
local function State()
	return MODE.saved
end

local function TellEveryone(key, ...)
	for _, ply in player.Iterator() do
		ply:ChatPrintL(key, ...)
	end
end

local function FindWeapon()
	local wanted = weaponConvar:GetString()
	if wanted ~= "" then return weapons.GetStored(wanted) and wanted or nil end

	local found

	for _, swep in ipairs(weapons.GetList()) do
		local class = swep.ClassName or ""
		local name = class .. " " .. tostring(swep.PrintName)

		-- The first one by name, so it is the same one after every restart.
		if swep.Spawnable ~= false and name:lower():find("homelander", 1, true) and (not found or class < found) then found = class end
	end

	return found
end

local function FindModel()
	local model = modelConvar:GetString()

	return model ~= "" and file.Exists(model, "GAME") and model or nil
end

function MODE:CanLaunch()
	local count = 0

	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR then count = count + 1 end
	end

	return count >= self.MinPlayers and FindWeapon() ~= nil
end

--\\ Round flow
-- Whoever had the role least often, so that everybody gets a turn.
local function ChooseHomelander(players)
	local pool, fewest = {}

	for _, ply in ipairs(players) do
		local times = ply.homelanderTimes or 0

		if not fewest or times < fewest then pool, fewest = {}, times end
		if times == fewest then pool[#pool + 1] = ply end
	end

	return pool[math.random(#pool)]
end

-- The spawn point that is farthest away from the nearest survivor
local function GetDistantSpawn(survivors)
	local best, bestDist

	for _, pos in ipairs(zb.TranslatePointsToVectors(zb.GetMapPoints("RandomSpawns") or {})) do
		local nearest = math.huge

		for _, ply in ipairs(survivors) do
			nearest = math.min(nearest, ply:GetPos():DistToSqr(pos))
		end

		if not best or nearest > bestDist then best, bestDist = pos, nearest end
	end

	return best
end

function MODE:Intermission()
	game.CleanUpMap()

	local players = {}

	for _, ply in player.Iterator() do
		ply:SetNWBool("homelander", false)

		if ply:Team() ~= TEAM_SPECTATOR then players[#players + 1] = ply end
	end

	local hunter = ChooseHomelander(players)
	local state = State()
	state.hurt = {}

	for _, ply in ipairs(players) do
		if ply ~= hunter then ApplyAppearance(ply) end

		ply:SetupTeam(0)
	end

	if hunter then
		state.hunter = hunter
		hunter.homelanderTimes = (hunter.homelanderTimes or 0) + 1
		hunter:SetNWBool("homelander", true)
		hunter:SetPlayerClass("homelander", {model = FindModel()})
		hunter:Freeze(true)

		local pos = GetDistantSpawn(MODE.GetSurvivors())
		if pos then hg.tpPlayer(pos, hunter, 1, 0) end
	end

	net.Start("homelander_start")
	net.Broadcast()
end

function MODE:CanSpawn()
end

function MODE:GiveEquipment()
end

local function GiveWeapons(ply, ...)
	ply:SetSuppressPickupNotices(true)
	ply.noSound = true

	for _, class in ipairs({...}) do
		ply:Give(class)
	end

	ply:SetSuppressPickupNotices(false)

	timer.Simple(0.1, function()
		if IsValid(ply) then ply.noSound = false end
	end)
end

local function UpdateEndurance(state)
	local percent = math.ceil(math.max(state.endurance, 0) / state.maxEndurance * 100)
	if percent == state.shownEndurance then return end

	state.shownEndurance = percent
	state.hunter:SetLocalVar("homelander_endurance", percent)
end

function MODE:RoundStart()
	local state = State()
	local survivors = MODE.GetSurvivors()

	for _, ply in ipairs(survivors) do
		GiveWeapons(ply, "weapon_hands_sh", "weapon_walkie_talkie", "weapon_bandage_sh")
		ply:SelectWeapon("weapon_hands_sh")
		zb.GiveRole(ply, "Survivor", Color(120, 190, 120))
	end

	local hunter = state.hunter
	if not IsValid(hunter) or not hunter:Alive() then return end

	state.weapon = FindWeapon()
	state.maxEndurance = self.Endurance + self.EndurancePerSurvivor * #survivors
	state.endurance = state.maxEndurance
	state.releaseAt = CurTime() + self.HeadStart

	-- Organs, bones and blood do not matter for him anymore, only state.endurance does.
	if hunter.organism then hunter.organism.superfighter = true end

	GiveWeapons(hunter, "weapon_hands_sh", state.weapon)
	hunter:SelectWeapon(state.weapon or "weapon_hands_sh")
	hunter:Freeze(true)
	zb.GiveRole(hunter, "Homelander", Color(210, 60, 50))
	UpdateEndurance(state)

	TellEveryone("homelander.chosen", hunter:Name(), self.HeadStart)

	if state.weapon then
		hunter:ChatPrintL("homelander.controls")
	else
		TellEveryone("homelander.no_weapon")
	end
end

function MODE:RoundThink()
	local state = State()

	if state.releaseAt and state.releaseAt <= CurTime() then
		state.releaseAt = nil

		if IsValid(state.hunter) then state.hunter:Freeze(false) end

		TellEveryone("homelander.released")
	end
end

local function IsHunting()
	local hunter = State().hunter

	return IsValid(hunter) and hunter:Alive() and hunter:Team() ~= TEAM_SPECTATOR
end

function MODE:ShouldRoundEnd()
	if not IsHunting() or #MODE.GetSurvivors() == 0 then return true end
end

function MODE:EndRound()
	local hunter = State().hunter
	local survivors = MODE.GetSurvivors()
	local hunting = IsHunting()
	local hunterWon = hunting and #survivors == 0
	local result = hunterWon and "homelander.won" or hunting and "homelander.survived" or "homelander.stopped"

	if IsValid(hunter) then hunter:Freeze(false) end

	for _, ply in ipairs(hunterWon and {hunter} or survivors) do
		ply:GiveExp(math.random(100, 150))
		ply:GiveSkill(math.Rand(0.15, 0.25))
	end

	timer.Simple(2, function()
		net.Start("homelander_end")
			net.WriteBool(hunterWon)
			net.WriteString(result)
		net.Broadcast()
	end)
end
--//

--\\ Homelander in the body simulation
-- He leaves the weapons of the others alone.
function MODE:PlayerCanPickupWeapon(ply, weapon)
	if not MODE.IsHomelander(ply) then return end

	local class = weapon:GetClass()
	if class ~= "weapon_hands_sh" and class ~= State().weapon then return false end
end

local function KillLater(ply, attacker)
	timer.Simple(0, function()
		if not IsValid(ply) or not ply:Alive() or zb.ROUND_STATE ~= 1 then return end

		if IsValid(attacker) then ply:SetPhysicsAttacker(attacker, 5) end
		ply:Kill()
	end)
end

-- Runs before the damage reaches the organs. ply is the player, also while he lies on the ground as a ragdoll.
function MODE:PreHomigradDamage(ply, dmgInfo)
	local state = State()
	local hunter = state.hunter
	if zb.ROUND_STATE ~= 1 or not state.endurance or not IsValid(hunter) or not ply:IsPlayer() then return end

	local damage = dmgInfo:GetDamage()
	local attacker = dmgInfo:GetAttacker()

	if ply == hunter then
		-- Neither his own explosions nor a fall can hurt him.
		if attacker ~= hunter and not dmgInfo:IsDamageType(DMG_FALL) then
			state.endurance = state.endurance - damage
			UpdateEndurance(state)

			if state.endurance <= 0 then KillLater(hunter, attacker) end
		end

		-- Without damage and force he does not stumble either.
		dmgInfo:SetDamage(0)
		dmgInfo:SetDamageForce(vector_origin)
	elseif attacker == hunter then
		state.hurt[ply] = (state.hurt[ply] or 0) + damage

		if state.hurt[ply] >= LETHAL_DAMAGE then KillLater(ply, hunter) end
	end
end

-- Flying into a wall turns players into ragdolls, except for those the game calls stimulated. Only read on the server.
function MODE:SetupMove(ply)
	if MODE.IsHomelander(ply) and ply.organism then ply.organism.noradrenalineActive = true end
end

-- Whatever still knocks him over, he gets up at once.
function MODE:Fake(ply)
	if not MODE.IsHomelander(ply) then return end

	timer.Simple(0, function()
		if IsValid(ply) and ply:Alive() and IsValid(ply.FakeRagdoll) then hg.FakeUp(ply, true, true) end
	end)
end
--//
