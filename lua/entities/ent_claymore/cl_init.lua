include("shared.lua")
function ENT:Initialize()
	self.HudHintMarkup = markup.Parse("<font=ZCity_Tiny>" .. hg.L("entities.claymore") .. "\n<colour=150,150,150>" .. hg.L("entities.claymore_enable") .. "</colour></font>",450)
end

function ENT:Draw()
	self:DrawModel()
end