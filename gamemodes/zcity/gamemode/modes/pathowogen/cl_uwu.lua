local MODE = MODE

MODE.HellYeahMusic = MODE.HellYeahMusic
MODE.MusicLerp = 0
MODE.MusicTarget = 0

MODE.ExtractionMusic = MODE.ExtractionMusic

MODE.LastHeliCheck = 0

function MODE:Think()
	self.MusicLerp = math.Approach(self.MusicLerp, self.MusicTarget, FrameTime() / 10)

	if self.MusicLerp > 0.01 then
		if !IsValid(self.HellYeahMusic) then
			sound.PlayFile("sound/zbattle/hellyeah.mp3", "noplay noblock", function(audio)
				if IsValid(audio) then
					audio:SetVolume(0)
					audio:EnableLooping(true)
					audio:Play()
					self.HellYeahMusic = audio
				end
			end)
		end

		if IsValid(self.HellYeahMusic) then
			self.HellYeahMusic:SetVolume(self.MusicLerp)
		end
	else
		if IsValid(self.HellYeahMusic) then
			self.HellYeahMusic:Stop()
			self.HellYeahMusic = nil
		end
	end

	if lply:InVehicle() then
		local vehicle = lply.GlideGetVehicle and lply:GlideGetVehicle() or lply:GetVehicle()
		if IsValid(vehicle) and vehicle.HornSound then
			local vel = vehicle:GetVelocity():Length()
			if vel > 500 then
				self.MusicTarget = math.min(1, vel / 1000)
			else
				self.MusicTarget = 0
			end
		end
	else
		self.MusicTarget = 0
	end

	if !self.ExtractionMusic and lply.PlayerClassName != "commanderforces" and lply:Alive() then
		local point = (IsValid(zb.uwucopter) and zb.uwucopter:GetPos()) or zb.ExtractPoint

		if !point then return end
		if self.LastHeliCheck > CurTime() then return end

		if lply:GetPos():DistToSqr(point) < 3000000 then
			if !IsValid(self.ExtractionMusic) then
				sound.PlayFile("sound/zbattle/extracted.ogg", "", function(station)
					if IsValid(station) then
						self.ExtractionMusic = station
					end
				end)
			end
		end

		self.LastHeliCheck = CurTime() + 1
	end
end

function MODE:RoundStart()
	zb.uwucopter = nil
	zb.ExtractPoint = nil
	zb.traitorExtract = nil
end

net.Receive("zb_furbriefing", function()
	vgui.Create("ZB_FurBriefing")
end)

net.Receive("zb_furfurbriefing", function()
	vgui.Create("ZB_FurFurBriefing")
end)

net.Receive("zb_furtraitorbriefing", function()
	vgui.Create("ZB_FurTraitorBriefing")
end)

-- Existing servers send the English line. Preserve unknown/custom messages verbatim.
local radioKeys
local function ReadRadio()
	local line = net.ReadString()
	if not radioKeys then
		radioKeys = {}
		for i = 1, 59 do
			local key = "ui-modes.radio_" .. i
			radioKeys[hg.Lang.LFor("en", key)] = key
		end
	end
	return radioKeys[line] and hg.LPhrase(radioKeys[line]) or line
end

-- Measure the complete message once, before the typewriter starts.
function zb.LayoutPathowogenDialogue(panel, message)
	local fraction = panel.textLength and panel.textLength > 0 and panel.textpos / panel.textLength or 0
	panel.message = message
	panel.textread = utf8.force(tostring(message))
	panel.textLength = utf8.len(panel.textread)
	panel.textpos = math.floor(panel.textLength * fraction)
	panel.currenttext = utf8.sub(panel.textread, 1, panel.textpos)
	panel.text:SetText(panel.currenttext)

	surface.SetFont("ZB_PathowogenDialogue")
	local _, lineHeight = surface.GetTextSize("Ğy")
	local width = panel:GetWide() * 0.7 - ScreenScale(3)
	local lines, line = 1, ""
	for word in panel.textread:gmatch("%S+") do
		local nextLine = line == "" and word or line .. " " .. word
		if surface.GetTextSize(nextLine) > width then
			lines, line = lines + 1, word
		else
			line = nextLine
		end
	end
	panel:SetTall(math.max(ScrH() * 0.12, ScreenScale(12) + lineHeight * lines))
	if IsValid(zb.FurBriefing) and panel:GetParent() == zb.FurBriefing and not panel.bClosing then
		panel:Center()
	end
end

hook.Add("HG_LanguageChanged", "ZB_PathowogenDialogue", function()
	local panel = zb.DialogueWindow
	if IsValid(panel) and panel.message then
		zb.LayoutPathowogenDialogue(panel, panel.message)
	end
end)

net.Receive("zb_commandertransmit", function()
	if IsValid(zb.DialogueWindow) then return end

	local dialogue = vgui.Create("ZB_Dialogue")
	dialogue:SetTextAutoClose(ReadRadio())
end)

net.Receive("zb_contractortransmit", function()
	if IsValid(zb.DialogueWindow) then return end

	local dialogue = vgui.Create("ZB_DialogueTraitor")
	dialogue:SetTextAutoClose(ReadRadio())
end)


net.Receive("zb_extractionheli", function()
	MODE.ExtractionMusic = nil
	zb.uwucopter = net.ReadEntity()
end)

net.Receive("zb_extractionpoint", function()
	zb.ExtractPoint = net.ReadVector()
end)

net.Receive("zb_traitorextractionpoint", function()
	zb.traitorExtract = true
	zb.ExtractPoint = net.ReadVector()
end)

local ExtractionColor = Color(210, 145, 80)
local UpVector = Vector(0, 0, 80)

function MODE:PostDrawTranslucentRenderables(depth, skybox, skybox2)
	if zb.traitorExtract then
		cam.IgnoreZ(true)
	end

	if !zb.ExtractPoint then return end
	local pos = zb.ExtractPoint

	local angle = (pos - LocalPlayer():GetPos()):Angle()

	angle = Angle(0, angle.y, 0)

	angle:RotateAroundAxis( angle:Up(), -90 )
	angle:RotateAroundAxis( angle:Forward(), 90 )

	local scale = (zb.traitorExtract and math.max(LocalPlayer():GetPos():DistToSqr(pos) / 100000000, 0.05)) or 0.05

	cam.Start3D2D( pos + UpVector, angle, scale)
		draw.SimpleText(hg.L("ui-modes.extraction"), "ZB_ScrappersHumongous", 10, 10, color_black, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(hg.L("ui-modes.extraction"), "ZB_ScrappersHumongous", 0, 0, ExtractionColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	cam.End3D2D()

	if zb.traitorExtract then
		cam.IgnoreZ(false)
	end
end

function MODE:HUDPaint()
	if !LocalPlayer():Alive() then return end

	local extraction = LocalPlayer():GetLocalVar("zb_Pathowogen_Extraction")

	if extraction then
		local time = math.ceil(extraction - CurTime())
		if time > 0 then
			draw.SimpleText(hg.L("ui-modes.extract_in", time), "ZB_ScrappersMedium", sw * 0.01 + 2, sh * 0.97 + 2, color_black, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(hg.L("ui-modes.extract_in", time), "ZB_ScrappersMedium", sw * 0.01, sh * 0.97, ExtractionColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end
end

net.Receive("ZB_Pathowogen_RoundEnd", function()
	if IsValid(zb.DialogueWindow) then
		zb.DialogueWindow:Remove()
	end

	local win = net.ReadUInt(3)
	local data = net.ReadTable()

	local panel = vgui.Create("ZB_PathowogenEnd")
	panel:SetData(win, data)
end)
