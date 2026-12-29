--made by mrrp :3

local maxLength = GetConVar("zchat_maxmessagelength")

local NoDrop = CreateClientConVar("zchat_dropcharacters", 1, true, false, "Play the character dropping animation when erasing text", 0, 1)
local ShowTextBoxInactive = CreateClientConVar("zchat_showtextboxinactive", 1, true, false, "Showing your text in textbox while chat is turned off", 0, 1)

local function CallbackBind(self, callback)
	return function(_, ...)
		return callback(self, ...)
	end
end

--\\ The chat is written like on the scoreboard (hg.Tape). Players who set zchat_font keep their font.
local tape = hg.Tape
local S = tape.S
local fontName, fontSize = GetConVar("zchat_font"), GetConVar("zchat_fontsize")
local sizes = {zChatFont = 36, zChatFontSmall = 30}
local entrySize = 48

-- Width of a letter, nil for text that uses a font of the game
local function Letter(font, size)
	if !sizes[font] or fontName:GetString() != fontName:GetDefault() then return end

	return tape.Letter((size or sizes[font]) * (font == "zChatFont" and fontSize:GetFloat() / 7 or 1))
end

local function TextSize(text, font, size)
	local letter = Letter(font, size)
	if letter then return tape.Wide(text, letter), math.Round(letter * 2.9) end

	surface.SetFont(font)

	return surface.GetTextSize(text)
end

local ink = Color(255, 255, 255)
local function DrawText(text, font, x, y, color, alpha, size)
	ink.r, ink.g, ink.b, ink.a = color.r, color.g, color.b, alpha

	local letter = Letter(font, size)
	if letter then
		tape.Write(text, letter, x, y + letter * 0.2, ink, TEXT_ALIGN_LEFT, nil, true)

		return
	end

	-- background for easier reading
	surface.SetTextPos(x + 1, y + 1)
	surface.SetTextColor(0, 0, 0, alpha)
	surface.SetFont(font)
	surface.DrawText(text)

	surface.SetTextPos(x, y)
	surface.SetTextColor(ink)
	surface.DrawText(text)
end
--//

-- Colours are paler on a tape, and dark ones have to be readable on black.
local pale = {}
local function PaintMarkupOverride(text, font, x, y, color, alignX, alignY, alpha)
	local grey = color.r * 0.3 + color.g * 0.59 + color.b * 0.11
	local lift = math.max(0, 105 - grey)

	pale.r = (grey + (color.r - grey) * 0.65) * 0.84 + lift
	pale.g = (grey + (color.g - grey) * 0.65) * 0.83 + lift
	pale.b = (grey + (color.b - grey) * 0.65) * 0.79 + lift
	DrawText(text, font, x, y, pale, alpha or 255)
end

local PANEL = {}

function PANEL:Init()
	self.text = ""
	self.alpha = 0
	self.fadeDelay = 15
	self.fadeDuration = 5
	self.yAnimDuration = 1

	self.yAnim = 5
end

function PANEL:SetMarkup(text)
	self.text = text

	self.markup = hg.markup.Parse(self.text, self:GetWide(), TextSize)
	self.markup.onDrawText = PaintMarkupOverride

	self:SetTall(self.markup:GetHeight())

	timer.Simple(self.fadeDelay, function()
		if (!IsValid(self)) then
			return
		end

		self:CreateAnimation(self.fadeDuration, {
			index = 3,
			target = {alpha = 0}
		})
	end)

	self:CreateAnimation(self.yAnimDuration, {
		index = 4,
		target = {yAnim = 0},
		easing = "outQuint"
	})

	self:CreateAnimation(0.5, {
		index = 3,
		target = {alpha = 255},
	})
end

function PANEL:PerformLayout(width, height)
	self.markup = hg.markup.Parse(self.text, width, TextSize)
	self.markup.onDrawText = PaintMarkupOverride

	self:SetTall(self.markup:GetHeight())
end

function PANEL:GetShownAlpha()
	if (hg.chat:GetActive()) then
		return math.max(hg.chat.alpha, self.alpha)
	end

	return self.alpha - (255 - hg.chat.realAlpha)
end

function PANEL:Paint(width, height)
	local alpha = self:GetShownAlpha()
	if (alpha <= 0) then return end

	DisableClipping(true)
		local x, y = hg.chat.history:LocalToScreen(0, 0)
		local wide, tall = hg.chat.history:GetSize()
		local drop = math.Round(hg.chat.drop)
		local space = math.max(0, tall - hg.chat.history:GetCanvas():GetTall()) -- the first messages stand at the bottom too

		render.SetScissorRect(x, y + drop, x + wide, y + drop + tall, true)
			self.markup:draw(0, self.yAnim + drop + space, nil, nil, alpha)
		render.SetScissorRect(0, 0, 0, 0, false)
	DisableClipping(false)
end

vgui.Register("zChatMessage", PANEL, "Panel")

PANEL = {}

DEFINE_BASECLASS("DTextEntry")

function PANEL:Init()
	self:SetFont("zChatFont")
	self:SetUpdateOnType(true)
	self:SetHistoryEnabled(true)

	self.History = hg.chat.messageHistory
	self.droppedCharacters = {}

	self.prevText = ""

	self:SetTextColor(color_white)

	self:SetPaintBackground(false)

	self.m_bLoseFocusOnClickAway = false
end

function PANEL:AllowInput(newCharacter)
	-- AllowInput can receive individual bytes. Only test complete input.
	local length = utf8.len(self:GetText() .. newCharacter)
	if length and length > maxLength:GetInt() then
		surface.PlaySound("common/talk.wav")
		return true
	end
end

-- Characters from..to of a text
local function Part(text, from, to)
	return to >= from and utf8.sub(text, from, to) or ""
end

function PANEL:Paint(w, h)
	for k, v in ipairs(self.droppedCharacters) do
		local text = v.text

		v.velocityY = v.velocityY + (5 * FrameTime())
		v.y = v.y + v.velocityY

		v.x = v.x + v.velocityX

		v.alpha = v.alpha - FrameTime() * 750

		DisableClipping(true)
			DrawText(text, "zChatFont", v.x, v.y, tape.grey, v.alpha, entrySize)
		DisableClipping(false)

		if v.alpha <= 0 then
			table.remove(self.droppedCharacters, k)
		end
	end

	if ShowTextBoxInactive:GetBool() and !hg.chat:GetActive() and self.prevText != "" then
		DisableClipping(true)
		surface.SetAlphaMultiplier(1)
			DrawText(self.prevText, "zChatFont", 0, 0, tape.grey, 55, entrySize)
		surface.SetAlphaMultiplier(0)
		DisableClipping(false)
	end

	local letter = Letter("zChatFont", entrySize)
	if !letter then
		BaseClass.Paint(self, w, h)

		return
	end

	-- The caret stays inside of the box when the text is longer.
	local text, caret = self:GetText(), self:GetCaretPos()
	local length, room = utf8.len(text) or 0, math.floor(w / letter) - 1
	local first = math.max(0, caret - room)
	local last = math.min(length, first + room)

	local function PosX(index)
		return (TextSize(Part(text, first + 1, math.Clamp(index, first, last)), "zChatFont", entrySize))
	end

	local from, to = self:GetSelectedTextRange()
	if from and to and from != to then
		from, to = PosX(math.min(from, to)), PosX(math.max(from, to))
		surface.SetDrawColor(tape.blood.r, tape.blood.g, tape.blood.b, 110)
		surface.DrawRect(from, 0, to - from, h)
	end

	DrawText(Part(text, first + 1, last), "zChatFont", 0, 0, tape.white, 255, entrySize)

	if self:HasFocus() and RealTime() % 1 < 0.6 then
		surface.SetDrawColor(tape.blood)
		surface.DrawRect(PosX(caret) + 1, h * 0.12, math.max(2, S(3)), h * 0.76)
	end

	return true
end

function PANEL:OnValueChange(text)
	local length = utf8.len(text)
	if not length then return end
	local limit = math.max(0, maxLength:GetInt())
	if length > limit then
		text = utf8.sub(text, 1, limit)
		self:SetText(text)
		self:SetCaretPos(limit)
		length = limit
	end

	local prevText = self.prevText
	self.prevText = text
	if not NoDrop:GetBool() then return end

	local count = utf8.len(prevText) - length
	if count <= 0 then return end
	local caret = self:GetCaretPos()
	local deleted = utf8.sub(prevText, caret + 1, caret + count)
	local x = TextSize(Part(prevText, 1, caret), "zChatFont", entrySize)
	for _, code in utf8.codes(deleted) do
		local char = utf8.char(code)
		local w, h = TextSize(char, "zChatFont", entrySize)
		table.insert(self.droppedCharacters, {
			text = char, x = x, y = math.max(0, (self:GetTall() - h) / 2),
			velocityX = math.Rand(-0.1, 0.1), velocityY = -1, alpha = 255
		})
		x = x + w
	end
end

vgui.Register("zChatboxEntry", PANEL, "DTextEntry")

PANEL = {}

AccessorFunc(PANEL, "bActive", "Active", FORCE_BOOL)
AccessorFunc(PANEL, "realAlpha", "RealAlpha", FORCE_BOOL)

function PANEL:Init()
	hg.chat = self

	self.entries = {}
	self.messageHistory = {}

	self.alpha = 255
	self.realAlpha = 255
	self.dark = 0 -- how black the corner is
	self.drop = 0 -- how far the messages have moved down, they use the place of the text box while the chat is closed

	local entryPanel = self:Add("Panel")
	self.entryPanel = entryPanel
	entryPanel:SetZPos(1)
	entryPanel:Dock(BOTTOM)

	self.entry = entryPanel:Add("zChatboxEntry")
	self.entry:Dock(FILL)
	-- self.entry.OnValueChange = ix.util.Bind(self, self.OnTextChanged)
	-- self.entry.OnKeyCodeTyped = ix.util.Bind(self, self.OnKeyCodeTyped)
	self.entry.OnEnter = CallbackBind(self, self.OnMessageSent)

	self.history = self:Add("DScrollPanel")
	self.history:Dock(FILL)
	self.history:SetPaintedManually(true)

	local bar = self.history:GetVBar()
	bar:SetWide(math.max(6, S(10)))
	bar:SetHideButtons(true)
	bar.Paint = function() end
	bar.btnGrip.Paint = function(_, w, h)
		surface.SetDrawColor(tape.grey)
		surface.DrawRect(w / 2, 0, w / 2, h)
	end

	self:ResizeChat()
	self:SetActive(false)
end

function PANEL:RefreshHints()
	self.whisperHint = hg.L("core.chat_whisper_hint")
	self.notVisible = hg.L("core.chat_not_visible")
	local hintWidth, lineHeight = TextSize(self.whisperHint, "zChatFontSmall")
	local warningWidth = TextSize(self.notVisible, "zChatFontSmall")
	self.warningWidth = warningWidth
	self.warningOffset = hintWidth + warningWidth + self.padding * 3 > self:GetWide() and lineHeight or 0
end

function PANEL:ResizeChat()
	local pad = math.max(2, math.Round(ScreenScale(1.33)))
	self.padding = pad
	local letter = Letter("zChatFont", entrySize)
	self.entry:SetFont(letter and tape.Font(letter) or "zChatFont") -- the game places the caret with it when somebody clicks
	local _, line = TextSize("İğ", "zChatFont")
	local _, height = TextSize("İğ", "zChatFont", entrySize)
	height = height + pad * 2
	self.entryPanel:SetTall(height)

	-- Only whole lines fit into the list.
	local tall = math.max(3, math.Round(S(246) / line)) * line + math.floor(pad / 2) + pad * 2 + height
	self:SetSize(S(656), tall)
	self:SetPos(S(60) - pad, ScrH() - S(126) - tall)
	self.entryPanel:DockMargin(pad, 0, pad, pad)
	self.history:DockMargin(pad, math.floor(pad / 2), pad, pad)
	self:RefreshHints()
end

hook.Add("HG_LanguageChanged", "ZChatHints", function()
	if IsValid(hg.chat) then hg.chat:RefreshHints() end
end)

-- The lower left corner of the screen sinks into the dark while there is something to read.
function PANEL:PaintCorner()
	local last = self.entries[#self.entries]
	local target = self:GetActive() and self:GetAlpha() or IsValid(last) and last:GetShownAlpha() or 0
	self.dark = math.Approach(self.dark, math.Clamp(target / 255, 0, 1), RealFrameTime() * 5)
	if self.dark <= 0 then return end

	-- The gauges of these classes stand below the chat and have to stay visible.
	local class = LocalPlayer().PlayerClassName
	local floor = (class == "Gordon" or class == "Combine") and ScrH() * 0.86 or ScrH()

	surface.SetAlphaMultiplier(self.dark)
	tape.Dark(false, math.floor(floor) - S(680), ScrH(), function(y)
		local up = math.max(0, floor - y) / S(560)
		local black = math.Clamp(1.25 - up, 0, 1)
		local below = 1 - math.max(0, y - floor) / S(50)

		return S(1080) * math.sqrt(math.max(0, 1.13 - up * up)), 0.99 * black * black * (3 - 2 * black) * below
	end)
	surface.SetAlphaMultiplier(1)
end

hook.Add("HUDPaintBackground", "ZChatCorner", function()
	if IsValid(hg.chat) then hg.chat:PaintCorner() end
end)

function PANEL:Paint(w, h)
	surface.SetAlphaMultiplier(1)
		self.history:PaintManual()
		local bar = self.history:GetVBar()
		bar:SetAlpha(self:GetAlpha())
	surface.SetAlphaMultiplier(self:GetAlpha() / 255)

	DisableClipping(true)
		local x, y = self.padding, h * 1.01
		DrawText(self.whisperHint, "zChatFontSmall", x, y, tape.grey, 255)

		if LocalPlayer().organism and LocalPlayer().organism.otrub then
			DrawText(self.notVisible, "zChatFontSmall", w - self.warningWidth, y + self.warningOffset, tape.grey, 255)
		end
	DisableClipping(false)

	if self.bActive then
		self:SetAlpha(self.alpha - (255 - self.realAlpha))
	end
end

function PANEL:SetActive(bActive, bRemovePrev)
	if (bActive) then
		self:SetAlpha(255)
		self:MakePopup()
		self.entry:RequestFocus()

		input.SetCursorPos(self:LocalToScreen(10, self:GetTall() + 10))

		hook.Run("StartChat")
	else
		self:SetAlpha(0)
		self:SetMouseInputEnabled(false)
		self:SetKeyboardInputEnabled(false)

		if bRemovePrev then
			self.entry:SetText("")
			self.entry.prevText = ""
		end

		gui.EnableScreenClicker(false)

		hook.Run("FinishChat")
	end

	self.bActive = bActive

	local waiting = ShowTextBoxInactive:GetBool() and self.entry.prevText != "" -- unsent text stays in the box
	self:CreateAnimation(0.2, {
		index = 3,
		target = {drop = (bActive or waiting) and 0 or S(83)},
		easing = "outQuint"
	})

	local bar = self.history:GetVBar()
	bar:SetScroll(bar.CanvasSize)
end

function PANEL:AnimateAlpha(newAlpha)
	self:CreateAnimation(1, {
		index = 1,
		target = {alpha = newAlpha},
	})
end

function PANEL:AnimateRealAlpha(newAlpha)
	self:CreateAnimation(1, {
		index = 2,
		target = {realAlpha = newAlpha},
	})
end

function PANEL:SetRealAlpha(alpha)
	self.realAlpha = alpha
end

function PANEL:OnMessageSent()
	local text = self.entry:GetText()

	if (text:find("%S")) then
		local lastEntry = hg.chat.messageHistory[#hg.chat.messageHistory]

		-- only add line to textentry history if it isn't the same message
		if (lastEntry != text) then
			if (#hg.chat.messageHistory >= 20) then
				table.remove(hg.chat.messageHistory, 1)
			end

			hg.chat.messageHistory[#hg.chat.messageHistory + 1] = text
		end

		net.Start("zChatMessage")
			net.WriteString(text)
		net.SendToServer()
	end

	self:SetActive(false, true)
end

function PANEL:AddLine(elements)
	local buffer = {
		"<font=zChatFont>"
	}

	buffer = hook.Run("ModifyMessageBuffer", buffer, CHAT_SPEAKER) or buffer

	for _, v in ipairs(elements) do
		if (type(v) == "IMaterial") then
			local texture = v:GetName()

			if (texture) then
				buffer[#buffer + 1] = string.format("<img=%s,%dx%d> ", texture, v:Width(), v:Height())
			end
		elseif (istable(v) and v.r and v.g and v.b) then
			buffer[#buffer + 1] = string.format("<color=%d,%d,%d>", v.r, v.g, v.b)
		elseif (type(v) == "Player") then
			local color = team.GetColor(v:Team())

			buffer[#buffer + 1] = string.format("<color=%d,%d,%d>%s", color.r, color.g, color.b,
				v:GetName():gsub("<", "&lt;"):gsub(">", "&gt;"))
		else
			buffer[#buffer + 1] = tostring(v):gsub("<", "&lt;"):gsub(">", "&gt;")
		end
	end

	local panel = self.history:Add("zChatMessage")
	panel:Dock(TOP)
	panel:InvalidateParent(true)
	panel:SetMarkup(table.concat(buffer))

	if (#self.entries >= 100) then
		local oldPanel = table.remove(self.entries, 1)

		if (IsValid(oldPanel)) then
			oldPanel:Remove()
		end
	end

	local bar = self.history:GetVBar()
	local bScroll = !self:GetActive() or bar.Scroll == bar.CanvasSize -- only scroll when we're not at the bottom/inactive

	if bScroll then
		bar:SetScroll(bar.CanvasSize)
	end

	self.entries[#self.entries + 1] = panel
	return panel
end

function PANEL:AddMessage(...)
	self:AddLine({...})

	chat.PlaySound()
end

vgui.Register("zChatbox", PANEL, "EditablePanel")
