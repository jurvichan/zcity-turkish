-- Homicide scoreboards, one per round type. Every player tile looks the same on purpose.
local ui = zb.BoardUI
local S, Rect, Text = ui.S, ui.Rect, ui.Text
local center, right = TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT

local function Ping(ply) return tostring(ply:Ping() or 0) end

--\\ Standard: suspects pinned on the detective's board
do
	local paper, paperEdge, ink = Color(222, 214, 196), Color(180, 170, 148), Color(38, 30, 26)
	local cork, corkEdge = Color(58, 40, 27, 235), Color(98, 68, 44)
	local folder, note, noteLine = Color(196, 170, 122), Color(212, 196, 138), Color(120, 100, 60, 70)
	local pin, thread, shade = Color(205, 25, 30), Color(190, 20, 25, 170), Color(0, 0, 0, 110)

	zb.Boards.hmcd_standard = {wide = 0.8, tall = 0.86, build = function(b)
		local mono, heading = ui.Font("mono", 19), ui.Font("mono", 26)
		local sideW = S(330)
		local boardW = b.w - sideW - b.gap
		local headTall = ui.Tall(heading) + b.gap * 2
		local titleFont = ui.Font("mono", 46)
		local tabW, tabH = S(560), b.y - b.gap * 0.5
		local tab = ui.Poly(b.gap, b.gap, b.gap + tabW - S(50), b.gap, b.gap + tabW, tabH, b.gap, tabH)
		local pins = {}

		local cards = ui.Grid(b, b.x + b.gap, b.y + headTall, boardW - b.gap * 2, b.h - headTall - b.gap, b.players, {ratio = 1.32, min = 104, max = 206, gap = S(20)}, function(scroll, ply, x, y, w, h, i)
			local drop = i % 2 == 0 and S(10) or 0
			local pad = math.floor(w * 0.08)
			local photo = math.min(w - pad * 2, h - drop - pad * 1.4 - ui.Tall(mono) * 2)
			local photoX = math.floor((w - photo) / 2)
			local pinSize = math.max(3, S(6))
			local pinTop, pinDot = ui.Disc(w / 2, pinSize + 1, pinSize, 16), ui.Disc(w / 2 - 1, pinSize - 1, pinSize * 0.35, 8)
			local textY = pad + photo + (h - drop - pad - photo) * 0.3
			local pingY = pad + photo + (h - drop - pad - photo) * 0.74

			local card = ui.Tile(b, scroll, ply, x, y + drop, w, h - drop, function(wide, tall, target, self)
				Rect(0, 0, wide, tall, self:IsHovered() and color_white or paper)
				ui.Outline(0, 0, wide, tall, paperEdge)
				Rect(photoX - 2, pad - 2, photo + 4, photo + 4, ink)
				Text(target:Name(), mono, wide / 2, textY, ink, center, center, wide - 8)
				ui.PingBars(pad, pingY - S(7), S(14), target, ink)
				Text(Ping(target), mono, wide - pad, pingY, ink, right, center)
			end)
			ui.Avatar(card, ply, photoX, pad, photo)
			ui.Sound(card, w / 2 - S(8), pingY - S(8), math.max(12, S(16)))
			card.PaintOver = function()
				ui.Fill(pinTop, pin)
				ui.Fill(pinDot, color_white)
			end

			pins[i] = {x = x + w / 2, y = y + drop + pinSize, row = y}
		end)

		local threads = {}
		for i = 2, #pins do
			local from, to = pins[i - 1], pins[i]
			if from.row == to.row then threads[#threads + 1] = ui.Bar(from.x, from.y, to.x, to.y, 2) end
		end

		cards:GetCanvas().PaintOver = function()
			for _, line in ipairs(threads) do ui.Fill(line, thread) end
		end

		local sideX = b.x + boardW + b.gap
		local _, rowTall = ui.List(b, sideX + S(30), b.y + headTall + b.gap, sideW - S(40), b.h - headTall - b.gap * 2, b.watchers, {text = ink, face = "mono", gap = 0})

		b.Paint = function(w)
			ui.Fill(tab, folder)
			Rect(b.gap, tabH, w - b.gap * 2, S(3), folder)
			Text(ui.Label(b, "title"), titleFont, b.gap + S(22), (b.gap + tabH) / 2, ink, nil, center, tabW - S(80))

			local small = ui.Font("mono", 21)
			local infoX, infoW = b.gap + tabW + S(16), w - tabW - b.sideW - S(40)
			Text(GetHostName(), small, infoX, b.gap, ColorAlpha(color_white, 150), nil, nil, infoW)
			Text(zb.GetModeTitle(), ui.Font("mono", 28), infoX, b.gap + ui.Tall(small), hg.MenuTheme.title, nil, nil, infoW)
			Text(zb.GetModeSlogan(), small, infoX, b.gap + ui.Tall(small) + ui.Tall(ui.Font("mono", 28)), hg.MenuTheme.accent, nil, nil, infoW)
			ui.Info(b, right, nil, "mono")

			Rect(b.x, b.y, boardW, b.h, cork)
			ui.Outline(b.x, b.y, boardW, b.h, corkEdge, math.max(2, S(6)))
			Text(ui.Label(b, "players") .. " (" .. #b.players .. ")", heading, b.x + b.gap * 2, b.y + b.gap, paper)

			Rect(sideX + S(5), b.y + S(5), sideW - S(5), b.h - S(5), shade)
			Rect(sideX, b.y, sideW - S(5), b.h - S(5), note)
			for y = b.y + headTall + b.gap + rowTall, b.y + b.h - S(20), rowTall do Rect(sideX, y, sideW - S(5), 1, noteLine) end
			Rect(sideX + S(24), b.y, 2, b.h - S(5), thread)
			Text(ui.Label(b, "watchers"), heading, sideX + S(38), b.y + b.gap, ink, nil, nil, sideW - S(50))
			if #b.watchers == 0 then Text(hg.L("mode-themes.nobody"), mono, sideX + S(38), b.y + headTall + b.gap * 2, ink) end
		end
	end}
end
--//

--\\ State of emergency: the registry on the emergency broadcast
do
	local black, rowColor, rowAlt = Color(14, 13, 8, 240), Color(44, 40, 18, 230), Color(34, 31, 15, 230)
	local band = Color(12, 11, 6)

	zb.Boards.hmcd_soe = {wide = 0.8, tall = 0.84, build = function(b)
		local yellow = hg.MenuTheme.accent
		local chips = ui.ChipsTall()
		local listY = b.y + S(24)
		local name, number = ui.Font("main", 25), ui.Font("mono", 23)
		local stripes = {}

		for x = 0, b.frame:GetWide() + S(60), S(56) do
			stripes[#stripes + 1] = ui.Poly(x - S(28), b.y, x, b.y, x - S(14), b.y + S(14), x - S(42), b.y + S(14))
		end

		ui.Rows(b, b.x + b.gap, listY, b.w - b.gap * 2, b.h - chips - S(24) - b.gap, b.players, {tall = 50, min = 430, columns = 2}, function(scroll, ply, x, y, w, h, i)
			local icon = math.max(12, S(18))
			local boxW = S(74)
			local row = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				Rect(0, 0, wide, tall, self:IsHovered() and hg.MenuTheme.hover or i % 2 == 0 and rowAlt or rowColor)
				Rect(0, 0, boxW, tall, yellow)
				Text(string.format("%03d", i), number, boxW / 2, tall / 2, band, center, center)
				Text(target:Name(), name, boxW + tall + S(12), tall / 2, color_white, nil, center, wide - boxW - tall - icon - S(120))
				Text(Ping(target), number, wide - S(12), tall / 2, yellow, right, center)
				Rect(boxW, tall - 1, wide - boxW, 1, hg.MenuTheme.line)
			end)
			ui.Avatar(row, ply, boxW + S(3), 3, h - 6)
			ui.Sound(row, w - S(76) - icon, (h - icon) / 2, icon)
		end)

		local DrawChips = ui.Chips(b, 0, b.y + b.h - chips, b.frame:GetWide(), chips, b.watchers, {bar = yellow, title = band, text = color_white, chip = band})

		b.Paint = function(w)
			Rect(0, ScreenScale(3), w, b.y + S(14) - ScreenScale(3), black)
			for _, stripe in ipairs(stripes) do ui.Fill(stripe, yellow) end
			ui.Header(b, center, "bold", yellow)
			ui.Info(b, TEXT_ALIGN_LEFT, yellow, "mono")
			DrawChips()
		end
	end}
end
--//

--\\ Wild West: wanted posters
do
	local paper, paperHover, edge, ink = Color(205, 172, 118), Color(225, 194, 142), Color(120, 84, 46), Color(52, 30, 16)
	local wood, woodDark, nail = Color(74, 48, 27), Color(48, 30, 17), Color(30, 24, 20)

	zb.Boards.hmcd_wildwest = {wide = 0.8, tall = 0.87, build = function(b)
		local chips = ui.ChipsTall()
		local name, small = ui.Font("serif", 21), ui.Font("serif", 16)
		local middle = b.frame:GetWide() / 2
		local diamonds = {}

		for _, side in ipairs({-1, 1}) do
			local x, y = middle + side * S(330), b.y - S(8)
			diamonds[#diamonds + 1] = ui.Poly(x, y - S(6), x + S(6), y, x, y + S(6), x - S(6), y)
		end

		ui.Grid(b, b.x + b.gap, b.y + b.gap * 2, b.w - b.gap * 2, b.h - chips - b.gap * 4, b.players, {ratio = 1.34, min = 122, max = 230, gap = S(18)}, function(scroll, ply, x, y, w, h)
			local wanted = ui.Font("serif", w < S(175) and 19 or 27)
			local pad = math.floor(w * 0.07)
			local top = ui.Tall(wanted) + pad
			local bottom = ui.Tall(name) + ui.Tall(small) + pad + S(4)
			local photo = math.min(w - pad * 4, h - top - bottom - S(8))
			local photoX = math.floor((w - photo) / 2)

			local poster = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				Rect(0, 0, wide, tall, self:IsHovered() and paperHover or paper)
				ui.Outline(0, 0, wide, tall, edge, 2)
				ui.Outline(pad / 2, pad / 2, wide - pad, tall - pad, edge)
				Text(hg.L("mode-themes.wanted"), wanted, wide / 2, pad * 0.7, ink, center, nil, wide - pad * 2)
				Rect(photoX - 3, top - 3, photo + 6, photo + 6, ink)
				Text(target:Name(), name, wide / 2, tall - bottom, ink, center, nil, wide - pad * 2)
				Text(hg.L("mode-themes.ping", target:Ping() or 0), small, pad * 1.3, tall - pad - ui.Tall(small), ink)

				for _, nailX in ipairs({4, wide - 8}) do Rect(nailX, 4, 4, 4, nail) end
			end)
			ui.Avatar(poster, ply, photoX, top, photo)
			local icon = math.max(12, S(16))
			ui.Sound(poster, w - pad * 1.3 - icon, h - pad - icon, icon)
		end)

		local signY = b.y + b.h - chips
		local DrawChips = ui.Chips(b, b.x, signY, b.w, chips, b.watchers, {bar = wood, title = paper, text = color_white, chip = woodDark, face = "serif"})

		b.Paint = function(w)
			ui.Header(b, center, "serif", hg.MenuTheme.accent, paperHover)
			ui.Info(b, TEXT_ALIGN_LEFT, paperHover, "serif")
			Rect(middle - S(310), b.y - S(9), S(620), 2, hg.MenuTheme.line)
			for _, diamond in ipairs(diamonds) do ui.Fill(diamond, hg.MenuTheme.accent) end
			DrawChips()
			ui.Outline(b.x, signY, b.w, chips, woodDark, math.max(2, S(4)))
		end
	end}
end
--//

--\\ Gun free zone: visitor badges at the security desk
do
	local card, cardHover, blue, ink = Color(214, 226, 234), color_white, Color(28, 98, 150), Color(20, 34, 48)
	local slot, monitor, live = Color(12, 24, 34), Color(6, 12, 18, 235), Color(235, 50, 50)

	zb.Boards.hmcd_gunfreezone = {wide = 0.8, tall = 0.84, build = function(b)
		local name, small, heading = ui.Font("bold", 21), ui.Font("main", 16), ui.Font("bold", 24)
		local sideW = S(330)
		local gridW = b.w - sideW - b.gap
		local headTall = ui.Tall(heading) + b.gap
		local signR = (b.y - b.gap * 2) / 2
		local signX, signY = b.gap * 2 + signR, b.gap + signR
		local ring, hole = ui.Disc(signX, signY, signR), ui.Disc(signX, signY, signR * 0.8)
		local d = signR * 0.6
		local slash = ui.Poly(signX - d - signR * 0.07, signY - d + signR * 0.07, signX - d + signR * 0.07, signY - d - signR * 0.07, signX + d + signR * 0.07, signY + d - signR * 0.07, signX + d - signR * 0.07, signY + d + signR * 0.07)

		ui.Grid(b, b.x, b.y + headTall, gridW, b.h - headTall, b.players, {ratio = 0.46, min = 224, max = 350, gap = S(14), left = true, top = true}, function(scroll, ply, x, y, w, h, i)
			local band = math.floor(h * 0.27)
			local photo = h - band - S(16)
			local textX = photo + S(18)
			local icon = math.max(12, S(16))

			local badge = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				Rect(0, 0, wide, tall, self:IsHovered() and cardHover or card)
				Rect(0, 0, wide, band, blue)
				Rect(wide / 2 - S(20), band * 0.32, S(40), band * 0.36, slot)
				Text(hg.L("mode-themes.visitor"), small, S(8), band / 2, color_white, nil, center, wide / 2 - S(32))
				Text(string.format("#%03d", i), small, wide - S(8), band / 2, color_white, right, center)
				Text(target:Name(), name, textX, band + S(8), ink, nil, nil, wide - textX - S(8))
				Text(hg.L("mode-themes.ping", target:Ping() or 0), small, textX, band + S(10) + ui.Tall(name), ink)

				-- Barcode
				local barX, barY = textX, tall - S(8) - tall * 0.16
				for bar = 1, 22 do
					local size = (bar * 7 + i * 3) % 3 + 1
					if barX + size > wide - icon - S(20) then break end
					Rect(barX, barY, size, tall * 0.16, ink)
					barX = barX + size + 2
				end
			end)
			ui.Avatar(badge, ply, S(8), band + S(8), photo)
			ui.Sound(badge, w - icon - S(8), h - icon - S(8), icon)
		end)

		local sideX = b.x + gridW + b.gap
		ui.List(b, sideX + b.gap, b.y + headTall + b.gap, sideW - b.gap * 2, b.h - headTall - b.gap * 2, b.watchers, {text = card, row = hg.MenuTheme.mark, face = "mono"})
		local dot = ui.Disc(sideX + sideW - S(24), b.y + b.gap + ui.Tall(heading) / 2, S(7), 16)

		b.Paint = function(w)
			ui.Fill(ring, live)
			ui.Fill(hole, card)
			Rect(signX - signR * 0.45, signY - signR * 0.25, signR * 0.9, signR * 0.24, ink)
			Rect(signX - signR * 0.4, signY - signR * 0.05, signR * 0.26, signR * 0.45, ink)
			ui.Fill(slash, live)

			ui.HeaderAt(b, signX + signR + b.gap * 2, b.gap, w - signX - signR - b.sideW - b.gap * 3)
			ui.Info(b, right)

			Text(ui.Label(b, "players") .. " (" .. #b.players .. ")", heading, b.x, b.y, color_white)
			Rect(sideX, b.y, sideW, b.h, monitor)
			ui.Outline(sideX, b.y, sideW, b.h, hg.MenuTheme.line, 2)
			Text(ui.Label(b, "watchers"), heading, sideX + b.gap, b.y + b.gap, hg.MenuTheme.accent, nil, nil, sideW - S(60))
			if CurTime() % 1.2 < 0.7 then ui.Fill(dot, live) end
			if #b.watchers == 0 then Text(hg.L("mode-themes.nobody"), small, sideX + b.gap, b.y + headTall + b.gap, card) end
		end
	end}
end
--//

--\\ Suicide lunatic: everybody stands around the bomb
do
	local bomb, bombLight, spark, digits = Color(16, 14, 14), Color(70, 62, 60), Color(255, 220, 90), Color(255, 60, 40)

	zb.Boards.hmcd_suicidelunatic = {wide = 0.7, tall = 0.9, build = function(b)
		local chips = ui.ChipsTall()
		local x, y, w, h = b.x, b.y, b.w, b.h - chips - b.gap
		local middleX, middleY = x + w / 2, y + h / 2
		local radius = S(62)
		local rings = {}

		for i = 4, 1, -1 do rings[#rings + 1] = {disc = ui.Disc(middleX, middleY, h * 0.125 * i, 60), alpha = 10 + (4 - i) * 9} end

		local round = ui.Around(b, x, y, w, h, b.players, {ratio = 1.24, min = 84, max = 118, hole = 90})

		local ball, shine = ui.Disc(middleX, middleY, radius), ui.Disc(middleX - radius * 0.38, middleY - radius * 0.38, radius * 0.16, 16)
		local clock = ui.Font("mono", 32)
		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, b.watchers, {bar = Color(20, 12, 6, 235)})

		b.Paint = function()
			local accent = hg.MenuTheme.accent

			ui.Header(b, center, "impact")
			ui.Info(b, TEXT_ALIGN_LEFT)
			for _, ring in ipairs(rings) do ui.Fill(ring.disc, ColorAlpha(accent, ring.alpha)) end

			local wave = CurTime() * 0.5 % 1
			surface.DrawCircle(middleX, middleY, h * 0.5 * wave, accent.r, accent.g, accent.b, 150 * (1 - wave))
			DrawChips()
			if not round then return end -- the grid covers the middle

			Rect(middleX - S(9), middleY - radius - S(10), S(18), S(16), bombLight)
			Rect(middleX - S(2), middleY - radius - S(26), S(4), S(18), accent)
			local size = S(8) + math.sin(CurTime() * 25) * S(3)
			Rect(middleX - size / 2, middleY - radius - S(26) - size / 2, size, size, spark)
			ui.Fill(ball, bomb)
			ui.Fill(shine, bombLight)
			Text(ui.Elapsed(), clock, middleX, middleY, digits, center, center)
		end
	end}
end
--//

--\\ Super Mario: player select in an old console game
do
	local sky, cloud, block, blockDark = Color(70, 118, 214, 235), Color(236, 244, 255), Color(222, 144, 34), Color(116, 62, 10)
	local brick, brickDark, ink = Color(178, 84, 34), Color(84, 34, 12), Color(24, 20, 40)

	zb.Boards.hmcd_supermario = {wide = 0.76, tall = 0.86, build = function(b)
		local pixel, small = ui.Font("mono", 22), ui.Font("mono", 17)
		local unit = S(20)
		local ground = unit * 2
		local chips = ui.ChipsTall()
		local chipsY = b.y + b.gap + ui.Tall(small)
		local gridY = chipsY + chips + b.gap * 2
		local w = b.frame:GetWide()

		ui.Grid(b, b.x + b.gap, gridY, b.w - b.gap * 2, b.y + b.h - ground - b.gap - gridY, b.players, {ratio = 1.26, min = 92, max = 176, gap = S(20)}, function(scroll, ply, x, y, wide, tall, i)
			local dot = math.max(2, math.floor(wide / 18))
			local photo = wide - dot * 6
			local icon = math.max(12, S(16))

			local tile = ui.Tile(b, scroll, ply, x, y, wide, tall, function(tileW, tileH, target, self)
				local hover = self:IsHovered()
				Rect(0, 0, tileW, tileW, blockDark)
				Rect(dot, dot, tileW - dot * 2, tileW - dot * 2, hover and cloud or block)
				for _, corner in ipairs({dot * 1.5, tileW - dot * 2.5}) do
					Rect(corner, dot * 1.5, dot, dot, blockDark)
					Rect(corner, tileW - dot * 2.5, dot, dot, blockDark)
				end
				Rect(0, tileW + dot, tileW, tileH - tileW - dot, hover and block or ink)
				Text(target:Name(), small, S(6), (tileW + dot + tileH) / 2, color_white, nil, center, tileW - icon - S(14))
			end)
			ui.Avatar(tile, ply, dot * 3, dot * 3, photo)
			ui.Sound(tile, wide - icon - S(4), (wide + dot + tall - icon) / 2, icon)
		end)

		local DrawChips = ui.Chips(b, b.x + unit * 2, chipsY, b.w - unit * 4, chips, b.watchers, {bar = cloud, title = Color(60, 90, 160), text = ink, chip = Color(196, 214, 240), face = "mono"})

		b.Paint = function(_, h)
			Rect(2, 2, w - 4, h - 4, sky)

			-- Status line of the old games
			local columns = {
				{ui.Label(b, "players"), "x" .. string.format("%02d", #b.players)},
				{hg.L("mode-themes.world"), game.GetMap()},
				{hg.L("mode-themes.time"), zb.ROUND_STATE == 1 and string.format("%03d", math.max(0, CurTime() - zb.ROUND_START)) or "---"},
			}
			local free = w - b.sideW - b.gap * 2
			for i, column in ipairs(columns) do
				local x = b.gap * 2 + (i - 1) * free / 3
				Text(column[1], pixel, x, b.gap, color_white, nil, nil, free / 3 - b.gap)
				Text(column[2], pixel, x, b.gap + ui.Tall(pixel), color_white, nil, nil, free / 3 - b.gap)
			end
			Text(ui.Label(b, "title"), ui.Font("mono", 40), w / 2, b.gap + ui.Tall(pixel) * 2, hg.MenuTheme.accent, center)
			Text((zb.GetModeTitle() or "") .. "  •  " .. zb.GetModeSlogan(), small, w / 2, b.gap + ui.Tall(pixel) * 2 + ui.Tall(ui.Font("mono", 40)), color_white, center, nil, b.w)

			-- The spectators sit on a cloud
			for i = 0, 5 do
				local x = b.x + unit * 3 + i * (b.w - unit * 9) / 5
				Rect(x, chipsY - unit * 0.6, unit * 3, unit, cloud)
				Rect(x - unit, chipsY + chips - unit * 0.4, unit * 4, unit * 0.9, cloud)
			end
			DrawChips()

			local groundY = b.y + b.h - ground
			Rect(2, groundY, w - 4, h - groundY - 2, brick)
			for row = 0, math.ceil((h - groundY) / unit) do
				local y = groundY + row * unit
				if y >= h - 2 then break end
				Rect(2, y, w - 4, 2, brickDark)
				for x = row % 2 * unit, w - 4, unit * 2 do Rect(x + 2, y, 2, math.min(unit, h - y - 2), brickDark) end
			end
		end
	end}
end
--//
