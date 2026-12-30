local MODE = MODE

MODE.start_time = 8
MODE.end_time = 10
MODE.PrepareTime = 45 -- seconds to hide, the robot can't move and sees nothing
MODE.HuntTime = 360
MODE.ROUND_TIME = MODE.start_time + MODE.PrepareTime + MODE.HuntTime

MODE.randomSpawns = true
MODE.LootSpawn = true
MODE.ForBigMaps = false
MODE.Chance = 0.05
MODE.MinPlayers = 3

local TEAM_SURVIVORS, TEAM_ROBOT = 0, 1

-- Guns only shut the robot down for a few seconds, so they buy time. Few of them, otherwise nobody hides.
MODE.LootTable = {
	{55, {
		{10, "weapon_bandage_sh"},
		{8, "weapon_tourniquet"},
		{6, "weapon_painkillers"},
		{6, "weapon_smallconsumable"},
		{5, "weapon_ducttape"},
		{4, "weapon_walkie_talkie"},
		{3, "weapon_bigbandage_sh"},
		{2, "weapon_medkit_sh"},
		{1, "weapon_adrenaline"},
	}},
	{25, {
		{4, "weapon_hg_smokenade_tpik"},
		{3, "weapon_hg_crowbar"},
		{3, "weapon_leadpipe"},
		{2, "weapon_bat"},
		{2, "weapon_hatchet"},
	}},
	{20, {
		{8, "*ammo*"},
		{4, "weapon_hk_usp"},
		{4, "weapon_glock17"},
		{3, "weapon_revolver357"},
		{2, "weapon_doublebarrel_short"},
		{1, "weapon_remington870"},
	}},
}

util.AddNetworkString("type05_start")
util.AddNetworkString("type05_awake")
util.AddNetworkString("type05_end")

-- Everything that belongs to one round lives in MODE.saved, the round system empties it before Intermission.
local function State()
	return MODE.saved
end

local function Playing(ply)
	return ply:Team() ~= TEAM_SPECTATOR
end

local function Survivors()
	local alive = {}

	for _, ply in player.Iterator() do
		if Playing(ply) and ply:Alive() and not MODE.IsPilot(ply) then alive[#alive + 1] = ply end
	end

	return alive
end

local function IsReady(pilot)
	return IsValid(pilot) and pilot:Alive() and Playing(pilot)
end

local function NotifyEveryone(key, delay, ...)
	for _, ply in player.Iterator() do
		if ply:Alive() then ply:Notify(hg.LPhrase(key, ...), delay, key) end
	end
end

function MODE:CanLaunch()
	if not self.Robot.Installed() then return false end

	local count = 0

	for _, ply in player.Iterator() do
		if Playing(ply) then count = count + 1 end
	end

	return count >= self.MinPlayers
end

-- Damage between survivors costs karma as usual. The robot is in the other team, the karma system leaves it alone.
function MODE.GuiltCheck(attacker, victim, add, harm, amt)
	return 1, true
end

--\\ The player in the robot
-- Everybody gets a turn before somebody gets a second one. Bots can't control it, they only do if nobody else is there.
local function ChoosePilot(players)
	local pool, fewest = {}

	for _, ply in ipairs(players) do
		local turns = (ply.type05_turns or 0) + (ply:IsBot() and 1000 or 0)

		if not fewest or turns < fewest then pool, fewest = {}, turns end
		if turns == fewest then pool[#pool + 1] = ply end
	end

	return pool[math.random(#pool)]
end

-- Keeps the player still, unseen and unharmed until the robot wakes up.
local function Hold(ply)
	ply:SetNWBool("type05_pilot", true)
	ply:SetupTeam(TEAM_ROBOT) -- also moves them away from the others
	ply:Freeze(true)
	ply:SetMoveType(MOVETYPE_NONE)
	ply:SetNoDraw(true)
	ply:SetNotSolid(true)
	if ply.organism then ply.organism.godmode = true end

	zb.GiveRole(ply, "Type 05", Color(206, 26, 20))
end

local function Release(ply)
	ply:Freeze(false)
	ply:SetNoDraw(false)
	ply:SetNotSolid(false)
	if ply:Alive() then ply:SetMoveType(MOVETYPE_WALK) end
	if ply.organism then ply.organism.godmode = nil end
end

local function SetPilot(state, ply)
	state.pilot = ply
	if not ply then return end

	ply.type05_turns = (ply.type05_turns or 0) + 1
	Hold(ply)
end

-- The player left, died or went to spectate before the robot woke up.
local function ReplacePilot(state)
	local old = state.pilot

	if IsValid(old) then
		Release(old)
		old:SetNWBool("type05_pilot", false)
	end

	-- Not the last one, somebody has to run away.
	local alive = Survivors()
	SetPilot(state, #alive > 1 and ChoosePilot(alive) or nil)

	if state.pilot then
		state.pilot:StripWeapons()
	else
		state.failed = true
	end
end

-- Also puts the pilot back in, the addon lets them climb out and there is nothing to do outside.
local function KeepAboard(state)
	local pilot, robot = state.pilot, MODE.Robot
	if robot.Aboard(pilot) then return end

	if not robot.Board(pilot) then
		state.tries = (state.tries or 0) + 1
		state.failed = state.tries >= 5
		return
	end

	state.tries = 0
	if state.announced then return end

	state.announced = true

	net.Start("type05_awake")
	net.Broadcast()

	NotifyEveryone("type05.awake", 5)
end

local function StartHunt(state)
	state.hunting = true
	Release(state.pilot)
	KeepAboard(state)
end
--//

--\\ Round flow
function MODE:Intermission()
	game.CleanUpMap()

	local state = State()
	local players = {}

	SetGlobalFloat("type05_hunt_at", 0)

	for _, ply in player.Iterator() do
		ply:SetNWBool("type05_pilot", false)

		if Playing(ply) then players[#players + 1] = ply end
	end

	local pilot = ChoosePilot(players)

	for _, ply in ipairs(players) do
		ApplyAppearance(ply)

		if ply ~= pilot then
			ply:SetupTeam(TEAM_SURVIVORS)
			zb.GiveRole(ply, "Survivor", Color(200, 196, 184))
		end
	end

	-- Last, so the place is chosen away from everybody else.
	SetPilot(state, pilot)

	net.Start("type05_start")
	net.Broadcast()
end

function MODE:CanSpawn()
end

function MODE:GiveEquipment()
end

function MODE:RoundStart()
	local state = State()

	if not self.Robot.Installed() then -- an admin forced the mode without the addon
		state.failed = true
		return
	end

	for _, ply in ipairs(Survivors()) do
		ply:SetSuppressPickupNotices(true)
		ply.noSound = true

		ply:Give("weapon_hands_sh")
		ply:Give("weapon_bandage_sh")
		ply:SelectWeapon("weapon_hands_sh")

		local inv = ply:GetNetVar("Inventory")
		inv["Weapons"]["hg_flashlight"] = true
		ply:SetNetVar("Inventory", inv)

		ply:SetSuppressPickupNotices(false)

		timer.Simple(0.1, function()
			if IsValid(ply) then ply.noSound = false end
		end)
	end

	state.huntAt = CurTime() + self.PrepareTime
	state.endAt = state.huntAt + self.HuntTime

	SetGlobalFloat("type05_hunt_at", state.huntAt)
	hg.UpdateRoundTime(state.endAt - zb.ROUND_START)
end

function MODE:RoundThink()
	local state = State()
	if not state.huntAt or state.failed then return end

	local now = CurTime()

	if not state.hunting then
		if not IsReady(state.pilot) then ReplacePilot(state) end
		if not state.failed and now >= state.huntAt then StartHunt(state) end

		return
	end

	if IsReady(state.pilot) then
		KeepAboard(state)

		if self.Robot.Aboard(state.pilot) then
			state.woken = state.woken or self.Robot.Wake(state.pilot)

			-- Otherwise the AFK system kills a pilot who plays, it can't see their keys.
			if self.Robot.PressedSomething(state.pilot) then state.pilot.afkTime = 0 end
		end
	end

	if not state.lastMinute and now >= state.endAt - 60 then
		state.lastMinute = true
		NotifyEveryone("type05.last_minute", 5)
	end
end

function MODE:Think()
	local state = State()
	if state.hunting and zb.ROUND_STATE == 1 then self.Robot.Think(state.pilot, Survivors) end
end

function MODE:ShouldRoundEnd()
	local state = State()

	if state.failed or #Survivors() == 0 then return true end
	if state.hunting and not IsReady(state.pilot) then return true end
end

function MODE:EndRound()
	local state = State()
	local pilot = state.pilot
	local alive = Survivors()
	local robotWon = #alive == 0 and not state.failed

	SetGlobalFloat("type05_hunt_at", 0)

	self.Robot.Leave(pilot) -- also without a pilot, somebody who quits leaves the robot behind

	if IsValid(pilot) then
		Release(pilot)
		pilot:SetNWBool("type05_pilot", false)
	end

	local winners = {}

	if not state.failed then winners = robotWon and {pilot} or alive end

	for _, ply in ipairs(winners) do
		if IsValid(ply) then
			ply:GiveExp(math.random(100, 150))
			ply:GiveSkill(math.Rand(0.1, 0.2))
		end
	end

	timer.Simple(2, function()
		net.Start("type05_end")
			net.WriteBool(state.failed == true)
			net.WriteBool(robotWon)
			net.WriteEntity(IsValid(pilot) and pilot or NULL)
			net.WriteUInt(#winners, 8)

			for _, ply in ipairs(winners) do
				net.WriteEntity(IsValid(ply) and ply or NULL)
			end
		net.Broadcast()
	end)
end
--//
