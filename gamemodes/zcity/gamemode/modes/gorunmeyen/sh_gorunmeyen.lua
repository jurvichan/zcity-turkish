local MODE = MODE

MODE.name = "gorunmeyen"
MODE.PrintName = "Unseen"
MODE.Description = "One player is almost invisible and only has a knife. He hunts an armed squad."

local MODEL = "models/player/charple.mdl"

function MODE.IsUnseen(ply)
	return ply:GetNWBool("gorunmeyen", false)
end

-- Everybody of the squad who is still alive.
function MODE.GetSquad()
	local squad = {}

	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR and ply:Alive() and not MODE.IsUnseen(ply) then squad[#squad + 1] = ply end
	end

	return squad
end

function MODE:HG_MovementCalc_2(mul, ply)
	if MODE.IsUnseen(ply) then mul[1] = mul[1] * 1.15 end
end

local CLASS = player.RegClass("gorunmeyen")

-- He makes no sound on his own.
CLASS.CanUseDefaultPhrase = false
CLASS.CanEmitRNDSound = false
CLASS.CanUseGestures = false

-- No stumbling after a landing, he leaps at his victims.
function CLASS.FallDmgFunc()
end

function CLASS.On(self)
	if CLIENT then return end

	ApplyAppearance(self, nil, nil, nil, true)
	self:SetNetVar("Accessories", "")
	self:SetNWString("PlayerName", "") -- nobody reads his name when they aim at him

	if not file.Exists(MODEL, "GAME") then return end

	self:SetModel(MODEL)
	self:SetSubMaterial()
	self:SetPlayerColor(Vector(1, 1, 1))
end
