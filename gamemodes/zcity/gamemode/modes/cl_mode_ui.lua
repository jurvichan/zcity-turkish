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
local title, location = Color(255, 255, 255), Color(0, 0, 0)
function ui.TitleColor(fade)
	local color = hg.MenuTheme.title
	title.r, title.g, title.b, title.a = color.r, color.g, color.b, 255 * fade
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

--\\ Results screen. Every mode opens the same window, the theme and the rows make it look like that mode.
local winnerRow, winnerRowUp = Color(120, 90, 10), Color(145, 110, 20)
local deadRow, deadRowUp = Color(85, 85, 85), Color(75, 75, 75)

-- Read when the menu opens, so the profile still opens after the player leaves.
function ui.GetProfileID(ply)
	return not ply:IsBot() and ply:SteamID64() or nil
end

function ui.OpenProfile(steamid)
	if not steamid then chat.AddText(Color(255, 0, 0), hg.L("modes-a.bot_profile")) return end

	gui.OpenURL("https://steamcommunity.com/profiles/" .. steamid)
end

function ui.DrawRow(w, h, top, bottom)
	surface.SetDrawColor(top)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(bottom)
	surface.DrawRect(0, h / 2, w, h / 2)
end

local function AddRow(scroll, tall)
	local row = vgui.Create("DButton", scroll)
	row:SetTall(tall)
	row:Dock(TOP)
	row:DockMargin(8, 6, 8, -1)
	row:SetText("")
	scroll:AddItem(row)

	return row
end

-- Rows for every player who took part. showWinner puts ply.won and ply.most_violent_player first, in gold.
-- Modes whose theme has teams get one block per team.
local function AddPlayerRows(scroll, showWinner)
	local theme = hg.MenuTheme
	local players, blocks = {}, {}

	for i, ply in player.Iterator() do
		local team = ply:Team()
		if team == TEAM_SPECTATOR then continue end

		local info = {
			ply = ply,
			index = i,
			frags = ply:Frags(),
			steamid = ui.GetProfileID(ply),
			team = theme.teams and theme.teams[team] and team or -1,
			winner = showWinner and (ply.won or ply.most_violent_player) and 1 or 0,
			mvp = showWinner and ply.most_violent_player,
		}

		players[#players + 1] = info
		blocks[info.team] = blocks[info.team] or {}
		table.insert(blocks[info.team], ply)
	end

	table.sort(players, function(a, b)
		if a.team ~= b.team then return a.team < b.team end
		if a.winner ~= b.winner then return a.winner > b.winner end
		if a.frags ~= b.frags then return a.frags > b.frags end
		return a.index < b.index
	end)

	local lastTeam = -1
	for _, info in ipairs(players) do
		local ply = info.ply
		local teamInfo = theme.teams and theme.teams[info.team]
		local top = teamInfo and teamInfo.color or theme.row
		local bottom = teamInfo and Color(top.r * 1.25, top.g * 1.25, top.b * 1.25) or theme.rowUp

		if teamInfo and info.team ~= lastTeam then
			lastTeam = info.team

			local members = blocks[info.team]
			local header = AddRow(scroll, math.max(22, ScreenScale(11)))
			header:SetMouseInputEnabled(false)
			header.Paint = function(self, w, h)
				local alive = 0
				for _, member in ipairs(members) do
					if IsValid(member) and member:Alive() then alive = alive + 1 end
				end

				draw.SimpleText(hg.L("mode-themes.team_alive", hg.L(teamInfo.key), alive, #members), "ZB_InterfaceMedium", 0, h / 2, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				surface.SetDrawColor(bottom)
				surface.DrawRect(0, h - 2, w, 2)
			end
		end

		local row = AddRow(scroll, math.max(32, ScreenScale(17)))
		row.Paint = function(self, w, h)
			if not IsValid(ply) then return end

			if info.winner == 1 then
				ui.DrawRow(w, h, winnerRow, winnerRowUp)
			elseif ply:Alive() then
				ui.DrawRow(w, h, top, bottom)
			else
				ui.DrawRow(w, h, deadRow, deadRowUp)
			end

			ui.DrawPlayerResult(self, w, h, ply, info.mvp)
		end
		row.DoClick = function() ui.OpenProfile(info.steamid) end
	end
end

function ui.CloseEndMenu()
	if IsValid(hmcdEndMenu) then hmcdEndMenu:Remove() end

	hmcdEndMenu = nil
end
ui.CloseEndMenu() -- a menu left open by a Lua refresh

-- getHeading returns the text on top, it is asked again on every paint so the language can change.
-- addRows(scroll, AddRow) replaces the default player rows.
function ui.OpenEndMenu(getHeading, showWinner, addRows)
	ui.CloseEndMenu()
	surface.PlaySound("ambient/alarms/warningbell1.wav")

	local sizeX, sizeY = ScrW() / 2.5, ScrH() / 1.2
	local frame = vgui.Create("ZFrame")
	hmcdEndMenu = frame
	frame:SetPos(ScrW() / 1.3 - sizeX / 2, ScrH() / 2 - sizeY / 2)
	frame:SetSize(sizeX, sizeY)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)
	frame:ShowCloseButton(false)

	local close = vgui.Create("DButton", frame)
	close:SetPos(5, 5)
	ui.SetupClose(close)
	close.DoClick = function()
		if IsValid(frame) then frame:Close() end
		if hmcdEndMenu == frame then hmcdEndMenu = nil end
	end

	surface.SetFont("ZB_InterfaceMediumLarge")
	local _, headingTall = surface.GetTextSize("Ğy")
	surface.SetFont("ZB_InterfaceMedium")
	local _, modeTall = surface.GetTextSize("Ğy")
	local headingY = ScreenScale(5)
	local modeY = headingY + headingTall
	local listY = modeY + modeTall + ScreenScale(3)
	local modeTitle = zb.GetModeTitle() or ""

	frame.Paint = function(self, w, h)
		hg.DrawMenuFrame(self, w, h)

		local heading = ui.Fit(getHeading(), "ZB_InterfaceMediumLarge", w - 2 * (close:GetWide() + 12))
		draw.SimpleText(heading, "ZB_InterfaceMediumLarge", w / 2, headingY, color_white, TEXT_ALIGN_CENTER)
		draw.SimpleText(modeTitle, "ZB_InterfaceMedium", w / 2, modeY, hg.MenuTheme.accent, TEXT_ALIGN_CENTER)
	end

	local scroll = vgui.Create("DScrollPanel", frame)
	scroll:SetPos(10, listY)
	scroll:SetSize(sizeX - 20, sizeY - listY - 10)
	scroll.Paint = function(self, w, h)
		surface.SetDrawColor(0, 0, 0, 90)
		surface.DrawRect(0, 0, w, h)
		hg.DrawMenuOutline(w, h)
	end

	if addRows then
		addRows(scroll, AddRow)
	else
		AddPlayerRows(scroll, showWinner)
	end
end
--//
