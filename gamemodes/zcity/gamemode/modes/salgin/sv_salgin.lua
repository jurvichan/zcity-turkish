local MODE = MODE

MODE.start_time = 8
MODE.end_time = 10
MODE.ROUND_TIME = MODE.start_time + MODE.Incubation + 270 -- counted from the start screen

MODE.GuiltDisabled = true
MODE.randomSpawns = true
MODE.LootSpawn = true -- the loot of Homicide
MODE.LootOnTime = true
MODE.LootDivTime = 300
MODE.ForBigMaps = false
MODE.Chance = 0.06

MODE.MinPlayers = 3

local RISE_DELAY = 4 -- seconds until a dead human gets up where he died
local RETURN_DELAY = 9 -- seconds until a dead zombie comes back somewhere else
local RETURN_DISTANCE = 1000 -- a zombie does not come back closer to a human than this
local COUGH_TIME = 20 -- the sick player coughs this long before he turns

local melee = {"weapon_bat", "weapon_hatchet", "weapon_hammer", "weapon_leadpipe", "weapon_hg_crowbar", "weapon_hg_shovel", "weapon_pocketknife"}
local pistols = {"weapon_makarov", "weapon_glock17", "weapon_m9beretta"}

util.AddNetworkString("salgin_start")
util.AddNetworkString("salgin_turn")
util.AddNetworkString("salgin_outbreak")
util.AddNetworkString("salgin_end")

-- Everything that belongs to one round lives in MODE.saved, the round system empties it before Intermission.
local function State()
	return MODE.saved
end

local function Playing(ply)
	return IsValid(ply) and ply:Team() ~= TEAM_SPECTATOR
end

local function GetPlayers()
	local players = {}

	for _, ply in player.Iterator() do
		if Playing(ply) then players[#players + 1] = ply end
	end

	return players
end

-- Alive and without the disease
local function GetHealthy()
	local carrier = State().carrier
	local healthy = {}

	for _, ply in ipairs(MODE.GetHumans()) do
		if ply ~= carrier then healthy[#healthy + 1] = ply end
	end

	return healthy
end

local function IsSick(state, ply)
	return MODE.IsInfected(ply) or state.rising[ply] ~= nil or ply == state.carrier and ply:Alive()
end

function MODE:CanLaunch()
	return #GetPlayers() >= self.MinPlayers
end

--\\ The first patient
-- Whoever had the role least often, so that everybody gets a turn.
local function ChooseCarrier(state, players, turnsAt)
	local pool, fewest = {}

	for _, ply in ipairs(players) do
		local times = ply.salginTimes or 0

		if not fewest or times < fewest then pool, fewest = {}, times end
		if times == fewest then pool[#pool + 1] = ply end
	end

	local carrier = pool[math.random(#pool)]
	if not carrier then return end

	carrier.salginTimes = (carrier.salginTimes or 0) + 1
	carrier:SetLocalVar("salgin_turns_at", turnsAt)

	state.carrier = carrier
	state.carrierName = carrier:Name()
	state.turnsAt = turnsAt
end

-- He dies and gets up again like everybody else.
local function Turn(state)
	local carrier = state.carrier
	if not state.turnsAt or not IsValid(carrier) or not carrier:Alive() then return end

	carrier:Kill()
end

net.Receive("salgin_turn", function(_, ply)
	if zb.CROUND ~= MODE.name or zb.ROUND_STATE ~= 1 then return end

	local state = State()
	if ply == state.carrier then Turn(state) end
end)

local function Incubate(state)
	local carrier = state.carrier
	if not state.turnsAt or not IsValid(carrier) or not carrier:Alive() then return end

	local left = state.turnsAt - CurTime()

	if left <= 0 then
		Turn(state)
	elseif left <= COUGH_TIME and (state.coughAt or 0) <= CurTime() then
		state.coughAt = CurTime() + math.Rand(4, 7)
		hg.organism.module.random_events.TriggerRandomEvent(carrier, "Cough")
	end
end

-- Without a sick player (he left the game) somebody else gets the disease.
local function KeepDisease(state)
	for _, ply in ipairs(GetPlayers()) do
		if IsSick(state, ply) then return end
	end

	local healthy = GetHealthy()
	if #healthy < 2 then return end

	ChooseCarrier(state, healthy, CurTime() + MODE.Incubation / 2)

	if IsValid(state.carrier) then state.carrier:ChatPrintL("salgin.new_carrier") end
end
--//

--\\ Rising
-- A corpse that gets up leaves its weapons on the ground.
local function DropWeapons(corpse)
	local weapons = corpse.inventory and corpse.inventory.Weapons
	if not weapons then return end

	for class, weapon in pairs(weapons) do
		if isentity(weapon) and IsValid(weapon) and weapon:IsWeapon() and not weapon.NoDrop and not IsValid(weapon:GetOwner()) then
			weapon:SetParent(NULL)
			weapon:SetPos(corpse:GetPos() + VectorRand(-12, 12) + vector_up * 12)
			weapon:SetNoDraw(false)
			weapon:DrawShadow(true)
			weapon:RemoveSolidFlags(FSOLID_NOT_SOLID)

			local phys = weapon:GetPhysicsObject()

			if IsValid(phys) then
				phys:EnableMotion(true)
				phys:Wake()
			end

			weapons[class] = nil
		end
	end
end

-- A random spawn point that is not next to a human, or the one that is farthest away from them
local function GetReturnPos()
	local humans = MODE.GetHumans()
	local far, best, bestDist = {}

	for _, pos in ipairs(zb.TranslatePointsToVectors(zb.GetMapPoints("RandomSpawns") or {})) do
		local nearest = math.huge

		for _, ply in ipairs(humans) do
			nearest = math.min(nearest, ply:GetPos():DistToSqr(pos))
		end

		if nearest >= RETURN_DISTANCE * RETURN_DISTANCE then far[#far + 1] = pos end
		if not best or nearest > bestDist then best, bestDist = pos, nearest end
	end

	return far[math.random(math.max(#far, 1))] or best or zb:GetRandomSpawn()
end

local function Rise(state, ply)
	state.rising[ply] = nil

	local first = not MODE.IsInfected(ply)
	local corpse = ply:GetNWEntity("RagdollDeath")
	local pos

	if first and IsValid(corpse) then
		corpse:SetNotSolid(true)
		pos = hg.GetUpPos(ply, corpse:GetPos(), 50, 50)
	end

	ply:Spawn()
	if not ply:Alive() then return end

	ply:SetTeam(0)

	if pos then
		ply:SetPos(pos)
		DropWeapons(corpse)
		corpse:Remove()
	else
		hg.tpPlayer(GetReturnPos(), ply, 1, 0)
	end

	-- The class takes the clothes of the player, without them it needs a name of its own set.
	local clothes = ply.CurAppearance and ply.CurAppearance.AClothes
	ply.PreZombClass = not (clothes and clothes.main and clothes.pants and clothes.boots) and "Rebel" or nil

	ply:SetNWBool("salgin_infected", true)
	ply:SetLocalVar("salgin_rises_at", false)
	ply:SetPlayerClass("headcrabzombie")
	ply:EmitSound("npc/zombie/zombie_alert" .. math.random(3) .. ".wav", 80)
	zb.GiveRole(ply, "Zombie", Color(150, 30, 24))

	if first then ply:ChatPrintL("salgin.risen", RETURN_DELAY) end

	if not state.outbreak then
		state.outbreak = true

		net.Start("salgin_outbreak")
		net.Broadcast()
	end
end

local function RiseLater(state, ply, delay)
	state.rising[ply] = CurTime() + delay
	ply:SetLocalVar("salgin_rises_at", state.rising[ply])
end

function MODE:PlayerDeath(ply)
	if zb.ROUND_STATE ~= 1 or not Playing(ply) then return end

	local state = State()

	if ply == state.carrier then
		state.turnsAt = nil
		ply:SetLocalVar("salgin_turns_at", false)
	elseif not MODE.IsInfected(ply) then
		state.lastVictim = ply
	end

	RiseLater(state, ply, MODE.IsInfected(ply) and RETURN_DELAY or RISE_DELAY)
end
--//

--\\ Round flow
function MODE:Intermission()
	game.CleanUpMap()

	local state = State()
	state.rising = {}

	local players = GetPlayers()

	for _, ply in player.Iterator() do
		ply:SetNWBool("salgin_infected", false)
		ply:SetLocalVar("salgin_turns_at", false)
		ply:SetLocalVar("salgin_rises_at", false)
	end

	for _, ply in ipairs(players) do
		ApplyAppearance(ply)
		ply:SetupTeam(0)
	end

	ChooseCarrier(state, players, CurTime() + self.start_time + self.Incubation)

	net.Start("salgin_start")
	net.Broadcast()
end

function MODE:CanSpawn()
end

function MODE:GiveEquipment()
end

local function Equip(ply, armed)
	ply:SetSuppressPickupNotices(true)
	ply.noSound = true

	local inventory = ply:GetNetVar("Inventory", {})
	inventory["Weapons"] = inventory["Weapons"] or {}
	inventory["Weapons"]["hg_flashlight"] = true
	ply:SetNetVar("Inventory", inventory)

	ply:Give("weapon_hands_sh")
	ply:Give("weapon_bandage_sh")
	ply:Give("weapon_walkie_talkie")
	ply:Give(melee[math.random(#melee)])

	if armed then ply:GiveSwep(pistols, 2) end

	ply:SelectWeapon("weapon_hands_sh")
	ply:SetSuppressPickupNotices(false)

	timer.Simple(0.1, function()
		if IsValid(ply) then ply.noSound = false end
	end)
end

function MODE:RoundStart()
	local state = State()
	local humans = MODE.GetHumans()
	table.Shuffle(humans)

	-- Every third player has a pistol. The sick one can be among them, so nobody can be told apart by his weapons.
	for i, ply in ipairs(humans) do
		Equip(ply, i % 3 == 1)
		zb.GiveRole(ply, ply == state.carrier and "Carrier" or "Survivor", ply == state.carrier and Color(150, 30, 24) or Color(120, 190, 120))
	end

	if IsValid(state.carrier) then
		state.turnsAt = CurTime() + self.Incubation
		state.carrier:SetLocalVar("salgin_turns_at", state.turnsAt)
	end
end

function MODE:RoundThink()
	local state = State()
	local now = CurTime()

	KeepDisease(state)
	Incubate(state)

	for _, ply in ipairs(GetPlayers()) do
		if not ply:Alive() then
			local time = state.rising[ply]

			if time and time <= now then
				Rise(state, ply)
			elseif not time and state.outbreak then
				RiseLater(state, ply, RETURN_DELAY) -- joined late or died without a death event
			end
		end
	end
end

function MODE:ShouldRoundEnd()
	local healthy = #GetHealthy()
	if healthy == 0 then return true end

	-- One healthy player left and nobody who could make him sick
	if healthy > 1 then return end

	for _, ply in ipairs(GetPlayers()) do
		if IsSick(State(), ply) then return end
	end

	return true
end

function MODE:EndRound()
	local state = State()
	local healthy = GetHealthy()
	local infectionWon = #healthy == 0
	local winners = healthy

	if infectionWon then
		winners = {}

		-- The last human did not want this.
		for _, ply in ipairs(GetPlayers()) do
			if IsSick(state, ply) and ply ~= state.lastVictim then winners[#winners + 1] = ply end
		end
	end

	for _, ply in ipairs(winners) do
		ply:GiveExp(math.random(100, 150))
		ply:GiveSkill(math.Rand(0.15, 0.25))
	end

	local name = state.carrierName or ""

	timer.Simple(2, function()
		net.Start("salgin_end")
			net.WriteBool(infectionWon)
			net.WriteString(name)
			net.WriteUInt(#winners, 8)

			for _, ply in ipairs(winners) do
				net.WriteEntity(ply)
			end
		net.Broadcast()
	end)
end
--//

-- The infected cannot hurt each other. Runs before the damage reaches the organs.
function MODE:PreHomigradDamage(ply, dmgInfo)
	local attacker = dmgInfo:GetAttacker()

	if ply == attacker or not ply:IsPlayer() or not IsValid(attacker) or not attacker:IsPlayer() then return end

	if MODE.IsInfected(ply) and MODE.IsInfected(attacker) then
		dmgInfo:SetDamage(0)
		dmgInfo:SetDamageForce(vector_origin)
	end
end
