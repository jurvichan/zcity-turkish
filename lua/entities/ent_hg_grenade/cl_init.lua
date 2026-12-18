include("shared.lua")

function ENT:Draw()
	self:DrawModel()
end

function ENT:Initialize()
	self.HudHintMarkup = markup.Parse("<font=ZCity_Tiny>" .. hg.L("entities.grenade") .. "\n<colour=200,0,0>" .. hg.L("entities.grenade_run") .. "</colour></font>",450)
end