local MODE = MODE

MODE.name = "type05"
MODE.PrintName = "Hunt Protocol"
MODE.Description = "One player controls a Type 05 security robot. Everybody else hides, runs and stays alive until the time is up."

-- Networked, so both realms agree on who sits in the robot.
function MODE.IsPilot(ply)
	return ply:GetNWBool("type05_pilot", false)
end

-- CurTime at which the robot wakes up, 0 before the round starts.
function MODE.GetHuntTime()
	return GetGlobalFloat("type05_hunt_at", 0)
end
