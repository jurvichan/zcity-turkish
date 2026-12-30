-- The only server file that touches the Workshop addon "ROUTINE Type 05 | A.S.N. & Player Control" (3826521085).
-- The robot, its controls, HUD, sounds and executions all come from there. The addon is all rights reserved but allows
-- calling its functions, so nothing of it may be copied into this repository. Written against its version 2026.12.26.437.
local MODE = MODE

MODE.Robot = {}
local Robot = MODE.Robot

local CLASS = "npc_routine_type05_manual" -- the only chassis a player can control

-- Addon settings during the hunt. They are saved on the server, so the old values come back afterwards.
local SETTINGS = {
	routine_t5_possession = 1,
	routine_t5_possession_admin_only = 0,
	routine_t5_destructible = 0,
	routine_t5_manual_idle_eject = 0, -- the AFK system of the gamemode takes care of that, see RoundThink
	routine_t5_manual_scan_range = 2000, -- the default shows everybody on the map
	routine_t5_pilot_detection_names = 0,
}

local previous = {}

local function ApplySettings()
	for name, value in pairs(SETTINGS) do
		local cvar = GetConVar(name)

		if cvar and cvar:GetFloat() ~= value then
			previous[name] = previous[name] or cvar:GetFloat()
			cvar:SetFloat(value)
		end
	end
end

local function RestoreSettings()
	for name, value in pairs(previous) do
		local cvar = GetConVar(name)
		if cvar then cvar:SetFloat(value) end
	end

	previous = {}
end

-- Map change in the middle of a hunt
function MODE:ShutDown()
	RestoreSettings()
end

function Robot.Installed()
	return ROUTINE_T5 ~= nil and ROUTINE_T5.Possession ~= nil and scripted_ents.GetStored(CLASS) ~= nil
end

--\\ In and out
local hullMins, hullMaxs = Vector(-18, -18, 2), Vector(18, 18, 90)

-- The robot is taller than a player. Looks for room around the player, returns where they stand if there is none.
local function FindRoom(ply)
	local from = ply:GetPos()

	for _, distance in ipairs({0, 40, 80, 120}) do
		for yaw = 0, distance == 0 and 0 or 315, 45 do
			local pos = from + Angle(0, yaw, 0):Forward() * distance
			local hull = util.TraceHull({start = pos, endpos = pos, mins = hullMins, maxs = hullMaxs, mask = MASK_PLAYERSOLID, filter = ply})
			local way = util.TraceLine({start = from + Vector(0, 0, 40), endpos = pos + Vector(0, 0, 40), mask = MASK_PLAYERSOLID, filter = ply})
			local floor = util.TraceLine({start = pos + Vector(0, 0, 10), endpos = pos - Vector(0, 0, 30), mask = MASK_PLAYERSOLID, filter = ply})

			if not hull.StartSolid and not hull.Hit and not way.Hit and floor.Hit then return pos end
		end
	end

	return from
end

local function Create(ply)
	-- Without this anybody can ask the console how far away the robot is.
	concommand.Remove("routine_t5_status")
	ApplySettings()

	local robot = ents.Create(CLASS)
	if not IsValid(robot) then return end

	robot:SetPos(FindRoom(ply))
	robot:SetAngles(Angle(0, ply:EyeAngles().y, 0))
	robot:SetCreator(ply) -- has to come before Spawn, only the owner may enter
	robot:Spawn()
	robot:Activate()

	return robot
end

-- Puts the player into the robot, a new one where they stand if there is none yet. Returns false if that did not work.
function Robot.Board(ply)
	if not Robot.Installed() then return false end

	local state = MODE.saved
	if not IsValid(state.robot) then state.robot = Create(ply) end

	local robot, seats = state.robot, ROUTINE_T5.Possession
	if not IsValid(robot) or not seats:Enter(ply, robot) then return false end

	seats:TakeView(ply) -- the camera of the gamemode steps aside as soon as the view is not the player's own
	ply:SetNoDraw(true) -- the addon hides the body only, clothes are drawn separately here

	return true
end

function Robot.Aboard(ply)
	return IsValid(MODE.saved.robot) and ROUTINE_T5.Possession:IsPiloting(ply, MODE.saved.robot) == true
end

-- Takes the player out and removes the robot. ply can be nil or gone already.
function Robot.Leave(ply)
	local robot = MODE.saved.robot

	for _, held in player.Iterator() do
		Robot.SetHeld(held, NULL)
	end

	RestoreSettings()

	if not IsValid(robot) then return end

	-- In this order, a robot that goes first moves its pilot into another one.
	if IsValid(ply) and Robot.Aboard(ply) then ROUTINE_T5.Possession:Exit(ply, "zcity") end
	robot:Remove()
end
--//

--\\ While the robot walks around
-- The robot starts asleep and gets up at the first key. This does it for the pilot, returns true once it is up.
function Robot.Wake(ply)
	local robot = MODE.saved.robot
	if not IsValid(robot) or robot.NeedsRepair then return false end

	return robot:GetASNActive() or ROUTINE_T5.Possession:Activate(ply, robot) == true
end

-- The addon takes the keys of the pilot away, so the gamemode sees somebody who never presses anything.
function Robot.PressedSomething(ply)
	local state = MODE.saved
	local seat = (ROUTINE_T5.Possession.pilots or {})[ply]
	local last = seat and seat.lastActivity
	if not last then return true end

	local changed = last ~= state.lastInput
	state.lastInput = last

	return changed
end

-- Somebody in the hands of the robot. The camera of the gamemode only lets the one of the addon through while
-- the view entity is not the player.
function Robot.SetHeld(ply, captor)
	local held = IsValid(captor) and ply:Alive()
	if held == (ply.type05_held or false) then return end

	ply.type05_held = held
	ply:SetViewEntity(held and captor or ply)
end

-- For the addon somebody who lies on the ground is no target, they would be safe there. So a click kills them here.
local REACH = 90

local function FindFallen(pilot, robot, survivors)
	local aim = pilot:EyeAngles():Forward()
	aim.z = 0
	aim:Normalize()

	local from, best, nearest = robot:GetPos(), nil, REACH

	for _, ply in ipairs(survivors) do
		local ragdoll = ply.FakeRagdoll

		if IsValid(ragdoll) then
			local offset = ragdoll:GetPos() - from
			local distance = offset:Length()
			offset.z = 0
			offset:Normalize()

			if distance < nearest and (distance < 45 or aim:Dot(offset) > 0.3) then
				local wall = util.TraceLine({
					start = robot:WorldSpaceCenter(),
					endpos = ragdoll:WorldSpaceCenter(),
					mask = MASK_SOLID,
					filter = {robot, pilot, ply, ragdoll},
				})

				if not wall.Hit then best, nearest = ply, distance end
			end
		end
	end

	return best
end

local function Finish(pilot, robot, victim)
	local ragdoll = victim.FakeRagdoll
	ragdoll:EmitSound("physics/body/body_medium_break" .. math.random(2, 4) .. ".wav", 75)

	-- With the pilot as attacker, so the kill counts for them.
	local dmg = DamageInfo()
	dmg:SetDamage(10000)
	dmg:SetDamageType(DMG_GENERIC)
	dmg:SetAttacker(pilot)
	dmg:SetInflictor(robot)
	dmg:SetDamagePosition(ragdoll:WorldSpaceCenter())
	victim:TakeDamageInfo(dmg)

	if IsValid(victim) and victim:Alive() then victim:Kill() end
end

local function IsOff(robot)
	return robot.NeedsRepair or robot.Destroyed or not robot:GetASNActive()
end

-- Every tick during the hunt. getSurvivors returns the ones who can be killed.
function Robot.Think(pilot, getSurvivors)
	for _, ply in player.Iterator() do
		if ply ~= pilot then Robot.SetHeld(ply, ply:GetNW2Entity("RoutineT5Captor")) end
	end

	local state = MODE.saved
	local robot = state.robot
	if not IsValid(pilot) or not Robot.Aboard(pilot) then return end

	local input = robot.ControlInput
	local pressed = input ~= nil and bit.band(input.buttons or 0, IN_ATTACK) ~= 0
	local clicked = pressed and not state.attackHeld

	state.attackHeld = pressed

	if not clicked or (state.nextFinish or 0) > CurTime() then return end
	if IsOff(robot) or ROUTINE_T5.Possession:Grabbing(robot) then return end

	local victim = FindFallen(pilot, robot, getSurvivors())
	if not victim then return end

	state.nextFinish = CurTime() + 1.5
	Finish(pilot, robot, victim)
end
--//
