-- Loaded before the mode directories. Keep layout state on the panel that owns it.
zb.ModeUI = {}
local ui = zb.ModeUI

function ui.Wrap(text, font, width)
	surface.SetFont(font)
	local _, height = surface.GetTextSize("Ğy")
	local lines = {}
	for paragraph in (text .. "\n"):gmatch("(.-)\n") do
		local line = ""
		for word in paragraph:gmatch("%S+") do
			-- Custom event objectives can contain a long token without spaces.
			if surface.GetTextSize(word) > width then
				if line ~= "" then lines[#lines + 1] = line end
				line = ""
				for _, code in utf8.codes(utf8.force(word)) do
					local character = utf8.char(code)
					if line ~= "" and surface.GetTextSize(line .. character) > width then
						lines[#lines + 1] = line
						line = ""
					end
					line = line .. character
				end
			else
				local nextLine = line == "" and word or line .. " " .. word
				if line ~= "" and surface.GetTextSize(nextLine) > width then
					lines[#lines + 1] = line
					line = word
				else
					line = nextLine
				end
			end
		end
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n"), height * #lines
end

function ui.Fit(text, font, width)
	surface.SetFont(font)
	if surface.GetTextSize(text) <= width then return text end
	text = utf8.force(text)
	local low, high = 0, utf8.len(text)
	while low < high do
		local mid = math.ceil((low + high) * 0.5)
		if surface.GetTextSize(utf8.sub(text, 1, mid) .. "...") <= width then
			low = mid
		else
			high = mid - 1
		end
	end
	return utf8.sub(text, 1, low) .. "..."
end

local lastObjective, lastWidth, wrapped, height
function ui.DrawObjective(text, color)
	if not text or text == "" then return end
	local width = ScrW() * 0.94
	if lastObjective ~= text or lastWidth ~= width then
		wrapped, height = ui.Wrap(text, "ZB_HomicideMedium", width)
		lastObjective, lastWidth = text, width
	end
	local y = math.min(ScrH() * 0.9 - height / 2, ScrH() * 0.98 - height)
	draw.DrawText(wrapped, "ZB_HomicideMedium", ScrW() / 2, y, color, TEXT_ALIGN_CENTER)
end

local function SizeClose(button)
	button.caption = hg.L("modes-a.close")
	surface.SetFont("ZB_InterfaceMedium")
	local w, h = surface.GetTextSize(button.caption)
	button:SetSize(math.max(ScrW() / 20, w + ScreenScale(6)), math.max(ScrH() / 30, h + 6))
end

local function PaintClose(button, w, h)
	surface.SetDrawColor(122, 122, 122, 255)
	surface.DrawOutlinedRect(0, 0, w, h, 2.5)
	draw.SimpleText(button.caption, "ZB_InterfaceMedium", w / 2, h / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function ui.SetupClose(button)
	button:SetText("")
	button.Paint = PaintClose
	SizeClose(button)
	hook.Add("HG_LanguageChanged", button, SizeClose)
end

ui.countdown = Color(255, 55, 55)
local title, location = Color(0, 162, 255), Color(0, 0, 0)
function ui.TitleColor(fade)
	title.a = 255 * fade
	return title
end

function ui.LocationColor(fade)
	location.a = 255 * fade
	return location
end

-- Keep the status and score readable even when both player names are long.
function ui.DrawResult(row, w, h, name, status, nick, tint, frags)
	name, nick = name or hg.L("modes-a.left"), nick or hg.L("modes-a.left")
	local font = "ZB_InterfaceMediumLarge"
	local pad = ScreenScale(5)
	local score = tostring(frags)
	if row.resultWidth ~= w or row.resultName ~= name or row.resultStatus ~= status or row.resultNick ~= nick or row.resultScore ~= score then
		row.resultWidth, row.resultName, row.resultStatus = w, name, status
		row.resultNick, row.resultScore = nick, score
		surface.SetFont(font)
		row.leftText = ui.Fit(name, font, w / 2 - pad * 2 - surface.GetTextSize(status)) .. status
		row.rightText = ui.Fit(nick, font, w / 2 - pad * 2 - surface.GetTextSize(score))
	end
	draw.SimpleText(row.leftText, font, pad, h / 2, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	draw.SimpleText(row.rightText, font, w / 2 + 1, h / 2 + 1, color_black, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	draw.SimpleText(row.rightText, font, w / 2, h / 2, tint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	draw.SimpleText(score, font, w - pad, h / 2, color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

function ui.DrawPlayerResult(row, w, h, ply, mvp)
	local status = mvp and " - MVP" or (not ply:Alive() and hg.L("modes-a.died") or "")
	local color = ply:GetPlayerColor()
	if row.playerColor ~= color then
		row.playerColor = color
		row.tint = color:ToColor()
	end
	ui.DrawResult(row, w, h, ply:Name(), status, ply:GetPlayerName() or hg.L("modes-a.left"), row.tint, ply:Frags())
end
