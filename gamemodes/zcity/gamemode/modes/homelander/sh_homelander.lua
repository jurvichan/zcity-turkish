local MODE = MODE

MODE.name = "homelander"
MODE.PrintName = "Homelander"
MODE.Description = "One player is Homelander and has ten minutes to find and kill everybody else."

-- Seconds Homelander has to wait at the start while the others hide.
MODE.HeadStart = 20

function MODE.IsHomelander(ply)
	return ply:GetNWBool("homelander", false)
end

-- Everybody who is still alive and has to hide from him.
function MODE.GetSurvivors()
	local survivors = {}

	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR and ply:Alive() and not MODE.IsHomelander(ply) then survivors[#survivors + 1] = ply end
	end

	return survivors
end

-- His looks come from a Workshop model (see zb_homelander_model in sv_homelander.lua), without it he keeps his own.
local CLASS = player.RegClass("homelander")

-- No stumbling after a landing, he flies.
function CLASS.FallDmgFunc()
end

function CLASS.On(self, data)
	if CLIENT then return end

	ApplyAppearance(self, nil, nil, nil, true)

	if not data.model then return end

	self:SetModel(data.model)
	self:SetSubMaterial()
	self:SetNetVar("Accessories", "")
	self:SetPlayerColor(Vector(1, 1, 1))
	self:SetNWString("PlayerName", MODE.PrintName)

	timer.Simple(0, function()
		if IsValid(self) then self:SetBodyGroups("00000000000") end
	end)
end
