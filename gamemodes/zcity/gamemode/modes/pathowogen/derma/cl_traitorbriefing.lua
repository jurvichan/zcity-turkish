local PANEL = {}

function PANEL:Init()
    if IsValid(zb.FurBriefing) then
        zb.FurBriefing:Remove()
    end

    zb.FurBriefing = self
    self.alpha = 255

    self:SetSize(ScrW(), ScrH())

    self.dialogue = self:Add("ZB_DialogueTraitor")
    self.dialogue:SetPos(ScrW() / 2 - self.dialogue:GetWide() / 2, ScrH() / 2 - self.dialogue:GetTall() / 2)

    self.dialogue:SetText(hg.LPhrase("ui-modes.traitor_briefing"), 2)
	timer.Simple(15, function()
		if !IsValid(self) then return end
		self.dialogue:SetText(hg.LPhrase("ui-modes.traitor_over"))

		self:SetKeyboardInputEnabled(false)

		self:CreateAnimation(1, {
			index = 1,
			target = {
				alpha = 0
			},
			easing = "linear",
			bIgnoreConfig = true,
		})

		self.dialogue:CreateAnimation(1, {
			index = 1,
			target = {
				x = ScrW() * 0.07,
				y = ScrH() * 0.07
			},
			easing = "outQuint",
			bIgnoreConfig = true,
			Think = function()
				self.dialogue:SetPos(self.dialogue.x, self.dialogue.y)
			end
		})

		timer.Simple(3, function()
			if !IsValid(self) then return end
			self.dialogue:Close()
			timer.Simple(1, function()
				if !IsValid(self) then return end
				self:Remove()
			end)
		end)
	end)

    self:RequestFocus()
    self:MakePopup()

    self:SetKeyboardInputEnabled(true)
    self:SetMouseInputEnabled(false)

    sound.PlayFile("sound/zbattle/briefing_traitor.ogg", "", function() end)
end

function PANEL:Paint(w, h)
    self.started = self.started or CurTime()
    zb.StartScreen.Briefing("pathowogen", CurTime() - self.started, self.alpha / 255)

	-- RunConsoleCommand("soundfade", "100", "999")
end

vgui.Register("ZB_FurTraitorBriefing", PANEL, "EditablePanel")