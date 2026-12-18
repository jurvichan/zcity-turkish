local MODE = MODE
MODE.name = "criresp"

local bgMat = Material("criresp/backgrnd.png")
local flagMat = Material("criresp/flaguus.png")
local gradientL = Material("vgui/gradient-l")

surface.CreateFont("CRI_Huge", {extended = true, font = "Ethnocentric", size = ScreenScale(30), weight = 500, antialias = true})
surface.CreateFont("CRI_Title", {extended = true, font = "Ethnocentric", size = ScreenScale(20), weight = 500, antialias = true})
surface.CreateFont("CRI_MenuItem", {extended = true, font = "Ethnocentric", size = ScreenScale(16), weight = 500, antialias = true})
surface.CreateFont("CRI_Btn", {extended = true, font = "Ethnocentric", size = ScreenScale(10), weight = 500, antialias = true})
surface.CreateFont("CRI_Med", {extended = true, font = "Ethnocentric", size = ScreenScale(8), weight = 400, antialias = true})
surface.CreateFont("CRI_Small", {extended = true, font = "Ethnocentric", size = ScreenScale(6), weight = 400, antialias = true})
surface.CreateFont("CRI_Tiny", {extended = true, font = "Ethnocentric", size = ScreenScale(4.5), weight = 400, antialias = true})

local criRed = Color(200, 25, 25)
local criRedDark = Color(120, 15, 15)
local criShadow = Color(60, 20, 120, 180)
local criPanel = Color(18, 4, 4, 215)
local criPanelLight = Color(55, 12, 12, 230)
local criWhite = Color(240, 240, 240)
local criDim = Color(190, 150, 150, 200)

local toggleBase, toggleShade = Color(28, 28, 28), Color(0, 0, 0, 30)
local tileSelected, tileIdle = Color(90, 15, 15, 235), Color(20, 5, 5, 205)
local previewColor = Color(8, 2, 2, 190)
local cleanColor, sloppyColor, disasterColor = Color(90, 200, 90), Color(230, 190, 60), Color(235, 120, 45)
local pulse = Color(0, 25, 0)
local fadeColor = Color(255, 255, 255)
local function Faded(c, alpha)
	fadeColor.r, fadeColor.g, fadeColor.b, fadeColor.a = c.r, c.g, c.b, alpha
	return fadeColor
end

local function FitFont(text, width, font, fallback)
	surface.SetFont(font)
	return surface.GetTextSize(text) <= width and font or fallback
end

local sndClick, sndHover = "shitty/tap_depress.wav", "shitty/tap-resonant.wav"

--;; если кому то в заебень ждать пока кто то включит режим чтоб вы могли все настроить
local cv_music = CreateClientConVar("criresp_menumusic", "1", true, false, "Crisis Response menu music", 0, 1)
local cv_musicvol = CreateClientConVar("criresp_menumusic_vol", "60", true, false, "Crisis Response menu music volume", 0, 100)
local cv_loadout = CreateClientConVar("criresp_loadout", "0", true, false, "Crisis Response SWAT primary (0 = random)")
local cv_gear = CreateClientConVar("criresp_gear", "1 2 3 5", true, false, "Crisis Response SWAT equipment")
local cv_groups = CreateClientConVar("criresp_bodygroups", "", true, false, "Crisis Response SWAT bodygroups")


local menuMusic

local function StopMenuMusic()
	if IsValid(menuMusic) then menuMusic:Stop() end
	menuMusic = nil
end

local function PlayMenuMusic()
	StopMenuMusic()
	if not cv_music:GetBool() then return end

	sound.PlayFile("sound/criresps/cri_mainmenu.mp3", "noblock", function(station)
		if not IsValid(station) then return end
		station:EnableLooping(true)
		station:SetVolume(cv_musicvol:GetInt() / 100)
		station:Play()
		menuMusic = station
	end)
end

local function SendCustomization()
	local gear = {}
	for _, s in ipairs(string.Explode(" ", cv_gear:GetString())) do
		local n = tonumber(s)
		if n then table.insert(gear, n) end
	end

	net.Start("criresp_custom")
		net.WriteUInt(math.Clamp(cv_loadout:GetInt(), 0, 255), 8)
		net.WriteString(cv_groups:GetString())
		net.WriteUInt(math.min(#gear, 15), 4)
		for i = 1, math.min(#gear, 15) do
			net.WriteUInt(gear[i], 8)
		end
	net.SendToServer()
end


local iconCache = {}

local function ItemIcon(class, override)
	if iconCache[class] ~= nil then
		return iconCache[class][1], iconCache[class][2]
	end

	local wep = weapons.GetStored(class)
	local ent = scripted_ents.GetStored(class)

	local path, boxed

	if override then
		path, boxed = override, true
	elseif wep and wep.WepSelectIcon2 and not isnumber(wep.WepSelectIcon2) and wep.WepSelectIcon2.GetName then
		path = wep.WepSelectIcon2:GetName() .. ".png"
		boxed = tobool(wep.WepSelectIcon2box)
	elseif wep and isstring(wep.IconOverride) then
		path = wep.IconOverride
		boxed = tobool(wep.WepSelectIcon2box)
	elseif ent and ent.t and isstring(ent.t.IconOverride) then
		path, boxed = ent.t.IconOverride, true
	end

	local mat
	if path then
		mat = Material(path, "smooth mips")
		if mat:IsError() then mat = nil end
	end

	if not mat then
		local p = "vgui/entities/" .. class
		if file.Exists("materials/" .. p .. ".png", "GAME") then
			mat, boxed = Material(p .. ".png", "smooth mips"), true
		elseif file.Exists("materials/" .. p .. ".vmt", "GAME") then
			mat, boxed = Material(p), true
		end
	end

	iconCache[class] = {mat or false, boxed or false}
	return mat or false, boxed or false
end

local function WepModel(class)
	local wep = weapons.Get(class)
	local mdl = wep and wep.WorldModel
	return (mdl and mdl ~= "") and mdl or "models/weapons/w_pistol.mdl"
end


local function BoxButton(parent, text, onClick)
	local b = vgui.Create("DButton", parent)
	b:SetText("")
	b.hover = 0
	b.OnCursorEntered = function() surface.PlaySound(sndHover) end
	b.Paint = function(self, w, h)
		self.hover = Lerp(FrameTime() * 8, self.hover, self:IsHovered() and 1 or 0)
		local hv = self.hover

		surface.SetDrawColor(Lerp(hv, 43, 115), Lerp(hv, 43, 20), Lerp(hv, 43, 20), 215)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(0, 0, 0, 60)
		surface.DrawRect(0, h - 3, w, 3)
		surface.SetDrawColor(criRed)
		surface.DrawRect(0, 0, 4 + hv * 6, h)

		draw.SimpleText(text, "CRI_Btn", 22 + hv * 12, h / 2, criWhite, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
	b.DoClick = function()
		surface.PlaySound(sndClick)
		onClick()
	end
	return b
end

local function SmallButton(parent, text, onClick)
	local b = vgui.Create("DButton", parent)
	b:SetText("")
	b.hover = 0
	b.OnCursorEntered = function() surface.PlaySound(sndHover) end
	b.Paint = function(self, w, h)
		self.hover = Lerp(FrameTime() * 8, self.hover, self:IsHovered() and 1 or 0)
		local hv = self.hover

		surface.SetDrawColor(Lerp(hv, 43, 115), Lerp(hv, 43, 20), Lerp(hv, 43, 20), 215)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(0, 0, 0, 60)
		surface.DrawRect(0, h - 3, w, 3)

		draw.SimpleText(text, "CRI_Small", w / 2, h / 2, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	b.DoClick = function()
		surface.PlaySound(sndClick)
		onClick()
	end
	return b
end

local function CriBar(parent, text)
	local bar = vgui.Create("DPanel", parent)
	bar:Dock(TOP)
	bar:SetTall(ScreenScale(15))
	bar:DockMargin(0, 0, 0, 8)
	bar.Paint = function(self, w, h)
		surface.SetDrawColor(60, 12, 12, 220)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(criRed)
		surface.DrawRect(0, h - 3, w, 3)
		draw.SimpleText(text, "CRI_Small", w / 2, h / 2 - 1, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	return bar
end

local function CriRow(parent, label)
	local row = vgui.Create("DPanel", parent)
	row:Dock(TOP)
	row:SetTall(ScreenScale(22))
	row:DockMargin(0, 0, 0, 8)
	row.Paint = function(self, w, h)
		surface.SetDrawColor(43, 43, 43, 180)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(47, 47, 47, 160)
		surface.DrawRect(0, h - 3, w, 3)
		if self.labelWidth ~= w then
			self.labelWidth = w
			local available = w - (self.controlsWidth or 0) - ScreenScale(8)
			self.labelFont = FitFont(label, available, "CRI_Small", "CRI_Tiny")
			self.caption = zb.ModeUI.Fit(label, self.labelFont, available)
		end
		draw.SimpleText(self.caption, self.labelFont, ScreenScale(4), h / 2, criWhite, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
	return row
end


local function CriToggle(parent, getState, onClick)
	local toggle = vgui.Create("DButton", parent)
	toggle:SetText("")
	toggle:SetWide(ScreenScale(20))
	parent.controlsWidth = ScreenScale(24)
	toggle:Dock(RIGHT)
	toggle:DockMargin(0, ScreenScale(5), ScreenScale(3), ScreenScale(5))
	local bgColor = Color(0, 0, 0)
	local anim = getState() and 1 or 0
	toggle.Paint = function(self, w, h)
		anim = Lerp(FrameTime() * 8, anim, getState() and 1 or 0)

		bgColor.r = Lerp(anim, 180, 80)
		bgColor.g = Lerp(anim, 30, 120)
		bgColor.b = Lerp(anim, 30, 50)

		draw.RoundedBox(0, 0, 0, w, h, toggleBase)
		draw.RoundedBox(0, 2, 2, w - 4, h - 4, toggleShade)

		local slsize = math.max(2, h - ScreenScale(3))
		local pad = (h - slsize) / 2
		local slPos = Lerp(anim, pad, w - slsize - pad)
		draw.RoundedBox(0, slPos, pad, slsize, slsize, bgColor)
		surface.SetDrawColor(0, 0, 0, Lerp(anim, 150, 40))
		surface.DrawRect(slPos, slsize + pad - 2, slsize, 2)
	end
	toggle.OnCursorEntered = function() surface.PlaySound(sndHover) end
	toggle.DoClick = function()
		surface.PlaySound(sndClick)
		onClick()
	end
	return toggle
end

local function CriArrows(row, getMax, getVal, setVal, getLabel)
	row.controlsWidth = ScreenScale(80) + 25
	local function arrow(txt, dir)
		local b = vgui.Create("DButton", row)
		b:SetText("")
		b:SetWide(ScreenScale(14))
		b:Dock(RIGHT)
		b:DockMargin(3, 6, txt == ">" and 10 or 3, 6)
		b.Paint = function(self, w, h)
			surface.SetDrawColor(self:IsHovered() and 90 or 15, self:IsHovered() and 20 or 2, self:IsHovered() and 20 or 2, 245)
			surface.DrawRect(0, 0, w, h)
			draw.SimpleText(txt, "CRI_Small", w / 2, h / 2, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		b.OnCursorEntered = function() surface.PlaySound(sndHover) end
		b.DoClick = function()
			surface.PlaySound(sndClick)
			setVal((getVal() + dir + getMax()) % getMax())
		end
		return b
	end

	arrow(">", 1)

	local val = vgui.Create("DPanel", row)
	val:SetWide(ScreenScale(52))
	val:Dock(RIGHT)
	val:DockMargin(3, 6, 0, 6)
	val.Paint = function(self, w, h)
		surface.SetDrawColor(15, 2, 2, 245)
		surface.DrawRect(0, 0, w, h)
		draw.SimpleText(getLabel(), "CRI_Small", w / 2, h / 2, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	arrow("<", -1)
end

local function FitLabel(label, maxw)
	surface.SetFont("CRI_Small")
	if surface.GetTextSize(label) <= maxw then
		return {{label, "CRI_Small"}}
	end

	local words = string.Explode(" ", label)
	if #words >= 2 then
		local best, bestw
		for i = 1, #words - 1 do
			local l1 = table.concat(words, " ", 1, i)
			local l2 = table.concat(words, " ", i + 1)
			local m = math.max(surface.GetTextSize(l1), (surface.GetTextSize(l2)))
			if not bestw or m < bestw then
				bestw, best = m, {l1, l2}
			end
		end

		local font = bestw <= maxw and "CRI_Small" or "CRI_Tiny"
		return {{zb.ModeUI.Fit(best[1], font, maxw), font}, {zb.ModeUI.Fit(best[2], font, maxw), font}}
	end

	return {{zb.ModeUI.Fit(label, "CRI_Tiny", maxw), "CRI_Tiny"}}
end

local itemLabels = {
	["M4A1 Suppressed"] = "ui-modes.cri_m4a1_suppressed",
	["Medkit"] = "ui-modes.cri_medkit",
	["Tourniquet"] = "ui-modes.cri_tourniquet",
	["Walkie Talkie"] = "ui-modes.cri_walkie_talkie",
	["Knife"] = "ui-modes.cri_knife",
	["Flashbang"] = "ui-modes.cri_flashbang",
	["Bloodbag"] = "ui-modes.cri_bloodbag",
	["Ballistic Shield"] = "ui-modes.cri_ballistic_shield",
	["Big Bandage"] = "ui-modes.cri_big_bandage",
	["Grappling Hook"] = "ui-modes.cri_grappling_hook",
	["Door jam"] = "ui-modes.cri_door_jam",
}

local function Tile(parent, class, iconOverride, label, isSel, onClick)
	if itemLabels[label] then label = hg.L(itemLabels[label]) end
	local t = vgui.Create("DButton", parent)
	t:SetText("")
	t.hover = 0

	local labelH = ScreenScale(13)
	t:SetTooltip(label)

	local mat, boxed
	if class then mat, boxed = ItemIcon(class, iconOverride) end

	if class and not mat then
		local ico = vgui.Create("SpawnIcon", t)
		ico:SetMouseInputEnabled(false)
		ico:SetModel(WepModel(class))
		t.PerformLayout = function(self, w, h)
			ico:SetPos(4, 4)
			ico:SetSize(w - 8, h - labelH - 6)
		end
	end

	t.Paint = function(self, w, h)
		self.hover = Lerp(FrameTime() * 8, self.hover, self:IsHovered() and 1 or 0)
		draw.RoundedBox(4, 0, 0, w, h, isSel() and tileSelected or tileIdle)

		if mat then
			surface.SetDrawColor(255, 255, 255)
			surface.SetMaterial(mat)
			local ih = h - labelH - 8

			if boxed then
				local side = math.min(w - 8, ih)
				surface.DrawTexturedRect(w / 2 - side / 2, 4 + (ih - side) / 2, side, side)
			else
				local iw = math.min(w - 8, ih * 1.7)
				local realh = iw / 1.7
				surface.DrawTexturedRect(w / 2 - iw / 2, 4 + (ih - realh) / 2, iw, realh)
			end
		end
	end

	t.PaintOver = function(self, w, h)
		if not class then
			draw.SimpleText("?", "CRI_Title", w / 2, (h - labelH) / 2, criDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end

		surface.SetDrawColor(isSel() and criRed or Faded(color_white, 50 + self.hover * 150))
		surface.DrawOutlinedRect(1, 1, w - 2, h - 2, 2)

		if self.labelWidth ~= w then
			self.labelWidth = w
			self.labelLines = FitLabel(label, w - 6)
		end

		if #self.labelLines == 1 then
			draw.SimpleText(self.labelLines[1][1], self.labelLines[1][2], w / 2, h - labelH / 2 - 2, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		else
			draw.SimpleText(self.labelLines[1][1], self.labelLines[1][2], w / 2, h - labelH + ScreenScale(3) - 2, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			draw.SimpleText(self.labelLines[2][1], self.labelLines[2][2], w / 2, h - ScreenScale(4) - 2, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end

	t.OnCursorEntered = function() surface.PlaySound(sndHover) end
	t.DoClick = function()
		surface.PlaySound(sndClick)
		onClick()
	end
	return t
end


local menuPanel
local readyN, readyT = 0, 0

local function OpenMenu()
	if IsValid(menuPanel) then menuPanel:Remove() end

	local scrw, scrh = ScrW(), ScrH()
	local headerH = scrh * 0.15

	local pnl = vgui.Create("EditablePanel")
	pnl:SetSize(scrw, scrh)
	pnl:MakePopup()
	pnl:SetKeyboardInputEnabled(false)
	pnl.state = "main"
	pnl.px, pnl.py = 0, 0
	pnl:SetAlpha(0)
	pnl:AlphaTo(255, 0.7, 0)
	menuPanel = pnl

	PlayMenuMusic()

	pnl.Paint = function(self, w, h)
		local mx, my = input.GetCursorPos()
		self.px = Lerp(FrameTime() * 3, self.px, ((mx / w) - 0.5) * -22)
		self.py = Lerp(FrameTime() * 3, self.py, ((my / h) - 0.5) * -14)

		surface.SetDrawColor(255, 255, 255)
		surface.SetMaterial(bgMat)
		surface.DrawTexturedRect(-28 + self.px, -28 + self.py, w + 56, h + 56)

		surface.SetDrawColor(0, 0, 0, 110)
		surface.DrawRect(0, 0, w, h)

		surface.SetMaterial(gradientL)
		surface.SetDrawColor(12, 2, 2, 235)
		surface.DrawTexturedRect(0, 0, w * 0.8, h)
		surface.SetDrawColor(140, 10, 10, 55)
		surface.DrawTexturedRect(0, 0, w * 0.45, h)

		surface.SetDrawColor(10, 0, 0, 165)
		surface.DrawRect(0, 0, w, headerH)
		surface.SetDrawColor(criRed)
		surface.DrawRect(0, headerH - 3, w, 3)

		draw.SimpleText(hg.L("ui-modes.cri_title"), "CRI_Huge", w * 0.5 + 4, headerH * 0.5 + 4, criShadow, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText(hg.L("ui-modes.cri_title"), "CRI_Huge", w * 0.5, headerH * 0.5, criRed, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText("Z-CITY", "CRI_Med", w * 0.99, headerH - ScreenScale(8), criRedDark, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		if self.state == "waiting" then
			local wa = math.ease.OutCubic(math.Clamp((CurTime() - (self.waitingAt or 0) - 0.3) / 0.7, 0, 1))
			local yoff = (1 - wa) * h * 0.03

			draw.SimpleText(hg.L("ui-modes.cri_waiting"), "CRI_Title", w / 2, h * 0.42 + yoff, Faded(criWhite, 255 * wa), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			draw.SimpleText(readyN .. " / " .. readyT, "CRI_Huge", w / 2, h * 0.54 + yoff, Faded(criRed, 255 * wa), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

			local left = math.max(0, (zb.ROUND_BEGIN or 0) - CurTime())
			draw.SimpleText(hg.L("ui-modes.cri_start_in", string.FormattedTime(left, "%02i:%02i")), "CRI_Med", w / 2, h * 0.66 + yoff, Faded(criDim, 200 * wa), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end


	local builders = {}
	local current, currentName

	local function Switch(name, refresh)
		if currentName == name and not refresh then return end

		local old = current
		if refresh and IsValid(old) then
			old:Remove()
		elseif IsValid(old) then
			old:AlphaTo(0, 0.2, 0, function() if IsValid(old) then old:Remove() end end)
		end

		currentName = name
		pnl.state = name
		current = nil

		if name == "waiting" then
			pnl.waitingAt = CurTime()
		end

		if not builders[name] then return end

		current = builders[name](refresh)
		if refresh then return end
		current:SetAlpha(0)
		current:AlphaTo(255, 0.25, 0.1)
	end

	local function ScreenBase()
		local scr = vgui.Create("DPanel", pnl)
		scr:SetPos(scrw * 0.03, headerH + scrh * 0.03)
		scr:SetSize(scrw * 0.94, scrh * 0.93 - headerH)
		scr.Paint = nil
		return scr
	end

	local function TopBar(scr, title)
		local top = vgui.Create("DPanel", scr)
		top:Dock(TOP)
		top:SetTall(ScreenScale(16))
		top:DockMargin(0, 0, 0, 10)
		top.Paint = function(self, w, h)
			draw.SimpleText(title, "CRI_Med", w / 2, h / 2, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end

		local back = SmallButton(top, hg.L("ui-modes.cri_back"), function() Switch("main") end)
		back:SetWide(ScreenScale(50))
		back:Dock(LEFT)
		return top
	end


	builders.main = function()
		local scr = vgui.Create("DPanel", pnl)
		scr:SetPos(scrw * 0.06, headerH + scrh * 0.2)
		scr:SetSize(scrw * 0.42, scrh * 0.6)
		scr.Paint = nil

		local btns = {}
		local flyingOut = false

		local firstIntro = not pnl.introPlayed
		pnl.introPlayed = true

		local function StartGame()
			if flyingOut then return end
			flyingOut = true
			pnl.starting = true

			net.Start("criresp_ready")
			net.SendToServer()

			for i, b in ipairs(btns) do
				b.outStart = CurTime() + (#btns - i) * 0.09
			end

			timer.Simple(0.75, function()
				if IsValid(scr) and currentName == "main" then Switch("waiting") end
			end)
		end

		for i, data in ipairs({
			{hg.L("ui-modes.cri_start"), StartGame},
			{hg.L("ui-modes.cri_settings"), function() Switch("settings") end},
			{hg.L("ui-modes.cri_custom"), function() Switch("custom") end},
			{hg.L("ui-modes.cri_how"), function() Switch("howto") end},
		}) do
			local b = vgui.Create("DButton", scr)
			b:SetText("")
			b:Dock(TOP)
			b:SetTall(scrh * 0.08)
			b:DockMargin(0, 0, 0, scrh * 0.015)
			b.hover = 0
			local font = FitFont(data[1], scr:GetWide() - ScreenScale(22), "CRI_MenuItem", "CRI_Btn")
			local col = Color(225, 225, 225)
			b.introStart = firstIntro and (CurTime() + 0.3 + i * 0.12) or 0
			b.OnCursorEntered = function()
				if flyingOut then return end
				surface.PlaySound(sndHover)
			end
			b.Paint = function(self, w, h)
				self.hover = Lerp(FrameTime() * 8, self.hover, self:IsHovered() and not flyingOut and 1 or 0)
				local hv = self.hover

				local ip = math.Clamp((CurTime() - self.introStart) / 0.4, 0, 1)
				ip = math.ease.OutCubic(ip)

				local xoff = (ip - 1) * w * 0.7
				local yoff = 0
				local alpha = 255 * ip

				if self.outStart then
					local op = math.Clamp((CurTime() - self.outStart) / 0.35, 0, 1)
					op = math.ease.InCubic(op)
					xoff = xoff - op * w
					yoff = -op * h * 0.6
					alpha = alpha * (1 - op)
				end

				col.r, col.g, col.b, col.a = Lerp(hv, 225, criRed.r), Lerp(hv, 225, criRed.g), Lerp(hv, 225, criRed.b), alpha
				draw.SimpleText(data[1], font, ScreenScale(4) + hv * ScreenScale(14) + xoff, h / 2 + yoff, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

				surface.SetDrawColor(criRed.r, criRed.g, criRed.b, math.min(255 * hv, alpha))
				surface.DrawRect(12 + xoff, h - 5 + yoff, w * 0.45 * hv, 3)
			end
			b.DoClick = function()
				if flyingOut then return end
				surface.PlaySound(sndClick)
				data[2]()
			end

			table.insert(btns, b)
		end

		return scr
	end


	builders.settings = function()
		local scr = ScreenBase()
		TopBar(scr, hg.L("ui-modes.cri_settings"))

		local box = vgui.Create("DPanel", scr)
		box:Dock(FILL)
		box:DockPadding(scr:GetWide() * 0.28, 20, scr:GetWide() * 0.28, 20)
		box.Paint = function(self, w, h)
			local bw = w * 0.48
			draw.RoundedBox(8, w / 2 - bw / 2 - 16, 0, bw + 32, h, criPanel)
		end

		local musicRow = CriRow(box, hg.L("ui-modes.cri_music"))
		CriToggle(musicRow, function() return cv_music:GetBool() end, function()
			RunConsoleCommand("criresp_menumusic", cv_music:GetBool() and "0" or "1")
			timer.Simple(0, function()
				if cv_music:GetBool() then PlayMenuMusic() else StopMenuMusic() end
			end)
		end)

		local volRow = CriRow(box, hg.L("ui-modes.cri_volume"))
		CriArrows(volRow,
			function() return 11 end,
			function() return math.Round(cv_musicvol:GetInt() / 10) end,
			function(v)
				RunConsoleCommand("criresp_menumusic_vol", v * 10)
				timer.Simple(0, function()
					if IsValid(menuMusic) then menuMusic:SetVolume(cv_musicvol:GetInt() / 100) end
				end)
			end,
			function() return cv_musicvol:GetInt() .. "%" end)

		if LocalPlayer():IsAdmin() then
			local capRow = CriRow(box, hg.L("ui-modes.cri_limit"))
			CriToggle(capRow, function()
				return GetConVar("criresp_over20"):GetBool()
			end, function()
				net.Start("criresp_over20")
					net.WriteBool(not GetConVar("criresp_over20"):GetBool())
				net.SendToServer()
			end)

			local note = vgui.Create("DLabel", box)
			note:Dock(TOP)
			note:DockMargin(4, 0, 4, 0)
			note:SetFont("CRI_Small")
			note:SetTextColor(criDim)
			note:SetText(hg.L("ui-modes.cri_note"))
			note:SetWrap(true)
			note:SetAutoStretchVertical(true)
		end

		return scr
	end


	local selPrimary, selGear, groups
	builders.custom = function(refresh)
		local scr = ScreenBase()
		TopBar(scr, hg.L("ui-modes.cri_custom"))

		local primaries = MODE.SWATPrimaries or {}
		local gearlist = MODE.SWATGear or {}
		local slots = MODE.SWATGearSlots or 4

		if not refresh then
			selPrimary = cv_loadout:GetInt()
			selGear = {}
			for _, s in ipairs(string.Explode(" ", cv_gear:GetString())) do
				local n = tonumber(s)
				if n and gearlist[n] then selGear[n] = true end
			end

			groups = {}
			for i, v in ipairs(string.Explode(" ", cv_groups:GetString())) do
				groups[i - 1] = tonumber(v) or 0
			end
		end

		local body = vgui.Create("DPanel", scr)
		body:Dock(FILL)
		body.Paint = nil

		local units = vgui.Create("DPanel", body)
		units:Dock(LEFT)
		units:SetWide(scr:GetWide() * 0.15)
		units:DockMargin(0, 0, 10, 0)
		units.Paint = nil

		CriBar(units, hg.L("ui-modes.cri_units"))

		local swatCard = vgui.Create("DButton", units)
		swatCard:Dock(TOP)
		swatCard:SetTall(units:GetWide() * 0.85)
		swatCard:SetText("")
		swatCard.Selected = true
		swatCard.OnCursorEntered = function() surface.PlaySound(sndHover) end
		swatCard.Paint = function(self, w, h)
			draw.RoundedBox(6, 0, 0, w, h, self.Selected and criPanelLight or criPanel)
			surface.SetDrawColor(self.Selected and criRed or criWhite)
			surface.DrawOutlinedRect(1, 1, w - 2, h - 2, 2)

			local fw = w * 0.66
			surface.SetDrawColor(255, 255, 255)
			surface.SetMaterial(flagMat)
			surface.DrawTexturedRect(w / 2 - fw / 2, h * 0.18, fw, fw * 0.55)

			draw.SimpleText("SWAT", "CRI_Med", w / 2, h * 0.82, criWhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		swatCard.DoClick = function() surface.PlaySound(sndClick) end

		local mid = vgui.Create("DPanel", body)
		mid:Dock(LEFT)
		mid:SetWide(scr:GetWide() * 0.3)
		mid:DockMargin(0, 0, 10, 0)
		mid.Paint = nil

		CriBar(mid, hg.L("ui-modes.cri_operator"))

		local groupScroll = vgui.Create("DScrollPanel", mid)
		groupScroll:Dock(BOTTOM)
		groupScroll:SetTall(scr:GetTall() * 0.26)
		groupScroll:GetVBar():SetWide(4)

		local previewBG = vgui.Create("DPanel", mid)
		previewBG:Dock(FILL)
		previewBG:DockMargin(0, 0, 0, 8)
		previewBG.Paint = function(self, w, h)
			draw.RoundedBox(6, 0, 0, w, h, previewColor)
			surface.SetDrawColor(criRedDark)
			surface.DrawOutlinedRect(0, 0, w, h, 1)
		end

		local preview = vgui.Create("DModelPanel", previewBG)
		preview:Dock(FILL)
		preview:DockMargin(2, 2, 2, 2)
		preview:SetModel(MODE.SWATModel or "models/css_seb_swat/css_swat.mdl")
		preview:SetFOV(54)
		preview:SetCamPos(Vector(95, 0, 52))
		preview:SetLookAt(Vector(0, 0, 40))
		preview:SetCursor("sizeall")
		preview.RotY = 35

		if IsValid(preview.Entity) then
			local seq = preview.Entity:LookupSequence("idle_suitcase")
			if seq > 0 then preview.Entity:ResetSequence(seq) end
		end

		local modelColor = Color(255, 255, 255)
		preview.LayoutEntity = function(pv, ent)
			if not IsValid(ent) then return end

			if pv.Dragging then
				local mx = gui.MouseX()
				pv.RotY = pv.RotY + (mx - (pv.LastX or mx)) * 0.6
				pv.LastX = mx
			end

			modelColor.a = math.min(scr:GetAlpha(), pnl:GetAlpha())
			pv:SetColor(modelColor)

			ent:SetAngles(Angle(0, pv.RotY, 0))
			for k, v in pairs(groups) do ent:SetBodygroup(k, v) end
			pv:RunAnimation()
		end

		preview.OnMousePressed = function(pv, code)
			if code ~= MOUSE_LEFT then return end
			pv.Dragging = true
			pv.LastX = gui.MouseX()
			pv:MouseCapture(true)
		end

		preview.OnMouseReleased = function(pv)
			pv.Dragging = false
			pv:MouseCapture(false)
		end

		local rotate = hg.L("ui-modes.cri_rotate")
		local rotateWidth = mid:GetWide() - ScreenScale(5)
		local rotateFont = FitFont(rotate, rotateWidth, "CRI_Small", "CRI_Tiny")
		local rotateText, rotateHeight = zb.ModeUI.Wrap(rotate, rotateFont, rotateWidth)
		preview.PaintOver = function(self, w, h)
			draw.DrawText(rotateText, rotateFont, w / 2, h - rotateHeight - ScreenScale(3), criDim, TEXT_ALIGN_CENTER)
		end

		local pent = preview.Entity
		if IsValid(pent) then
			for _, bg in ipairs(pent:GetBodyGroups() or {}) do
				local id, count = bg.id, pent:GetBodygroupCount(bg.id)
				if count < 2 then continue end

				CriArrows(CriRow(groupScroll, bg.name or hg.L("ui-modes.cri_bodygroup", id)),
					function() return count end,
					function() return groups[id] or 0 end,
					function(v) groups[id] = v end,
					function() return (groups[id] or 0) + 1 .. " / " .. count end)
			end
		end

		local rightColumn = vgui.Create("DPanel", body)
		rightColumn:Dock(FILL)
		rightColumn.Paint = nil
		local rightC = vgui.Create("DScrollPanel", rightColumn)
		rightC:Dock(FILL)
		rightC.Paint = nil

		local tileSize = math.min(ScreenScale(52), math.floor((scr:GetWide() * 0.55 - 72) / 6))

		CriBar(rightC, hg.L("ui-modes.cri_primary"))

		local pgrid = vgui.Create("DIconLayout", rightC)
		pgrid:Dock(TOP)
		pgrid:SetTall(tileSize + ScreenScale(16))
		pgrid:DockMargin(0, 0, 0, 12)
		pgrid:SetSpaceX(6)
		pgrid:SetSpaceY(6)

		local randomTile = Tile(pgrid, nil, nil, hg.L("ui-modes.cri_random"), function() return selPrimary == 0 end, function()
			selPrimary = 0
		end)
		randomTile:SetSize(tileSize, tileSize + ScreenScale(14))

		for i, p in ipairs(primaries) do
			local tile = Tile(pgrid, p.wep, p.icon, p.name, function() return selPrimary == i end, function()
				selPrimary = i
			end)
			tile:SetSize(tileSize, tileSize + ScreenScale(14))
		end

		CriBar(rightC, hg.L("ui-modes.cri_slots", slots))

		local ggrid = vgui.Create("DIconLayout", rightC)
		ggrid:Dock(TOP)
		ggrid:SetTall((tileSize + ScreenScale(16)) * 2)
		ggrid:SetSpaceX(6)
		ggrid:SetSpaceY(6)

		local function GearCount()
			local n = 0
			for _ in pairs(selGear) do n = n + 1 end
			return n
		end

		for i, g in ipairs(gearlist) do
			local tile = Tile(ggrid, g.item, g.icon, g.name, function() return selGear[i] end, function()
				if selGear[i] then
					selGear[i] = nil
				elseif GearCount() < slots then
					selGear[i] = true
				else
					surface.PlaySound("shitty/tap_release.wav")
				end
			end)
			tile:SetSize(tileSize, tileSize + ScreenScale(14))
		end

		local slotsInfo = vgui.Create("DPanel", rightC)
		slotsInfo:Dock(TOP)
		slotsInfo:SetTall(ScreenScale(10))
		slotsInfo:DockMargin(0, 4, 0, 0)
		slotsInfo.Paint = function(self, w, h)
			--draw.SimpleText("SELECTED: " .. GearCount() .. " / " .. slots .. "  (HANDCUFFS AND SIDEARM ARE ALWAYS ISSUED)", "CRI_Small", 0, h / 2, criDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		local applyBtn = BoxButton(rightColumn, hg.L("ui-modes.cri_apply"), function()
			local num = IsValid(preview.Entity) and preview.Entity:GetNumBodyGroups() or 0
			local t = {}
			for k = 0, num - 1 do t[k + 1] = groups[k] or 0 end

			local gear = {}
			for i in SortedPairs(selGear) do table.insert(gear, i) end

			RunConsoleCommand("criresp_loadout", selPrimary)
			RunConsoleCommand("criresp_bodygroups", table.concat(t, " "))
			RunConsoleCommand("criresp_gear", table.concat(gear, " "))
			timer.Simple(0.1, SendCustomization)

		end)
		applyBtn:Dock(BOTTOM)
		applyBtn:SetTall(ScreenScale(18))

		return scr
	end


	builders.howto = function()
		local scr = vgui.Create("DPanel", pnl)
		scr:SetPos(scrw * 0.05, headerH + scrh * 0.04)
		scr:SetSize(scrw * 0.34, scrh * 0.68)
		scr.Paint = function(self, w, h)
			draw.RoundedBox(8, 0, 0, w, h, criPanel)
			surface.SetDrawColor(criRed)
			surface.DrawRect(0, 0, w, 3)
		end

		local top = vgui.Create("DPanel", scr)
		top:Dock(TOP)
		top:SetTall(ScreenScale(16))
		top:DockMargin(10, 10, 10, 6)
		local heading = hg.L("ui-modes.cri_how")
		local backText = hg.L("ui-modes.cri_back")
		surface.SetFont("CRI_Small")
		local backWidth = math.max(ScreenScale(44), surface.GetTextSize(backText) + ScreenScale(6))
		local headingFont = FitFont(heading, scr:GetWide() - backWidth - 24, "CRI_Med", "CRI_Small")
		top.Paint = function(self, w, h)
			draw.SimpleText(heading, headingFont, 0, h / 2, criRed, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		local back = SmallButton(top, backText, function() Switch("main") end)
		back:SetWide(backWidth)
		back:Dock(RIGHT)

		local scroll = vgui.Create("DScrollPanel", scr)
		scroll:Dock(FILL)
		scroll:DockMargin(10, 0, 10, 10)
		scroll:GetVBar():SetWide(4)

		local white = "<colour=240,240,240,255>"
		local red = "<colour=228,49,49,255>"
		local blue = "<colour=110,150,255,255>"
		local dim = "<colour=170,140,140,255>"

		local toRed, toWhite, toBlue = "</colour>" .. red, "</colour>" .. white, "</colour>" .. blue
		local text1 = "<font=CRI_Med>" .. white .. hg.L("ui-modes.cri_basics") .. "</colour></font>\n\n"
			.. "<font=CRI_Small>" .. white .. hg.L("ui-modes.cri_suspect_help", toRed, toWhite, toRed, toWhite, toBlue, toWhite, toBlue, toWhite) .. "</colour></font>"

		local textImp = "<font=CRI_Small>" .. red .. hg.L("ui-modes.cri_warning") .. "</colour></font>"

		local text2 = "<font=CRI_Small>" .. white .. hg.L("ui-modes.cri_entry_help", toBlue, toWhite) .. "</colour>\n\n"
			.. dim .. hg.L("ui-modes.cri_more") .. "</colour></font>"

		local body = vgui.Create("DPanel", scroll)
		body:Dock(TOP)
		body.Paint = function(self, w, h)
			if not self.m1 or self.mw ~= w then
				self.mw = w
				self.m1 = markup.Parse(text1, w - 12)
				self.mImp = markup.Parse(textImp, w - 28)
				self.m2 = markup.Parse(text2, w - 12)
				self:SetTall(self.m1:GetHeight() + self.mImp:GetHeight() + self.m2:GetHeight() + 44)
			end

			local y = 4
			self.m1:Draw(4, y)
			y = y + self.m1:GetHeight() + 14

			local sway = math.sin(RealTime() * 2.3) * 6
			self.mImp:Draw(10 + sway, y)
			y = y + self.mImp:GetHeight() + 14

			self.m2:Draw(4, y)
		end

		return scr
	end

	hook.Add("HG_LanguageChanged", pnl, function()
		if builders[currentName] and not pnl.starting then Switch(currentName, true) end
	end)
	Switch("main")

	pnl.OnRemove = function()
		StopMenuMusic()
	end
end


local beginAt, endStats, menuShownAt

net.Receive("criresp_start", function()
	readyN, readyT = 0, 0
	menuShownAt = CurTime()
	beginAt = nil

	OpenMenu()
	SendCustomization()

	timer.Simple(1, function()
		endStats = nil
	end)
end)

net.Receive("criresp_readycount", function()
	readyN = net.ReadUInt(8)
	readyT = net.ReadUInt(8)
end)

net.Receive("criresp_begin", function()
	beginAt = CurTime()

	if IsValid(menuPanel) then
		local pnl = menuPanel
		pnl:AlphaTo(0, 1.2, 0.4, function() if IsValid(pnl) then pnl:Remove() end end)
	end

	timer.Simple(3, function()
		sound.PlayFile("sound/zbattle/criresp/criepmission.mp3", "mono noblock", function(station)
			if IsValid(station) then
				station:Play()
				song = station
				songfade = 1
			end
		end)
	end)
end)

local teams = {
	[0] = {
		name = "ui-modes.cri_swat",
		objective = "ui-modes.cri_swat_goal",
		color = Color(70, 70, 255)
	},
	[1] = {
		name = "ui-modes.cri_suspect",
		objective = "ui-modes.cri_suspect_goal",
		color = Color(228, 49, 49)
	},
}

local spectatorInfo = {
	name = "ui-modes.cri_spectator",
	objective = "ui-modes.cri_spectator_goal",
	color = Color(160, 160, 160)
}

song = song or nil
songfade = songfade or 0

function MODE:RenderScreenspaceEffects()
	if (menuShownAt or 0) + 1 < CurTime() then
		zb.RemoveFade()
	end

	if zb.ROUND_BEGIN + 85 < CurTime() then
		if songfade <= 0.01 and IsValid(song) then
			song:Stop()
			song = nil
			surface.PlaySound(lply:Team() == 0 and "zbattle/criresp/barricadedsuspectstart.mp3" or "snd_jack_hmcd_policesiren.wav")
		elseif IsValid(song) then
			songfade = Lerp(0.01, songfade, 0)
			song:SetVolume(songfade)
		end
	end
end

function MODE:HUDPaint()
	if endStats then
		local t = CurTime() - endStats.start

		if t < 14 then
			if IsValid(MENUPANELHUYHUY) then MENUPANELHUYHUY:Remove() end

			local alpha = 255 * math.Clamp(t / 2, 0, 1)

			surface.SetDrawColor(0, 0, 0, alpha)
			surface.DrawRect(-1, -1, sw + 2, sh + 2)

			if t > 2 then
				local textAlpha = math.min(alpha, 255 * math.Clamp((t - 2) / 0.7, 0, 1))
				if t > 6.5 then
					textAlpha = textAlpha * math.Clamp(1 - (t - 6.5) / 1.5, 0, 1)
				end

				local title, titleCol
				if endStats.winner == 1 then
					local clean = endStats.arrested + endStats.incap
					local ratio = endStats.total > 0 and clean / endStats.total or 0

					if ratio >= 0.7 then
						title, titleCol = hg.L("ui-modes.cri_success"), cleanColor
					elseif ratio >= 0.35 then
						title, titleCol = hg.L("ui-modes.cri_sloppy"), sloppyColor
					else
						title, titleCol = hg.L("ui-modes.cri_disaster"), disasterColor
					end
				elseif endStats.winner == 2 then
					title, titleCol = hg.L("ui-modes.cri_failed"), criRed
				else
					title, titleCol = hg.L("ui-modes.cri_over"), criDim
				end

				draw.SimpleText(hg.L("ui-modes.cri_title"), "CRI_Med", sw * 0.5, sh * 0.14, Faded(criRedDark, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				draw.SimpleText(title, "CRI_Title", sw * 0.5, sh * 0.32, Faded(titleCol, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

				draw.SimpleText(hg.L("ui-modes.cri_killed", endStats.killed, endStats.total), "CRI_Med", sw * 0.5, sh * 0.48, Faded(criWhite, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				draw.SimpleText(hg.L("ui-modes.cri_incap", endStats.incap), "CRI_Med", sw * 0.5, sh * 0.55, Faded(criWhite, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				draw.SimpleText(hg.L("ui-modes.cri_arrests", endStats.arrested), "CRI_Med", sw * 0.5, sh * 0.62, Faded(criWhite, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
		else
			endStats = nil
		end

		return
	end

	if beginAt then
		local t = CurTime() - beginAt

		if t < 9.5 then
			local alpha = 255 * math.Clamp(t / 0.35, 0, 1)
			if t > 6.5 then
				alpha = 255 * math.Clamp(1 - (t - 6.5) / 2.5, 0, 1)
			end

			surface.SetDrawColor(0, 0, 0, alpha)
			surface.DrawRect(-1, -1, sw + 2, sh + 2)

			if t > 1.5 then
				local info = teams[lply:Team()] or spectatorInfo
				local textAlpha = math.min(alpha, 255 * math.Clamp((t - 1.5) / 0.7, 0, 1))

				draw.SimpleText(hg.L("ui-modes.cri_title"), "CRI_Title", sw * 0.5, sh * 0.12, Faded(criRed, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				draw.SimpleText(hg.L(info.name), "CRI_Title", sw * 0.5, sh * 0.5, Faded(info.color, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				local objective = hg.L(info.objective)
				draw.SimpleText(objective, FitFont(objective, sw * 0.94, "CRI_Med", "CRI_Small"), sw * 0.5, sh * 0.6, Faded(criWhite, textAlpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
		else
			beginAt = nil
		end

		return
	end

	if zb.ROUND_BEGIN + 90 > CurTime() and zb.ROUND_BEGIN < CurTime() then
		pulse.b = 255 * math.sin(CurTime() * 3)
		pulse.r = -pulse.b
		local text = hg.L("ui-modes.cri_swat_in", string.FormattedTime(zb.ROUND_BEGIN + 90 - CurTime(), "%02i:%02i"))
		draw.SimpleText(text, "CRI_Med", sw * 0.02, sh * 0.95, color_black, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(text, "CRI_Med", sw * 0.02 - 2, sh * 0.95 - 2, pulse, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
end


net.Receive("cri_roundend", function()
	beginAt = nil
	StopMenuMusic()
	if IsValid(menuPanel) then menuPanel:Remove() end
	if IsValid(song) then song:Stop() song = nil end

	endStats = {
		start = CurTime(),
		winner = net.ReadUInt(4),
		killed = net.ReadUInt(8),
		incap = net.ReadUInt(8),
		arrested = net.ReadUInt(8),
		total = net.ReadUInt(8),
	}

	surface.PlaySound(endStats.winner == 2 and "zbattle/criresp/failedSWAT.mp3" or "ambient/alarms/warningbell1.wav")
end)

local function EndLockActive()
	if not endStats then return false end

	if CurTime() - endStats.start > 8.5 then
		endStats = nil
		return false
	end

	return true
end

hook.Add("StartCommand", "criresp_endlock", function(ply, mv)
	if not EndLockActive() then return end

	mv:RemoveKey(IN_ATTACK)
	mv:RemoveKey(IN_ATTACK2)
	mv:RemoveKey(IN_FORWARD)
	mv:RemoveKey(IN_BACK)
	mv:RemoveKey(IN_MOVELEFT)
	mv:RemoveKey(IN_MOVERIGHT)
	mv:RemoveKey(IN_JUMP)
	mv:RemoveKey(IN_DUCK)
	mv:RemoveKey(IN_USE)
	mv:RemoveKey(IN_RELOAD)
end)

hook.Add("PlayerBindPress", "criresp_endlock_binds", function(ply, bind, pressed)
	if not EndLockActive() then return end
	if string.find(bind, "+menu") or string.find(bind, "+use") or string.find(bind, "+attack") then
		return true
	end
end)
