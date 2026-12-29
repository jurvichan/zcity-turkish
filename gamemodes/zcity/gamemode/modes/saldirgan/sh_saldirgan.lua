local MODE = MODE

MODE.name = "saldirgan"
MODE.PrintName = "Active Shooter"
MODE.Description = "One player is armed head to toe, everybody else is unarmed. Survive four minutes until SWAT arrives."

-- Seconds
MODE.HeadStart = 15 -- to hide before the shooter can move
MODE.SurviveTime = 240 -- until SWAT arrives
MODE.SwatTime = 180 -- how long SWAT has to stop the shooter

MODE.ROLE_NONE = 0
MODE.ROLE_CIVILIAN = 1
MODE.ROLE_SHOOTER = 2
MODE.ROLE_SWAT = 3

MODE.OUTCOME_CANCELLED = 0 -- there was nobody to play with
MODE.OUTCOME_STOPPED = 1 -- the shooter is dead, handcuffed or can't fight any more
MODE.OUTCOME_LEFT = 2 -- the shooter left the game
MODE.OUTCOME_KILLED_ALL = 3
MODE.OUTCOME_SURVIVED = 4 -- SWAT ran out of time, but somebody is still alive
MODE.OUTCOME_ESCAPED = 5 -- SWAT ran out of time and all the others are dead

MODE.Headings = {
	[MODE.OUTCOME_CANCELLED] = "saldirgan.end_cancelled",
	[MODE.OUTCOME_STOPPED] = "saldirgan.end_stopped",
	[MODE.OUTCOME_LEFT] = "saldirgan.end_left",
	[MODE.OUTCOME_KILLED_ALL] = "saldirgan.end_killed_all",
	[MODE.OUTCOME_SURVIVED] = "saldirgan.end_survived",
	[MODE.OUTCOME_ESCAPED] = "saldirgan.end_escaped",
}

function MODE.GetRole(ply)
	return ply:GetNWInt("saldirgan_role", MODE.ROLE_NONE)
end

-- The others get some time to hide. The shooter can look around and pick a weapon, but not move or shoot.
function MODE.IsHeldBack(ply)
	return MODE.GetRole(ply) == MODE.ROLE_SHOOTER and CurTime() < GetGlobalFloat("saldirgan_release", 0)
end

local held = {IN_ATTACK, IN_ATTACK2, IN_JUMP, IN_DUCK, IN_USE, IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT}

-- Runs in both realms, otherwise the shooter's own game would predict steps that the server doesn't allow.
function MODE:StartCommand(ply, cmd)
	if not MODE.IsHeldBack(ply) then return end

	cmd:ClearMovement()

	for _, key in ipairs(held) do
		cmd:RemoveKey(key)
	end
end
