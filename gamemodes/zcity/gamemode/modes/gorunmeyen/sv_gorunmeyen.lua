local MODE = MODE

MODE.start_time = 8
MODE.end_time = 10
MODE.ROUND_TIME = MODE.start_time + 300 -- counted from the start screen

MODE.GuiltDisabled = true -- shooting at something nobody sees hits friends
MODE.randomSpawns = true -- only until Intermission puts both sides in their places
MODE.LootSpawn = false
MODE.ForBigMaps = false
MODE.Chance = 0.06

MODE.MinPlayers = 3

-- How much damage the unseen player takes before he dies. A rifle bullet is about 40.
MODE.Endurance = 250
MODE.EndurancePerEnemy = 50

local KNIFE = "weapon_sogknife"
local STAB_DELAY = 0.3 -- one swing can hit several times
local STABS = 2 -- to kill somebody who faces him, from behind or on the ground one is enough
local STAB_DAMAGE = 25 -- what the first stab does to the body
local BEHIND = 0.5 -- how much both look into the same direction, 1 is exactly the same
local REVEAL_HIT, REVEAL_KILL = 1.2, 2 -- seconds he can be seen
local LEAP_DELAY = 6
local LEAP_FORWARD, LEAP_UP = 650, 250

local guns = {"weapon_hk416", "weapon_m4a1", "weapon_mp5", "weapon_p90", "weapon_remington870", "weapon_xm1014"}

util.AddNetworkString("gorunmeyen_start")
util.AddNetworkString("gorunmeyen_end")

-- Everything that belongs to one round lives in MODE.saved, the round system empties it before Intermission.
local function State()
	return MODE.saved
end

local function GetPlayers()
	local players = {}

	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR then players[#players + 1] = ply end
	end

	return players
end

local function IsHunting()
	local hunter = State().hunter

	return IsValid(hunter) and hunter:Alive() and hunter:Team() ~= TEAM_SPECTATOR
end

function MODE:CanLaunch()
	return #GetPlayers() >= self.MinPlayers
end

--\\ Round flow
-- Whoever had the role least often, so that everybody gets a turn.
local function ChooseHunter(players)
	local pool, fewest = {}

	for _, ply in ipairs(players) do
		local times = ply.gorunmeyenTimes or 0

		if not fewest or times < fewest then pool, fewest = {}, times end
		if times == fewest then pool[#pool + 1] = ply end
	end

	return pool[math.random(#pool)]
end

-- A random place for the squad and one of the farthest places for the hunter
local function PickPlaces()
	local points = zb.TranslatePointsToVectors(zb.GetMapPoints("RandomSpawns") or {})

	for _ = 1, #points < 2 and 24 or 0 do
		points[#points + 1] = zb:GetRandomSpawn()
	end

	local squad = points[math.random(math.max(#points, 1))]
	if not squad then return end

	table.sort(points, function(a, b)
		return a:DistToSqr(squad) > b:DistToSqr(squad)
	end)

	return squad, points[math.random(math.max(math.floor(#points / 6), 1))]
end

local function Reveal(hunter, seconds)
	hunter:SetNWFloat("gorunmeyen_reveal", math.max(hunter:GetNWFloat("gorunmeyen_reveal", 0), CurTime() + seconds))
end

function MODE:Intermission()
	game.CleanUpMap()

	local state = State()
	state.stabs = {}

	for _, ply in player.Iterator() do
		ply:SetNWBool("gorunmeyen", false)
		ply:SetNWFloat("gorunmeyen_reveal", 0)
		ply:SetLocalVar("gorunmeyen_leap_at", 0)
	end

	local players = GetPlayers()
	local hunter = ChooseHunter(players)
	local squadPos, hunterPos = PickPlaces()
	local place = 0

	for _, ply in ipairs(players) do
		ply:SetupTeam(0)

		if ply == hunter then
			state.hunter = hunter
			hunter.gorunmeyenTimes = (hunter.gorunmeyenTimes or 0) + 1
			hunter:SetNWBool("gorunmeyen", true)
			hunter:SetPlayerClass("gorunmeyen")

			if hunterPos then hg.tpPlayer(hunterPos, hunter, 1, 0) end
		else
			place = place + 1
			ply:SetPlayerClass("swat")

			if squadPos then hg.tpPlayer(squadPos, ply, place, 0) end
		end
	end

	net.Start("gorunmeyen_start")
	net.Broadcast()
end

function MODE:CanSpawn()
end

function MODE:GiveEquipment()
end

local function Give(ply, func)
	ply:SetSuppressPickupNotices(true)
	ply.noSound = true
	ply:Give("weapon_hands_sh")

	func()

	ply:SetSuppressPickupNotices(false)

	timer.Simple(0.1, function()
		if IsValid(ply) then ply.noSound = false end
	end)
end

local function EquipSquad(ply, index)
	Give(ply, function()
		local inventory = ply:GetNetVar("Inventory", {})
		inventory["Weapons"] = inventory["Weapons"] or {}
		inventory["Weapons"]["hg_sling"] = true
		inventory["Weapons"]["hg_flashlight"] = true
		ply:SetNetVar("Inventory", inventory)

		ply:GiveSwep(guns, 5)
		ply:GiveSwep("weapon_glock17", 2)
		ply:Give("weapon_medkit_sh")
		ply:Give("weapon_tourniquet")
		ply:Give("weapon_walkie_talkie")

		-- Its alarm is the only thing that sees him.
		if index % 4 == 1 then ply:Give("weapon_hg_motiontracker") end

		hg.AddArmor(ply, "ent_armor_helmet1")
		hg.AddArmor(ply, "ent_armor_vest4")
	end)

	ply:SelectWeapon("weapon_hands_sh")
end

local function UpdateEndurance(state)
	local percent = math.ceil(math.max(state.endurance, 0) / state.maxEndurance * 100)
	if percent == state.shownEndurance then return end

	state.shownEndurance = percent
	state.hunter:SetLocalVar("gorunmeyen_endurance", percent)
end

function MODE:RoundStart()
	local state = State()
	local squad = MODE.GetSquad()
	table.Shuffle(squad)

	for i, ply in ipairs(squad) do
		EquipSquad(ply, i)
		zb.GiveRole(ply, "SWAT", Color(0, 0, 190))
	end

	if not IsHunting() then return end

	local hunter = state.hunter
	state.maxEndurance = self.Endurance + self.EndurancePerEnemy * #squad
	state.endurance = state.maxEndurance
	UpdateEndurance(state)

	-- Organs, bones and blood do not matter for him anymore, only state.endurance does.
	if hunter.organism then hunter.organism.superfighter = true end

	Give(hunter, function() hunter:Give(KNIFE) end)
	hunter:SelectWeapon(KNIFE)
	zb.GiveRole(hunter, "Unseen", Color(150, 172, 186))
	hunter:ChatPrintL("gorunmeyen.controls")
end

function MODE:RoundThink()
end

function MODE:ShouldRoundEnd()
	if not IsHunting() or #MODE.GetSquad() == 0 then return true end
end

function MODE:EndRound()
	local hunter = State().hunter
	local squad = MODE.GetSquad()
	local hunting = IsHunting()
	local hunterWon = hunting and #squad == 0
	local result = hunterWon and "hunter_won" or hunting and "time_up" or IsValid(hunter) and hunter:Team() ~= TEAM_SPECTATOR and "hunter_dead" or "hunter_left"
	local name = ""

	if IsValid(hunter) then
		name = hunter:Name()
		hunter:SetNWString("PlayerName", name)
	end

	for _, ply in ipairs(hunterWon and {hunter} or squad) do
		ply:GiveExp(math.random(100, 150))
		ply:GiveSkill(math.Rand(0.15, 0.25))
	end

	timer.Simple(2, function()
		net.Start("gorunmeyen_end")
			net.WriteBool(hunterWon)
			net.WriteString(result)
			net.WriteString(name)
		net.Broadcast()
	end)
end
--//

--\\ What the hunter cannot do
function MODE:PlayerCanPickupWeapon(ply, weapon)
	if not MODE.IsUnseen(ply) then return end

	local class = weapon:GetClass()
	if class ~= "weapon_hands_sh" and class ~= KNIFE then return false end
end

function MODE:ZB_CanLootInventory(ply, ent)
	if MODE.IsUnseen(ply) then return ply, ent, false end
end
--//

--\\ Damage
local function KillLater(ply, attacker)
	timer.Simple(0, function()
		if not IsValid(ply) or not ply:Alive() or zb.ROUND_STATE ~= 1 then return end

		if IsValid(attacker) then ply:SetPhysicsAttacker(attacker, 5) end
		ply:Kill()
	end)
end

local function LooksAway(ply, from)
	local a, b = ply:GetAimVector(), from:GetAimVector()
	a.z, b.z = 0, 0

	return a:GetNormalized():Dot(b:GetNormalized()) > BEHIND
end

local function Stab(state, ply, hunter, dmgInfo)
	Reveal(hunter, REVEAL_HIT)

	-- Fists and kicks do not kill.
	if not dmgInfo:IsDamageType(DMG_SLASH) then
		dmgInfo:SetDamage(math.min(dmgInfo:GetDamage(), STAB_DAMAGE))
		return
	end

	local stabs = state.stabs[ply] or {count = 0, at = 0}
	state.stabs[ply] = stabs

	if stabs.at + STAB_DELAY <= CurTime() then
		stabs.count, stabs.at = stabs.count + 1, CurTime()

		if stabs.count >= STABS or IsValid(ply.FakeRagdoll) or LooksAway(ply, hunter) then
			Reveal(hunter, REVEAL_KILL)
			KillLater(ply, hunter)
		end
	end

	dmgInfo:SetDamage(math.min(dmgInfo:GetDamage(), STAB_DAMAGE))
end

-- Runs before the damage reaches the organs. ply is the player, also while he lies on the ground as a ragdoll.
function MODE:PreHomigradDamage(ply, dmgInfo)
	local state = State()
	local hunter = state.hunter
	if zb.ROUND_STATE ~= 1 or not state.endurance or not IsValid(hunter) or not ply:IsPlayer() then return end

	local damage = dmgInfo:GetDamage()
	local attacker = dmgInfo:GetAttacker()

	if ply == hunter then
		-- Falling does not hurt him.
		if attacker ~= hunter and not dmgInfo:IsDamageType(DMG_FALL) then
			state.endurance = state.endurance - damage
			UpdateEndurance(state)
			Reveal(hunter, REVEAL_HIT)

			if state.endurance <= 0 then KillLater(hunter, attacker) end
		end

		-- Without damage and force he does not stumble either.
		dmgInfo:SetDamage(0)
		dmgInfo:SetDamageForce(vector_origin)
	elseif attacker == hunter and damage > 1 then
		Stab(state, ply, hunter, dmgInfo)
	end
end
--//

--\\ Movement
-- Jumping again in the air throws him forward.
function MODE:KeyPress(ply, key)
	if key ~= IN_JUMP or zb.ROUND_STATE ~= 1 or not MODE.IsUnseen(ply) or not ply:Alive() then return end
	if ply:OnGround() or ply:InVehicle() or ply:GetMoveType() ~= MOVETYPE_WALK or IsValid(ply.FakeRagdoll) then return end

	local state = State()
	if (state.leapAt or 0) > CurTime() then return end

	state.leapAt = CurTime() + LEAP_DELAY
	ply:SetLocalVar("gorunmeyen_leap_at", state.leapAt)
	ply:SetVelocity(ply:GetAimVector() * LEAP_FORWARD + vector_up * LEAP_UP)
end

-- Flying into a wall turns players into ragdolls, except for those the game calls stimulated. Only read on the server.
function MODE:SetupMove(ply)
	if MODE.IsUnseen(ply) and ply.organism then ply.organism.noradrenalineActive = true end
end

-- Only running can be heard.
function MODE:HG_PlayerFootstep(ply)
	if MODE.IsUnseen(ply) and not ply:IsSprinting() then return true end
end

-- Whatever still knocks him over, he gets up at once.
function MODE:Fake(ply)
	if not MODE.IsUnseen(ply) then return end

	timer.Simple(0, function()
		if IsValid(ply) and ply:Alive() and IsValid(ply.FakeRagdoll) then hg.FakeUp(ply, true, true) end
	end)
end
--//
