local MODE = MODE

MODE.name = "funye"
MODE.PrintName = "Detonator"
MODE.Description = "Touch somebody to pass the bomb before it blows up. Last one standing wins."

MODE.HolderSpeed = 1.12

-- Networked, so both realms agree on who is holding a bomb.
function MODE.HasBomb(ply)
	return ply:GetNWBool("funye_holder", false)
end

-- The holder is a bit faster than everybody else, otherwise running away would always work.
function MODE:HG_MovementCalc_2(mul, ply, cmd, mv)
	if zb.ROUND_STATE == 1 and MODE.HasBomb(ply) then
		mul[1] = mul[1] * MODE.HolderSpeed
	end
end
