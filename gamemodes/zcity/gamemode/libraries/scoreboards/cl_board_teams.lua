-- Scoreboards of the team modes. The teams are the ones from cl_mode_themes.lua.
local ui = zb.BoardUI
local S, Rect, Text = ui.S, ui.Rect, ui.Text
local left, center, right = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT

local function Ping(ply) return tostring(ply:Ping() or 0) end

-- Returns the players of both teams, and everybody else together with the spectators.
local function Split(b)
	local teams, others = {[0] = {}, [1] = {}}, {}

	for _, ply in ipairs(b.players) do table.insert(teams[ply:Team()] or others, ply) end
	for _, ply in ipairs(b.watchers) do others[#others + 1] = ply end

	return teams[0], teams[1], others
end

local function Team(index)
	local info = hg.MenuTheme.teams[index]

	return info.color, info.key
end

local function Lighter(color, mul)
	return Color(math.min(255, color.r * mul), math.min(255, color.g * mul), math.min(255, color.b * mul))
end

--\\ Team deathmatch: two squads face each other
do
	zb.Boards.tdm = {wide = 0.82, tall = 0.82, build = function(b)
		local red, blue, others = Split(b)
		local chips = ui.ChipsTall()
		local middle = S(150)
		local sideW = math.floor((b.w - middle) / 2)
		local headTall = S(92)
		local listY, listH = b.y + headTall + b.gap, b.h - headTall - chips - b.gap * 3
		local count, teamFont, name, number = ui.Font("impact", 74), ui.Font("bold", 34), ui.Font("bold", 24), ui.Font("main", 22)
		local slant = S(46)
		local rightX = b.x + b.w - sideW
		local heads = {
			ui.Poly(b.x, b.y, b.x + sideW, b.y, b.x + sideW - slant, b.y + headTall, b.x, b.y + headTall),
			ui.Poly(rightX, b.y, b.x + b.w, b.y, b.x + b.w, b.y + headTall, rightX + slant, b.y + headTall),
		}

		local function Squad(list, index, x)
			local color = Team(index)
			local bright = Lighter(color, 1.5)
			local flip = index == 1

			ui.Rows(b, x, listY, sideW, listH, list, {tall = 58, min = 300}, function(scroll, ply, rowX, y, w, h)
				local cut = math.floor(h * 0.45)
				local shape = flip and ui.Poly(cut, 0, w, 0, w, h, 0, h) or ui.Poly(0, 0, w - cut, 0, w, h, 0, h)
				local icon = math.max(12, S(18))

				local row = ui.Tile(b, scroll, ply, rowX, y, w, h, function(_, tall, target, self)
					ui.Fill(shape, self:IsHovered() and bright or color)
					Rect(flip and w - S(5) or 0, 0, S(5), tall, bright)
					Text(target:Name(), name, flip and w - h - S(14) or h + S(14), tall / 2, color_white, flip and right or left, center, w - h - cut - icon - S(100))
					Text(Ping(target), number, flip and cut + S(12) or w - cut - S(12), tall / 2, color_white, flip and left or right, center)
				end)
				ui.Avatar(row, ply, flip and w - h - S(2) or S(8), 3, h - 6)
				ui.Sound(row, flip and cut + S(62) or w - cut - S(62) - icon, (h - icon) / 2, icon)
			end)
		end

		Squad(red, 0, b.x)
		Squad(blue, 1, rightX)
		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, others, {bar = Color(6, 10, 16, 230)})

		b.Paint = function(w)
			local redColor, redName = Team(0)
			local blueColor, blueName = Team(1)
			local lineX = w / 2

			ui.Header(b, center, "impact")
			ui.Info(b, left)
			ui.Fill(heads[1], redColor)
			ui.Fill(heads[2], blueColor)
			Text(hg.L(redName), teamFont, b.x + S(22), b.y + headTall / 2, color_white, left, center, sideW - S(200))
			Text(#red, count, b.x + sideW - slant - S(16), b.y + headTall / 2, color_white, right, center)
			Text(hg.L(blueName), teamFont, b.x + b.w - S(22), b.y + headTall / 2, color_white, right, center, sideW - S(200))
			Text(#blue, count, rightX + slant + S(16), b.y + headTall / 2, color_white, left, center)
			Rect(lineX - 1, b.y + headTall + S(10), 2, listH * 0.5 - S(50), hg.MenuTheme.line)
			Rect(lineX - 1, listY + listH * 0.5 + S(40), 2, listH * 0.5 - S(50), hg.MenuTheme.line)
			Text("VS", ui.Font("impact", 76), lineX, listY + listH / 2 - S(4), hg.MenuTheme.accent, center, center)
			DrawChips()
		end
	end}
end
--//

--\\ Counter-Strike: one table under the other
do
	local line, dark, head = Color(255, 255, 255, 14), Color(8, 10, 11, 225), Color(255, 255, 255, 130)

	zb.Boards.cstrike = {wide = 0.62, tall = 0.88, build = function(b)
		local terrorists, counters, others = Split(b)
		local chips = ui.ChipsTall()
		local blockH = math.floor((b.h - chips - b.gap * 3) / 2)
		local flagW = S(190)
		local headTall = S(30)
		local count, name, small = ui.Font("bold", 84), ui.Font("main", 24), ui.Font("main", 18)
		local tables = {{list = counters, team = 1, y = b.y}, {list = terrorists, team = 0, y = b.y + blockH + b.gap}}

		for _, block in ipairs(tables) do
			local color = Team(block.team)
			local bright = Lighter(color, 2.5)

			ui.Rows(b, b.x + flagW + b.gap, block.y + headTall, b.w - flagW - b.gap * 2, blockH - headTall - S(6), block.list, {tall = 42, min = 330, gap = 2}, function(scroll, ply, x, y, w, h, i)
				local icon = math.max(12, S(18))
				local row = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
					if self:IsHovered() or i % 2 == 0 then Rect(0, 0, wide, tall, self:IsHovered() and hg.MenuTheme.mark or line) end
					Text(target:Name(), name, tall + S(14), tall / 2, target == LocalPlayer() and color_white or bright, left, center, wide - tall - icon - S(130))
					Text(Ping(target), name, wide - S(12), tall / 2, color_white, right, center)
				end)
				ui.Avatar(row, ply, S(4), 2, h - 4)
				ui.Sound(row, w - S(84) - icon, (h - icon) / 2, icon)
			end)
		end

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, others, {bar = dark})

		b.Paint = function()
			ui.Header(b, left, "bold")
			ui.Info(b, right)

			for _, block in ipairs(tables) do
				local color, key = Team(block.team)
				local y = block.y

				Rect(b.x, y, b.w, blockH, dark)
				Rect(b.x, y, flagW, blockH, color)
				Rect(b.x, y, b.w, S(4), Lighter(color, 1.9))
				Text(#block.list, count, b.x + flagW / 2, y + blockH / 2 - S(16), color_white, center, center)
				Text(hg.L(key), ui.Font("bold", 22), b.x + flagW / 2, y + blockH / 2 + S(40), color_white, center, center, flagW - S(12))
				Text(ui.Label(b, "players"), small, b.x + flagW + b.gap + S(14), y + S(9), head)
				Text(hg.L("mode-themes.latency"), small, b.x + b.w - b.gap - S(12), y + S(9), head, right)
			end

			DrawChips()
		end
	end}
end
--//

--\\ Riot: protest signs against riot shields
do
	local cardboard, cardHover, stick, ink = Color(204, 190, 160), Color(232, 220, 194), Color(120, 84, 50), Color(120, 24, 14)
	local shield, shieldHover, shieldEdge, visor = Color(26, 42, 88), Color(44, 68, 130), Color(130, 160, 220), Color(170, 200, 235, 60)
	local white, tapeRed = Color(235, 235, 235), Color(200, 36, 30)

	zb.Boards.riot = {wide = 0.84, tall = 0.84, build = function(b)
		local rioters, police, others = Split(b)
		local chips = ui.ChipsTall()
		local tape = S(26)
		local sideW = math.floor((b.w - tape) / 2) - b.gap
		local headTall = S(54)
		local listY, listH = b.y + headTall, b.h - headTall - chips - b.gap * 2
		local tapeX = b.x + b.w / 2 - tape / 2
		local name, small, heading = ui.Font("bold", 19), ui.Font("main", 16), ui.Font("impact", 38)
		local stripes = {}

		local tapeH = math.floor((listH + headTall) / (tape * 2)) * tape * 2
		for y = 0, tapeH - tape * 2, tape * 2 do
			stripes[#stripes + 1] = ui.Poly(tapeX, b.y + y + tape, tapeX + tape, b.y + y, tapeX + tape, b.y + y + tape, tapeX, b.y + y + tape * 2)
		end

		ui.Grid(b, b.x + b.gap, listY, sideW - b.gap, listH, rioters, {ratio = 1.34, min = 100, max = 172, gap = S(14), top = true}, function(scroll, ply, x, y, w, h, i)
			local signH = math.floor(h * 0.84)
			local pad = S(9)
			local textTall = ui.Tall(name)
			local photo = math.min(w - pad * 2, signH - textTall - pad * 2.5)
			local icon = math.max(12, S(16))

			local sign = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				Rect(wide / 2 - S(6), signH, S(12), tall - signH, stick)
				Rect(0, 0, wide, signH, self:IsHovered() and cardHover or cardboard)
				ui.Outline(0, 0, wide, signH, ink, math.max(2, S(3)))
				Text(target:Name(), name, wide / 2, signH - pad / 2 - textTall / 2, ink, center, center, wide - pad * 2)
				Text(Ping(target), small, wide / 2 + S(16), (signH + tall) / 2, white, left, center)
			end)
			ui.Avatar(sign, ply, (w - photo) / 2, pad, photo)
			ui.Sound(sign, w / 2 - S(16) - icon, (signH + h - icon) / 2, icon)
		end)

		ui.Grid(b, tapeX + tape + b.gap, listY, sideW - b.gap, listH, police, {ratio = 1.34, min = 100, max = 172, gap = S(14), top = true}, function(scroll, ply, x, y, w, h)
			local r = S(16)
			local shape = ui.Poly(r, 0, w - r, 0, w, r, w, h * 0.78, w * 0.8, h, w * 0.2, h, 0, h * 0.78, 0, r)
			local e = math.max(2, S(4))
			local inner = ui.Poly(r, e, w - r, e, w - e, r, w - e, h * 0.77, w * 0.79, h - e, w * 0.21, h - e, e, h * 0.77, e, r)
			local pad = S(14)
			local textTall = ui.Tall(name)
			local photo = math.min(w - pad * 2, h - textTall * 2 - pad * 2.6)
			local icon = math.max(12, S(16))
			local bottom = pad + photo + S(6)

			local tile = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				ui.Fill(shape, shieldEdge)
				ui.Fill(inner, self:IsHovered() and shieldHover or shield)
				Rect(pad - 3, pad - 3, wide - pad * 2 + 6, photo + 6, visor)
				Text(target:Name(), name, wide / 2, bottom, white, center, nil, wide - pad * 1.6)
				Text(Ping(target), small, wide / 2 + S(6), bottom + textTall + S(2), shieldEdge)
			end)
			ui.Avatar(tile, ply, (w - photo) / 2, pad, photo)
			ui.Sound(tile, w / 2 - S(6) - icon, bottom + textTall + S(2), icon)
		end)

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, others, {bar = Color(8, 9, 18, 235)})

		b.Paint = function()
			local _, redName = Team(0)
			local _, blueName = Team(1)

			ui.Header(b, center, "impact", white)
			ui.Info(b, left)
			Rect(tapeX, b.y, tape, tapeH, white)
			for _, stripe in ipairs(stripes) do ui.Fill(stripe, tapeRed) end
			Text(hg.L(redName) .. "  " .. #rioters, heading, tapeX - b.gap * 2, b.y, hg.MenuTheme.accent2, right, nil, sideW)
			Text(#police .. "  " .. hg.L(blueName), heading, tapeX + tape + b.gap * 2, b.y, hg.MenuTheme.accent, left, nil, sideW)
			DrawChips()
		end
	end}
end
--//

--\\ Gang wars: tags sprayed on a brick wall. SWAT gets its own strip when it shows up.
do
	local wall, mortar = Color(58, 34, 34, 215), Color(26, 16, 18, 190)
	local swat = Color(24, 40, 92)

	zb.Boards.gwars = {wide = 0.8, tall = 0.86, build = function(b)
		local bloodz, groove, rest = Split(b)
		local units, others = {}, {}
		for _, ply in ipairs(rest) do table.insert(ply:Team() == 2 and units or others, ply) end

		local chips = ui.ChipsTall()
		local bottom = chips + (#units > 0 and chips + b.gap or 0)
		local wallH = b.h - bottom - b.gap
		local halfW = b.w / 2
		local tagTall = S(92)
		local name, number, tag = ui.Font("impact", 30), ui.Font("main", 20), ui.Font("impact", 68)
		local brickH, brickW = S(24), S(72)

		local function Gang(list, index, x)
			local color = Team(index)
			local flip = index == 1
			local step = S(30)
			local listW = halfW - b.gap * 3

			ui.Rows(b, x + b.gap * 1.5, b.y + tagTall, listW, wallH - tagTall - b.gap, list, {tall = 54, min = 330, gap = S(9)}, function(scroll, ply, rowX, y, w, h, i)
				-- Every other name is moved a little, nobody sprays in a straight line.
				local move = i % 2 == 0 and step or 0
				local icon = math.max(12, S(18))
				local wide = w - step

				local row = ui.Tile(b, scroll, ply, rowX + (flip and step - move or move), y, wide, h, function(_, tall, target, self)
					Rect(0, S(3), wide, tall - S(9), ColorAlpha(color, self:IsHovered() and 255 or 205))
					for drip = 1, 5 do Rect(wide * (drip * 0.618 % 1), tall - S(6), S(3), S(6) * (drip * 0.414 % 1), color) end
					Text(target:Name(), name, tall + S(12) + 2, tall / 2 - S(1), color_black, left, center, wide - tall - icon - S(96))
					Text(target:Name(), name, tall + S(12), tall / 2 - S(3), color_white, left, center, wide - tall - icon - S(96))
					Text(Ping(target), number, wide - S(10), tall / 2 - S(3), color_white, right, center)
				end)
				ui.Avatar(row, ply, S(6), S(3), h - S(9))
				ui.Sound(row, wide - S(62) - icon, (h - icon) / 2 - S(3), icon)
			end)
		end

		Gang(bloodz, 0, b.x)
		Gang(groove, 1, b.x + halfW)

		local DrawUnits = #units > 0 and ui.Chips(b, b.x, b.y + b.h - chips * 2 - b.gap, b.w, chips, units, {bar = swat, title = color_white, chip = Color(50, 74, 150), label = hg.L("gm-core.role_swat")})
		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, others, {bar = Color(14, 8, 18, 235)})

		local function DrawTag(index, count, x)
			local color, key = Team(index)
			local bright = Lighter(color, 2)
			local text = hg.L(key) .. " x" .. count

			Text(text, tag, x + 3, b.y + tagTall / 2 + 3, color_black, center, center, halfW - S(40))
			local textW = Text(text, tag, x, b.y + tagTall / 2, bright, center, center, halfW - S(40))
			for drip = 1, 6 do
				local seed = drip * 0.618 % 1
				Rect(x - textW / 2 + textW * seed, b.y + tagTall * 0.72, S(4), S(8) + S(22) * (drip * 0.414 % 1), bright)
			end
		end

		b.Paint = function()
			ui.Header(b, center, "impact")
			ui.Info(b, left)

			Rect(b.x, b.y, b.w, wallH, wall)
			surface.SetDrawColor(mortar)
			for row = 0, math.floor(wallH / brickH) do
				local y = b.y + row * brickH
				local tall = math.min(brickH, b.y + wallH - y)
				surface.DrawRect(b.x, y, b.w, 2)
				for x = row % 2 * brickW / 2, b.w - 2, brickW do surface.DrawRect(b.x + x, y, 2, tall) end
			end

			DrawTag(0, #bloodz, b.x + halfW / 2)
			DrawTag(1, #groove, b.x + halfW * 1.5)
			if DrawUnits then DrawUnits() end
			DrawChips()
		end
	end}
end
--//

--\\ Half-Life 2 deathmatch: resistance radio against a Combine terminal
do
	local screen, scan = Color(2, 12, 16, 235), Color(60, 215, 225, 12)
	local rebel, rebelDark, rebelScreen, rebelMark = Color(255, 160, 50), Color(70, 38, 10, 220), Color(22, 14, 6, 235), Color(255, 160, 50, 18)

	zb.Boards.hl2dm = {wide = 0.82, tall = 0.84, build = function(b)
		local rebels, combine, others = Split(b)
		local chips = ui.ChipsTall()
		local halfW = math.floor((b.w - b.gap * 2) / 2)
		local paneH = b.h - chips - b.gap * 2
		local headTall = S(66)
		local mono, small, lambda = ui.Font("mono", 22), ui.Font("mono", 17), ui.Font("serif", 420)
		local sign, name, number = ui.Font("serif", 32), ui.Font("bold", 23), ui.Font("main", 22)
		local codeTall = ui.Tall(mono) + ui.Tall(small)
		local rightX = b.x + halfW + b.gap * 2
		local cyan = hg.MenuTheme.accent
		local faded = ColorAlpha(cyan, 170)

		ui.Rows(b, b.x + b.gap, b.y + headTall, halfW - b.gap * 2, paneH - headTall - b.gap, rebels, {tall = 54, min = 330}, function(scroll, ply, x, y, w, h)
			local icon = math.max(12, S(18))
			local row = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				Rect(0, 0, wide, tall, self:IsHovered() and ColorAlpha(rebel, 90) or rebelDark)
				Rect(0, 0, S(4), tall, rebel)
				Text("λ", sign, S(24), tall / 2, rebel, center, center)
				Text(target:Name(), name, tall + S(54), tall / 2, color_white, left, center, wide - tall - icon - S(160))
				Text(Ping(target), number, wide - S(12), tall / 2, rebel, right, center)
			end)
			ui.Avatar(row, ply, S(44), 3, h - 6)
			ui.Sound(row, w - S(76) - icon, (h - icon) / 2, icon)
		end)

		ui.Rows(b, rightX + b.gap, b.y + headTall, halfW - b.gap * 2, paneH - headTall - b.gap, combine, {tall = 54, min = 330}, function(scroll, ply, x, y, w, h, i)
			local icon = math.max(12, S(18))
			local code = string.format("C17:%02d.%02d", i, (i * 37 + 11) % 100)
			local row = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				ui.Outline(0, 0, wide, tall, self:IsHovered() and cyan or hg.MenuTheme.line)
				if self:IsHovered() then Rect(0, 0, wide, tall, hg.MenuTheme.mark) end
				-- A crowded team has no space for the unit code
				if tall >= codeTall then Text(code, small, tall + S(10), S(5), faded) end
				Text("> " .. target:Name(), mono, tall + S(10), tall >= codeTall and tall - S(4) or tall / 2, color_white, left, tall >= codeTall and TEXT_ALIGN_BOTTOM or center, wide - tall - icon - S(110))
				Text(Ping(target) .. "ms", small, wide - S(10), tall / 2, cyan, right, center)
			end)
			ui.Avatar(row, ply, 3, 3, h - 6)
			ui.Sound(row, w - S(78) - icon, (h - icon) / 2, icon)
		end)

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, others, {bar = screen, face = "mono"})

		b.Paint = function()
			local _, rebelName = Team(0)
			local _, combineName = Team(1)
			local cursor = CurTime() % 1 < 0.5 and "_" or ""

			ui.Header(b, left, "mono", cyan)
			ui.Info(b, right, cyan, "mono")

			Rect(b.x, b.y, halfW, paneH, rebelScreen)
			Text("λ", lambda, b.x + halfW / 2, b.y + paneH / 2, rebelMark, center, center)
			ui.Outline(b.x, b.y, halfW, paneH, ColorAlpha(rebel, 120), 2)
			Text(hg.L(rebelName) .. " (" .. #rebels .. ")", ui.Font("bold", 34), b.x + b.gap * 2, b.y + headTall / 2, rebel, left, center, halfW - S(40))

			Rect(rightX, b.y, halfW, paneH, screen)
			surface.SetDrawColor(scan)
			for y = 0, paneH - 2, S(6) do surface.DrawRect(rightX, b.y + y, halfW, 1) end
			surface.DrawRect(rightX, b.y + CurTime() * 0.15 % 1 * (paneH - S(40)), halfW, S(40))
			ui.Outline(rightX, b.y, halfW, paneH, ColorAlpha(cyan, 160), 2)
			Text("//" .. hg.L(combineName) .. " [" .. #combine .. "]" .. cursor, ui.Font("mono", 32), rightX + b.gap * 2, b.y + headTall / 2, cyan, left, center, halfW - S(40))
			DrawChips()
		end
	end}
end
--//

--\\ Crisis response: the operation file. It does not say who is a suspect.
do
	local paper, paperAlt, ink, grid = Color(208, 212, 214), Color(192, 197, 201), Color(24, 28, 36), Color(60, 100, 190, 26)
	local board, stamp, metal = Color(16, 22, 40, 235), Color(190, 24, 28), Color(90, 96, 104)

	zb.Boards.criresp = {wide = 0.8, tall = 0.86, build = function(b)
		local sideW = S(400)
		local tableW = b.w - sideW - b.gap
		local headTall, clip = S(44), S(18)
		local mono, bold = ui.Font("mono", 21), ui.Font("mono", 24)
		local tableY = b.y + clip
		local sideX = b.x + tableW + b.gap
		local briefH = math.floor(b.h * 0.4)

		ui.Rows(b, b.x + b.gap, tableY + headTall + S(4), tableW - b.gap * 2, b.h - clip - headTall - b.gap, b.players, {tall = 46, min = 440, gap = 0}, function(scroll, ply, x, y, w, h, i)
			local icon = math.max(12, S(18))
			local row = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				Rect(0, 0, wide, tall, self:IsHovered() and color_white or i % 2 == 0 and paperAlt or paper)
				Rect(0, tall - 1, wide, 1, ColorAlpha(ink, 60))
				Text(string.format("%02d", i), mono, S(28), tall / 2, stamp, center, center)
				Text(target:Name(), mono, tall + S(64), tall / 2, ink, left, center, wide - tall - icon - S(170))
				Text(Ping(target), mono, wide - S(12), tall / 2, ink, right, center)
			end)
			ui.Avatar(row, ply, S(54), 2, h - 4)
			ui.Sound(row, w - S(76) - icon, (h - icon) / 2, icon)
		end)

		local watchY = b.y + briefH + b.gap
		ui.List(b, sideX + b.gap, watchY + S(48), sideW - b.gap * 2, b.h - briefH - b.gap - S(56), b.watchers, {text = color_white, row = Color(255, 255, 255, 12), face = "mono"})

		b.Paint = function()
			ui.Header(b, left, "mono", color_white)
			ui.Info(b, right, nil, "mono")

			Rect(b.x, tableY, tableW, b.h - clip, paper)
			Rect(b.x + tableW / 2 - S(80), b.y, S(160), clip + S(8), metal)
			Rect(b.x + b.gap, tableY + headTall, tableW - b.gap * 2, 2, ink)
			Text(ui.Label(b, "players") .. " (" .. #b.players .. ")", bold, b.x + b.gap * 2, tableY + headTall / 2 + S(4), ink, left, center)
			Text(hg.L("mode-themes.latency"), mono, b.x + tableW - b.gap * 2, tableY + headTall / 2 + S(4), ink, right, center)

			Rect(sideX, b.y, sideW, briefH, board)
			surface.SetDrawColor(grid)
			for x = S(24), sideW, S(24) do surface.DrawRect(sideX + x, b.y, 1, briefH) end
			for y = S(24), briefH, S(24) do surface.DrawRect(sideX, b.y + y, sideW, 1) end
			ui.Outline(sideX, b.y, sideW, briefH, ColorAlpha(hg.MenuTheme.accent2, 150), 2)
			Text(hg.L("mode-themes.target_area"), mono, sideX + S(18), b.y + S(16), ColorAlpha(color_white, 150))
			Text(game.GetMap(), bold, sideX + S(18), b.y + S(16) + ui.Tall(mono), color_white, nil, nil, sideW - S(36))
			Text(hg.L("mode-themes.operation_time"), mono, sideX + S(18), b.y + S(92), ColorAlpha(color_white, 150))
			Text(ui.Elapsed(), ui.Font("mono", 58), sideX + S(18), b.y + S(92) + ui.Tall(mono), color_white)

			local font = ui.Font("mono", 30)
			surface.SetFont(font)
			local text = hg.L("mode-themes.secret")
			local stampW = surface.GetTextSize(text) + S(28)
			local stampH = ui.Tall(font) + S(12)
			ui.Outline(sideX + sideW - stampW - S(18), b.y + briefH - stampH - S(18), stampW, stampH, stamp, math.max(2, S(4)))
			Text(text, font, sideX + sideW - stampW / 2 - S(18), b.y + briefH - stampH / 2 - S(18), stamp, center, center)

			Rect(sideX, watchY, sideW, b.h - briefH - b.gap, board)
			ui.Outline(sideX, watchY, sideW, b.h - briefH - b.gap, ColorAlpha(hg.MenuTheme.accent2, 150), 2)
			Text(ui.Label(b, "watchers"), bold, sideX + S(18), watchY + S(12), hg.MenuTheme.accent, nil, nil, sideW - S(36))
			if #b.watchers == 0 then Text(hg.L("mode-themes.nobody"), mono, sideX + S(18), watchY + S(50), ColorAlpha(color_white, 120)) end
		end
	end}
end
--//
