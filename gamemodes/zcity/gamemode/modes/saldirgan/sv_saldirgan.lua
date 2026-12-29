local MODE = MODE

MODE.start_time = 8
MODE.end_time = 10

MODE.ROUND_TIME = MODE.HeadStart + MODE.SurviveTime + MODE.SwatTime + 60 -- only a safety net, ShouldRoundEnd comes first

MODE.randomSpawns = true
MODE.ForBigMaps = false
MODE.Chance = 0.06

MODE.MinPlayers = 4
MODE.MaxSwat = 8

local INTEL_DELAY = 25 -- how often SWAT hears where the shooter was seen
local WARNINGS = {60, 30, 10} -- seconds before SWAT arrives

-- Nothing in here is a weapon.
MODE.LootSpawn = true
MODE.LootTable = {
	{50, {
		{4, "weapon_smallconsumable"},
		{4, "weapon_bigconsumable"},
		{4, "weapon_ducttape"},
		{3, "hg_flashlight"},
		{3, "weapon_walkie_talkie"},
		{3, "weapon_hg_jam"},
	}},
	{50, {
		{6, "weapon_bandage_sh"},
		{4, "weapon_tourniquet"},
		{3, "weapon_bigbandage_sh"},
		{3, "weapon_painkillers"},
		{2, "weapon_medkit_sh"},
		{1, "weapon_adrenaline"},
		{1, "weapon_bloodbag"},
	}},
}

util.AddNetworkString("saldirgan_start")
util.AddNetworkString("saldirgan_intel")
util.AddNetworkString("saldirgan_end")

local CIVILIAN, SHOOTER, SWAT = MODE.ROLE_CIVILIAN, MODE.ROLE_SHOOTER, MODE.ROLE_SWAT

-- Everything that belongs to one round lives in MODE.saved, the round system empties it before Intermission.
local function State()
	return MODE.saved
end

local function Playing(ply)
	return ply:Team() ~= TEAM_SPECTATOR
end

local function SetRole(ply, role)
	ply:SetNWInt("saldirgan_role", role)
end

-- Somebody who lies on the ground and can't get up without help is out, just like in the other modes.
local function CanGoOn(ply)
	if not ply:Alive() or not Playing(ply) then return false end

	return not (ply.organism and ply.organism.incapacitated)
end

local function WithRole(role, alive)
	local found = {}

	for _, ply in player.Iterator() do
		if MODE.GetRole(ply) == role and (not alive or CanGoOn(ply)) then found[#found + 1] = ply end
	end

	return found
end

local function CountSurvivors()
	SetGlobalInt("saldirgan_left", #WithRole(CIVILIAN, true))
end

local function TellEveryone(key, ...)
	for _, ply in player.Iterator() do
		ply:ChatPrintL(key, ...)
	end
end

local function GetCenter(ply)
	return hg.GetCurrentCharacter(ply):WorldSpaceCenter()
end

function MODE:CanLaunch()
	local count = 0

	for _, ply in player.Iterator() do
		if Playing(ply) then count = count + 1 end
	end

	return count >= self.MinPlayers
end

--\\ Preparing the round
-- Bots can't hunt, so they only get the job if there is no other choice. Nobody gets it twice in a row.
local function ChooseShooter(players)
	local humans, others = {}, {}

	for _, ply in ipairs(players) do
		if ply ~= MODE.lastShooter then
			local list = ply:IsBot() and others or humans
			list[#list + 1] = ply
		end
	end

	local pool = #humans > 0 and humans or #others > 0 and others or players

	return pool[math.random(#pool)]
end

-- A spawn point far away from these players
local function FarSpawn(players)
	local best, bestDist

	for _ = 1, 16 do
		local pos = zb:GetRandomSpawn()
		if not pos then break end

		local nearest = math.huge

		for _, ply in ipairs(players) do
			nearest = math.min(nearest, ply:GetPos():DistToSqr(pos))
		end

		if not best or nearest > bestDist then best, bestDist = pos, nearest end
	end

	return best
end

local function SetImmune(ply, immune)
	if ply.organism then ply.organism.godmode = immune end
end

local function MakeShooter(state, ply, others)
	state.shooter = ply
	state.shooterName = ply:Name()
	MODE.lastShooter = ply

	SetRole(ply, SHOOTER)
	ply:SetupTeam(1)
	SetImmune(ply, true) -- until the head start is over

	local pos = FarSpawn(others)
	if pos then ply:SetPos(pos) end
end

function MODE:Intermission()
	game.CleanUpMap()

	local state = State()
	local players = {}

	SetGlobalInt("saldirgan_left", 0)
	SetGlobalFloat("saldirgan_release", CurTime() + self.start_time + self.HeadStart)
	SetGlobalFloat("saldirgan_swat", CurTime() + self.start_time + self.HeadStart + self.SurviveTime)
	SetGlobalFloat("saldirgan_finish", 0)

	for _, ply in player.Iterator() do
		SetRole(ply, MODE.ROLE_NONE)

		if Playing(ply) then
			SetRole(ply, CIVILIAN)
			ApplyAppearance(ply)
			ply:SetupTeam(0)
			players[#players + 1] = ply
		end
	end

	if #players > 0 then
		local shooter = ChooseShooter(players)

		table.RemoveByValue(players, shooter)
		MakeShooter(state, shooter, players)
	end

	net.Start("saldirgan_start")
	net.Broadcast()
end

function MODE:CanSpawn()
end

function MODE:GiveEquipment()
end
--//

--\\ Equipment
local shooterGuns = {
	{"weapon_akm", {{"holo6"}, {"holo4"}}},
	{"weapon_ak74", {{"holo6"}, {"holo4"}}},
	{"weapon_m4a1", {{"holo1", "grip1"}, {"holo5", "grip3"}}},
	{"weapon_hk416", {{"holo1", "grip1"}, {"holo5", "grip3"}}},
	{"weapon_saiga12"},
}

local shooterGear = {
	"weapon_sogknife",
	"weapon_hg_type59_tpik",
	"weapon_hg_molotov_tpik",
	"weapon_hg_smokenade_tpik",
	"weapon_hg_flashbang_tpik",
	"weapon_adrenaline",
	"weapon_medkit_sh",
	"weapon_tourniquet",
	"weapon_bandage_sh",
}

-- One thing each that helps to hide, to talk or to stay alive
local civilianGear = {
	"weapon_hg_jam",
	"weapon_hg_jam",
	"weapon_ducttape",
	"weapon_walkie_talkie",
	"weapon_medkit_sh",
	"weapon_painkillers",
}

-- What the unarmed can carry besides medicine. Everything that is not in here stays on the ground.
local harmless = {
	["weapon_hands_sh"] = true,
	["weapon_walkie_talkie"] = true,
	["weapon_hg_jam"] = true,
	["weapon_ducttape"] = true,
	["weapon_smallconsumable"] = true,
	["weapon_bigconsumable"] = true,
}

-- Also asked when somebody searches a body or grabs something while lying on the ground.
function MODE:PlayerCanPickupWeapon(ply, weapon)
	if MODE.GetRole(ply) ~= CIVILIAN or harmless[weapon:GetClass()] or weapon.Category == "ZCity Medicine" then return end

	return false
end

local function GiveQuietly(ply, give)
	ply:SetSuppressPickupNotices(true)
	ply.noSound = true

	give()

	ply:SetSuppressPickupNotices(false)

	timer.Simple(0.1, function()
		if IsValid(ply) then ply.noSound = false end
	end)
end

local function GiveInventory(ply, ...)
	local inv = ply:GetNetVar("Inventory") or {}
	inv["Weapons"] = inv["Weapons"] or {}

	for _, item in ipairs({...}) do
		inv["Weapons"][item] = true
	end

	ply:SetNetVar("Inventory", inv)
end

local function GiveGun(ply, class, magazines, attachments)
	local gun = ply:Give(class)
	if not IsValid(gun) then return end

	ply:GiveAmmo(gun:GetMaxClip1() * magazines, gun:GetPrimaryAmmoType(), true)
	if attachments then hg.AddAttachmentForce(ply, gun, attachments) end

	return gun
end

local function EquipShooter(ply)
	ply:SetPlayerClass("terrorist")

	GiveQuietly(ply, function()
		local gun = shooterGuns[math.random(#shooterGuns)]

		GiveInventory(ply, "hg_sling", "hg_flashlight")
		GiveGun(ply, gun[1], 7, gun[2] and gun[2][math.random(#gun[2])])
		GiveGun(ply, "weapon_deagle", 4)
		GiveGun(ply, "weapon_glock18c", 4)

		for _, class in ipairs(shooterGear) do
			ply:Give(class)
		end

		ply:Give("weapon_hands_sh")
		ply:SelectWeapon(gun[1])
		hg.AddArmor(ply, {"vest1", "helmet1", "mask1"})
	end)

	local org = ply.organism

	if org then
		if org.stamina then org.stamina.range = 220 end
		org.recoilmul = 0.6
	end

	zb.GiveRole(ply, "Shooter", Color(190, 15, 15))
end

local function EquipCivilian(ply)
	GiveQuietly(ply, function()
		GiveInventory(ply, "hg_flashlight")
		ply:Give("weapon_hands_sh")
		ply:Give("weapon_bandage_sh")
		ply:Give(civilianGear[math.random(#civilianGear)])
		ply:SelectWeapon("weapon_hands_sh")
	end)

	zb.GiveRole(ply, "Survivor", Color(206, 203, 192))
end
--//

--\\ Round flow
function MODE:RoundStart()
	local state = State()
	local now = CurTime()

	-- The shooter may have left while the round was starting.
	if not IsValid(state.shooter) or not state.shooter:Alive() or not Playing(state.shooter) then
		local civilians = WithRole(CIVILIAN, true)

		if IsValid(state.shooter) then
			SetImmune(state.shooter, false)
			SetRole(state.shooter, MODE.ROLE_NONE)
		end

		if #civilians == 0 then return end

		local shooter = ChooseShooter(civilians)

		table.RemoveByValue(civilians, shooter)
		MakeShooter(state, shooter, civilians)
	end

	local civilians = WithRole(CIVILIAN, true)

	if #civilians == 0 then return end -- nobody to hunt, ShouldRoundEnd stops the round

	state.phase = "hide"
	state.releaseAt = now + self.HeadStart
	state.swatAt = state.releaseAt + self.SurviveTime

	SetGlobalFloat("saldirgan_release", state.releaseAt)
	SetGlobalFloat("saldirgan_swat", state.swatAt)

	EquipShooter(state.shooter)

	for _, ply in ipairs(civilians) do
		EquipCivilian(ply)
	end
end

local function Release(state)
	local shooter = state.shooter

	state.phase = "hunt"

	if IsValid(shooter) then
		SetImmune(shooter, false)
		if shooter:Alive() then hg.FakeUp(shooter, true, true) end
	end

	TellEveryone("saldirgan.released")
end

local function SpawnSwat(ply, index, pos)
	SetRole(ply, SWAT) -- first, the unarmed can't pick up the equipment

	if ply:Alive() then
		-- One of the survivors: gets up, healthy and without the things from before
		if ply:InVehicle() then ply:ExitVehicle() end

		hg.organism.Clear(ply.organism)
		hg.FakeUp(ply, true, true)
		ply:StripWeapons()
	else
		ply:Spawn()
		ply:Freeze(false)
	end

	ply:SetupTeam(0)
	if pos then hg.tpPlayer(pos, ply, index, 0) end

	GiveQuietly(ply, function()
		zb.modes.hmcd:EquipSWAT(ply, index)
	end)
end

local function SendIntel(state)
	local shooter = state.shooter
	state.intelAt = CurTime() + INTEL_DELAY

	if not IsValid(shooter) or not shooter:Alive() then return end

	net.Start("saldirgan_intel")
		net.WriteVector(GetCenter(shooter))
	net.Send(WithRole(SWAT))
end

-- The dead come back as SWAT. If nobody died, half of the survivors go out and get armed.
local function CallSwat(state)
	local team = {}

	for _, ply in player.Iterator() do
		if Playing(ply) and not ply:Alive() and ply ~= state.shooter then team[#team + 1] = ply end
	end

	table.Shuffle(team)

	local survivors = WithRole(CIVILIAN, true)

	if #team == 0 then
		table.Shuffle(survivors)

		for i = 1, math.ceil(#survivors / 2) do
			team[i] = survivors[i]
		end
	end

	state.phase = "swat"
	state.finishAt = CurTime() + MODE.SwatTime
	SetGlobalFloat("saldirgan_finish", state.finishAt)

	local pos = FarSpawn({state.shooter})

	for i = 1, math.min(#team, MODE.MaxSwat) do
		SpawnSwat(team[i], i, pos)
	end

	CountSurvivors()
	EmitSound("snd_jack_hmcd_policesiren.wav", vector_origin, 0, CHAN_AUTO, 1, 125, 0, 100)
	TellEveryone("saldirgan.swat_arrived")
	SendIntel(state)
end

function MODE:RoundThink()
	local state = State()
	local now = CurTime()

	CountSurvivors()

	if state.phase == "hide" then
		if now >= state.releaseAt then Release(state) end
	elseif state.phase == "hunt" then
		for i, seconds in ipairs(WARNINGS) do
			if (state.warned or 0) < i and now >= state.swatAt - seconds then
				state.warned = i
				TellEveryone("saldirgan.swat_soon", seconds)
			end
		end
	elseif state.phase == "swat" and now >= state.intelAt then
		SendIntel(state)
	end
end

local function GetOutcome(state)
	local shooter = state.shooter

	if not IsValid(shooter) or not Playing(shooter) then return MODE.OUTCOME_LEFT end
	if not CanGoOn(shooter) or shooter:GetNetVar("handcuffed", false) then return MODE.OUTCOME_STOPPED end

	local survivors = #WithRole(CIVILIAN, true)

	if state.phase ~= "swat" then
		if survivors == 0 then return MODE.OUTCOME_KILLED_ALL end

		return
	end

	if survivors + #WithRole(SWAT, true) == 0 then return MODE.OUTCOME_KILLED_ALL end
	if CurTime() >= state.finishAt then return survivors > 0 and MODE.OUTCOME_SURVIVED or MODE.OUTCOME_ESCAPED end
end

function MODE:ShouldRoundEnd()
	local state = State()

	if state.phase then
		state.outcome = GetOutcome(state)
	else
		state.outcome = MODE.OUTCOME_CANCELLED
	end

	if state.outcome then return true end

	-- Here and not in RoundThink, so a round that is already decided never calls SWAT.
	if state.phase == "hunt" and CurTime() >= state.swatAt then CallSwat(state) end
end

function MODE:EndRound()
	local state = State()
	local outcome = state.outcome or #WithRole(CIVILIAN, true) > 0 and MODE.OUTCOME_SURVIVED or MODE.OUTCOME_ESCAPED
	local shooter = state.shooter
	local shooterWon = outcome == MODE.OUTCOME_KILLED_ALL or outcome == MODE.OUTCOME_ESCAPED
	local winners = {}

	if IsValid(shooter) then SetImmune(shooter, false) end

	if shooterWon then
		if IsValid(shooter) then
			winners[1] = shooter
			shooter:GiveExp(math.random(100, 150))
			shooter:GiveSkill(math.Rand(0.15, 0.25))
		end
	else
		for _, ply in ipairs(WithRole(CIVILIAN, true)) do
			winners[#winners + 1] = ply
			ply:GiveExp(math.random(40, 60))
			ply:GiveSkill(math.Rand(0.1, 0.15))
		end

		if outcome == MODE.OUTCOME_STOPPED then
			for _, ply in ipairs(WithRole(SWAT)) do
				winners[#winners + 1] = ply
				ply:GiveExp(math.random(15, 30))
				ply:GiveSkill(math.Rand(0.05, 0.1))
			end
		end
	end

	CountSurvivors()

	local name = state.shooterName or ""

	timer.Simple(2, function()
		net.Start("saldirgan_end")
			net.WriteUInt(outcome, 3)
			net.WriteString(name)
			net.WriteUInt(#winners, 8)

			for _, ply in ipairs(winners) do
				net.WriteEntity(IsValid(ply) and ply or NULL)
			end
		net.Broadcast()
	end)
end
--//
