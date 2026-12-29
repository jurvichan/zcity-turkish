-- The only file that touches the Workshop addon "ROUTINE Type 05 | A.S.N. & Player Control" (3826521085).
-- The robot, its controls, HUD, sounds and executions all come from there.
local MODE = MODE

MODE.Robot = {}
local Robot = MODE.Robot

-- NOT CONNECTED YET. The class of the pilot chassis and the way in and out of it have to be read from the addon's own files.
-- Until then the mode never launches on its own, and a forced round ends right away without a winner.
function Robot.Installed()
	return false
end

-- Puts the player into a robot at the place where they stand. Returns false if that did not work.
function Robot.Board(ply)
	return false
end

function Robot.Aboard(ply)
	return false
end

-- Takes the player out and removes the robot. ply can be nil or gone already.
function Robot.Leave(ply)
end
