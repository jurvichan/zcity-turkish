local MODE = MODE

MODE.name = "patates"
MODE.PrintName = "Hot Potato"
MODE.Description = "Touch somebody to pass the potato before it blows up. Last one standing wins."

MODE.HolderSpeed = 1.12

-- Networked, so both realms agree on who is holding a potato.
function MODE.HasPotato(ply)
	return ply:GetNWBool("patates_holder", false)
end

-- The holder is a bit faster than everybody else, otherwise running away would always work.
function MODE:HG_MovementCalc_2(mul, ply, cmd, mv)
	if zb.ROUND_STATE == 1 and MODE.HasPotato(ply) then
		mul[1] = mul[1] * MODE.HolderSpeed
	end
end
