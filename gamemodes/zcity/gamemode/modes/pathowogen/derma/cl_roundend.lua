local PANEL = {}

local sw, sh = ScrW(), ScrH()

zb.PathowogenEnd = zb.PathowogenEnd

surface.CreateFont("ZB_UWUEnd1", {
    font = "Ari-W9500",
    size = ScreenScale(10),
    extended = true,
    weight = 400,
    antialias = false
})

surface.CreateFont("ZB_UWUEnd2", {
    font = "Bahnschrift",
    size = ScreenScale(10),
    extended = true,
    weight = 400,
    antialias = true
})

surface.CreateFont("ZB_UWUEnd3", {
    font = "Ari-W9500",
    size = ScreenScale(20),
    extended = true,
    weight = 400,
    antialias = false
})

surface.CreateFont("ZB_UWUEnd4", {
    font = "Bahnschrift",
    size = ScreenScale(50),
    extended = true,
    weight = 400,
    antialias = false,
	scanlines = 2,
})

surface.CreateFont("ZB_UWUEndCompact", {
    font = "Bahnschrift",
    size = ScreenScale(30),
    extended = true,
    weight = 400,
    antialias = false,
    scanlines = 2,
})

function PANEL:Init()
	if IsValid(zb.PathowogenEnd) then
		zb.PathowogenEnd:Remove()
	end

	zb.PathowogenEnd = self

	self:SetPos(sw * 0.01, sh * 0.07)
	self:SetSize(sw * 0.3, sh * 0.9)

	-- local data = {}
	-- local ply = Entity(1)

	-- data[ply] = {}

	-- data[ply].og = {
	-- 	name = "Pluvtown Citizen",
	-- 	role = "survivor"
	-- }

	-- data[ply].now = {}
	-- data[ply].now.name = "Pluvtown Citizen"
	-- data[ply].now.alive = false
	-- data[ply].now.escaped = false
	-- data[ply].now.role = "furry"

	-- self.data = data

	self.appearAlpha = 255
	self.appearProgress = 0

	self:CreateAnimation(1, {
		index = 1,
		target = {
			appearAlpha = 0,
			appearProgress = 1
		},
		easing = "linear",
		bIgnoreConfig = true,
		Think = function()
			-- self:SetSize(sw * 0.22 * self.appearProgress, sh * 0.12)
			-- self:SetAlpha(255 * self.appearProgress)
		end,
		OnComplete = function()
		end
	})

	surface.PlaySound("zbattle/dialogue/radio_talk.ogg")

	timer.Simple(10, function()
		if IsValid(self) then
			self:Close()
		end
	end)
end


local shadow = Color(0, 0, 0, 50)
local shadow2 = Color(0, 0, 0, 255)
local deadshadow = Color(0, 0, 0, 200)

local survivor = Color(168, 40, 40)
local traitor = Color(106, 29, 91)
local furry = Color(48, 134, 174)
local escapee = Color(237, 192, 80)

local red = Color(255, 0, 0)
local inner, outer = ColorAlpha(red, 235), ColorAlpha(red, 10)

local winText = {
	[0] = "ui-modes.path_win_0",
	[1] = "ui-modes.path_win_1",
	[2] = "ui-modes.path_win_2",
	[3] = "ui-modes.path_win_3"
}

local winColor = {
	[0] = color_white,
	[1] = furry,
	[2] = survivor,
	[3] = traitor
}

function PANEL:RefreshResult()
	self.result = hg.L(winText[self.winner])
	surface.SetFont("ZB_UWUEnd4")
	self.resultFont = "ZB_UWUEnd4"
	if surface.GetTextSize(self.result) > ScrW() * 0.56 then
		surface.SetFont("ZB_UWUEndCompact")
		self.resultFont = surface.GetTextSize(self.result) <= ScrW() * 0.56 and "ZB_UWUEndCompact" or "ZB_UWUEnd2"
	end
end

function PANEL:SetData(winner, data)
	self.winner = winner
	self.data = {}
	local width = self:GetWide() * 0.4 - ScreenScale(3)
	for _, v in SortedPairsByMemberValue(data, "role", false) do
		self.data[#self.data + 1] = {
			role = v.role, now = v.now,
			beforeName = zb.ModeUI.Fit(v.name or "", "ZB_UWUEnd2", width), afterName = zb.ModeUI.Fit(v.now.name or "", "ZB_UWUEnd2", width)
		}
	end
	self.winColor = winColor[winner] or color_white
	self.inner, self.outer = ColorAlpha(self.winColor, 235), ColorAlpha(self.winColor, 10)
	self:RefreshResult()
	hook.Add("HG_LanguageChanged", self, self.RefreshResult)
end

function PANEL:Paint(w, h)
	if !self.data then return end

	surface.SetDrawColor(41, 17, 17, 200)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(255, 0, 0)
	surface.DrawOutlinedRect(0, 0, w, h, 4)

	DisableClipping(true)
		draw.SimpleText(hg.L("ui-modes.status_report"), "ZB_UWUEnd2", w / 2 + 1, 0 - ScreenScale(10) + 1, shadow2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.GlowingText(hg.L("ui-modes.status_report"), "ZB_UWUEnd2", w / 2, 0 - ScreenScale(10), red, inner, outer, TEXT_ALIGN_CENTER)
	DisableClipping(false)

	local count = 0
	local barsizeX, barsizeY = w * 0.4, h * 0.04

	for _, v in ipairs(self.data) do
		local y = count * h * 0.04

		local offsetX, offsetY = ScreenScale(3), ScreenScale(3)
		surface.SetDrawColor(0, 0, 0, count % 2 == 0 and 150 or 100)
		surface.DrawRect(offsetX, y + offsetY, w - offsetX * 2, barsizeY)

		// og

		local color

		if v.role == "survivor" then
			color = survivor
		elseif v.role == "furry" then
			color = furry
		elseif v.role == "traitor" then
			color = traitor
		end

		surface.SetDrawColor(color)
		surface.DrawRect(0 + offsetX, y + offsetY, barsizeX, barsizeY)

		surface.SetDrawColor(shadow)
		surface.DrawRect(0 + offsetX, y + offsetY + barsizeY / 2, barsizeX, barsizeY / 2)

		draw.SimpleText("->", "ZB_UWUEnd1", w / 2, barsizeY / 2.5 + y + offsetY, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		draw.SimpleText(v.beforeName, "ZB_UWUEnd2", barsizeX / 2 + offsetX, barsizeY / 2.5 + y + offsetY, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		// now

		color = nil
		if v.now.role == "survivor" then
			color = survivor
		elseif v.now.role == "furry" then
			color = furry
		elseif v.now.role == "traitor" then
			color = traitor
		end

		if v.now.escaped then
			color = escapee
		end

		offsetX, offsetY = w * 0.6 - ScreenScale(3), ScreenScale(3)

		surface.SetDrawColor(color)
		surface.DrawRect(0 + offsetX, y + offsetY, barsizeX, barsizeY)

		surface.SetDrawColor(shadow)
		surface.DrawRect(0 + offsetX, y + offsetY + barsizeY / 2, barsizeX, barsizeY / 2)

		draw.SimpleText(v.afterName, "ZB_UWUEnd2", barsizeX / 2 + offsetX, barsizeY / 2.5 + y + offsetY, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		if !v.now.alive then
			surface.SetDrawColor(deadshadow)
			surface.DrawRect(0 + offsetX, y + offsetY, barsizeX, barsizeY)
		end

		count = count + 1
	end

	DisableClipping(true)
		surface.SetDrawColor(255, 255, 255, self.appearAlpha * 4)
		surface.DrawRect(0, 0 - ScreenScale(15), w, h + ScreenScale(15))

		draw.SimpleText(self.result, self.resultFont, sw * 0.64 + 5, h * 0.04 + 5, shadow2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.GlowingText(self.result, self.resultFont, sw * 0.64, h * 0.04, self.winColor, self.inner, self.outer, TEXT_ALIGN_CENTER)
	DisableClipping(false)
end

function PANEL:Think()
end

function PANEL:Close()
	if self.bClosing then return end
	self.bClosing = true

	sound.PlayFile("sound/zbattle/dialogue/radio_off.wav", "", function() end)

	self:CreateAnimation(1, {
		index = 2,
		target = {
			appearAlpha = 255,
			appearProgress = 0
		},
		easing = "linear",
		bIgnoreConfig = true,
		Think = function()
			-- self:SetSize(sw * 0.22 * self.appearProgress, sh * 0.12)
			self:SetAlpha(255 * self.appearProgress / 2)
		end,
		OnComplete = function()
			self:Remove()
		end
	})
end

vgui.Register("ZB_PathowogenEnd", PANEL, "EditablePanel")
