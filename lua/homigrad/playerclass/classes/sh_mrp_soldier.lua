-- Military RP soldier: the class every player with an active character has in the persistent world.
-- Logic lives in lua/homigrad/milrp/soldier/ (sv_soldier.lua, cl_soldier.lua); this file only connects the class
-- events to it. Contract: docs/milrp/contracts/soldier.md.
local CLASS = player.RegClass("mrp_soldier")

-- Persistent world only: the class survives death (playerclass/sv_tier_0.lua), the character stays the same.
CLASS.KeepOnDeath = true

local function Soldier()
	return hg and hg.MRP and hg.MRP.Soldier
end

function CLASS.On(self, data)
	local S = Soldier()
	if not S then return end

	if SERVER then
		if S.OnClassOn then S.OnClassOn(self) end
	elseif S.SetClientUniform then
		S.SetClientUniform(self, istable(data) and data.uniform or nil)
	end
end

function CLASS.Off(self)
	local S = Soldier()
	if not S then return end

	if SERVER then
		if S.OnClassOff then S.OnClassOff(self) end
	elseif S.SetClientUniform then
		S.SetClientUniform(self, nil)
	end
end
