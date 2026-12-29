local MODE = MODE

MODE.name = "salgin"
MODE.PrintName = "Outbreak"
MODE.Description = "One player is secretly sick. Everybody who dies rises as a zombie and joins the infected."

-- Seconds until the sick player turns by himself. He can do it earlier in the Q menu.
MODE.Incubation = 75

-- Only of somebody who has already turned. Who carries the disease is never sent to the others.
function MODE.IsInfected(ply)
	return ply:GetNWBool("salgin_infected", false)
end

-- Everybody who still looks healthy, the sick player too.
function MODE.GetHumans()
	local humans = {}

	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR and ply:Alive() and not MODE.IsInfected(ply) then humans[#humans + 1] = ply end
	end

	return humans
end
