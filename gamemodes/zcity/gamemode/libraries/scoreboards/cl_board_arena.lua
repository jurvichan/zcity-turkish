-- Scoreboards of the modes where everybody fights alone.
local ui = zb.BoardUI
local S, Rect, Text = ui.S, ui.Rect, ui.Text
local left, center, right = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT

local function Ping(ply) return tostring(ply:Ping() or 0) end

--\\ Deathmatch: a honeycomb without sides
do
	local dark, plate = Color(20, 6, 11, 240), Color(10, 4, 7, 225)

	zb.Boards.dm = {wide = 0.72, tall = 0.88, build = function(b)
		local chips = ui.ChipsTall()
		local x, y, w, h = b.x, b.y + b.gap, b.w, b.h - chips - b.gap * 3
		local count = #b.players
		local ratio = 2 / math.sqrt(3) -- height of a hexagon that stands on a corner
		local gap = S(8)
		local tileW, columns, rows
		local scrollBar, least = 0, ui.Least(104)

		-- Odd rows have one tile less and sit in the gaps of the even rows.
		local function RowsFor(perRow)
			local free, amount = count, 0
			while free > 0 do
				free = free - (amount % 2 == 0 and perRow or math.max(1, perRow - 1))
				amount = amount + 1
			end

			return amount
		end

		for size = math.max(S(190), least), least, -2 do
			local perRow = math.floor((w + gap) / (size + gap))
			local amount = RowsFor(perRow)
			if amount == 0 or ((amount - 1) * 0.75 + 1) * size * ratio + (amount - 1) * gap <= h then
				tileW, columns, rows = size, perRow, amount
				break
			end
		end

		if not tileW then
			scrollBar = 18
			tileW = least
			columns = math.floor((w - scrollBar + gap) / (tileW + gap))
			rows = RowsFor(columns)
		end

		-- A few players look better in a tight cluster than in one long line.
		while columns > 2 and ((RowsFor(columns - 1) - 1) * 0.75 + 1) * tileW * ratio + (RowsFor(columns - 1) - 1) * gap <= h and columns - 1 >= RowsFor(columns - 1) do
			columns = columns - 1
			rows = RowsFor(columns)
		end

		local tileH = math.floor(tileW * ratio)
		local stepY = tileH * 0.75 + gap
		local usedH = (rows - 1) * stepY + tileH
		local offsetY = math.max(0, (h - usedH) / 2)
		local scroll = ui.Scroll(b, x, y, w, h)
		local name = ui.Font("bold", tileW > S(140) and 21 or 17)
		local small = ui.Font("main", 15)
		local plateH = ui.Tall(name) + S(4)
		local outer, inner = ui.Disc(tileW / 2, tileH / 2, tileH / 2, 6), ui.Disc(tileW / 2, tileH / 2, tileH / 2 - math.max(3, S(5)), 6)
		local photo = math.floor(tileW * 0.52)
		local icon = math.max(12, S(15))
		local row, column, free = 0, 0, count

		for _, ply in ipairs(b.players) do
			local inRow = row % 2 == 0 and columns or math.max(1, columns - 1)
			local rowW = inRow * (tileW + gap) - gap
			local skip = math.max(0, math.floor((inRow - free) / 2)) -- moves the last row to the middle
			local tileX, tileY = (w - scrollBar - rowW) / 2 + (column + skip) * (tileW + gap), offsetY + row * stepY

			local cell = ui.Tile(b, scroll, ply, tileX, tileY, tileW, tileH, function(wide, tall, target, self)
				ui.Fill(outer, self:IsHovered() and color_white or target == LocalPlayer() and hg.MenuTheme.title or hg.MenuTheme.accent)
				ui.Fill(inner, dark)
				Text(Ping(target), small, wide / 2 + S(3), tall * 0.8, ColorAlpha(color_white, 190), left, center)
			end)
			ui.Avatar(cell, ply, (tileW - photo) / 2, tileH * 0.17, photo)
			ui.Sound(cell, tileW / 2 - icon - S(3), tileH * 0.8 - icon / 2, icon)
			cell.PaintOver = function(_, wide, tall)
				if not IsValid(ply) then return end
				local plateY = tall * 0.17 + photo - plateH / 2
				Rect(S(10), plateY, wide - S(20), plateH, plate)
				Text(ply:Name(), name, wide / 2, plateY + plateH / 2, color_white, center, center, wide - S(28))
			end

			column = column + 1
			if column >= inRow then row, column, free = row + 1, 0, free - inRow end
		end

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, b.watchers, {bar = plate})

		b.Paint = function()
			ui.Header(b, center, "impact")
			ui.Info(b, left)
			DrawChips()
		end
	end}
end
--//

--\\ Superfighters: the fighter select screen
do
	local deep, shade = Color(12, 10, 34, 235), Color(0, 0, 0, 170)
	local colors = {Color(222, 62, 74), Color(52, 120, 226), Color(48, 164, 88), Color(214, 126, 34), Color(150, 74, 214), Color(28, 156, 172)}

	zb.Boards.superfighters = {wide = 0.82, tall = 0.84, build = function(b)
		local chips = ui.ChipsTall()
		local listH = b.h - chips - b.gap
		local me = LocalPlayer()
		local fighters, mine = {}
		for _, ply in ipairs(b.players) do
			if ply == me then mine = ply else fighters[#fighters + 1] = ply end
		end

		local cardW = mine and S(370) or 0
		local gridX = b.x + (mine and cardW + b.gap * 2 or 0)
		local gridW = b.w - (gridX - b.x)
		local big, name, small = ui.Font("impact", 54), ui.Font("impact", 24), ui.Font("bold", 16)

		if mine then
			local cut = S(46)
			local back = ui.Poly(0, 0, cardW, 0, cardW - cut, listH, 0, listH)
			local photo = math.min(cardW - cut - S(36), listH - S(190))
			local icon = math.max(14, S(22))

			local card = ui.Tile(b, b.frame, mine, b.x, b.y, cardW, listH, function(wide, tall, target)
				local accent = hg.MenuTheme.accent
				ui.Fill(back, hg.MenuTheme.row)
				Text(hg.L("mode-themes.you"), big, S(18), S(10), accent)
				Rect(S(18) - 4, S(84) - 4, photo + 8, photo + 8, accent)
				Text(target:Name(), ui.Font("impact", 38), S(18), S(84) + photo + S(16), color_white, nil, nil, wide - cut - S(30))
				Text(hg.L("mode-themes.ping", target:Ping() or 0), ui.Font("bold", 22), S(18) + icon + S(10), S(84) + photo + S(66) + icon / 2, color_white, left, center)
			end)
			ui.Avatar(card, mine, S(18), S(84), photo)
			ui.Sound(card, S(18), S(84) + photo + S(66), icon)
		end

		local headTall = S(50)
		ui.Grid(b, gridX, b.y + headTall, gridW, listH - headTall, fighters, {ratio = 1.16, min = 112, max = 224, gap = S(12), top = true}, function(scroll, ply, x, y, w, h, i)
			local color = colors[(i - 1) % #colors + 1]
			local cut = math.floor(w * 0.16)
			local back = ui.Poly(cut, 0, w, 0, w - cut, h, 0, h)
			local nameTall = ui.Tall(name) + S(10)
			local photo = math.floor(math.min(w - cut * 2, h - nameTall - S(40)))
			local icon = math.max(12, S(16))
			local plateY, plateEnd = h - nameTall - S(4), h - S(4)
			local plate = ui.Poly(cut * (1 - plateY / h), plateY, w - cut * plateY / h, plateY, w - cut * plateEnd / h, plateEnd, cut * (1 - plateEnd / h), plateEnd)

			local card = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				ui.Fill(back, self:IsHovered() and hg.MenuTheme.accent or color)
				Text("P" .. i + (mine and 1 or 0), name, cut + S(6), S(4), color_white)
				Text(Ping(target), small, wide - S(12), S(8), color_white, right)
				ui.Fill(plate, shade)
				Text(target:Name(), name, S(8), tall - nameTall / 2 - S(4), color_white, left, center, wide - cut - icon - S(18))
			end)
			ui.Avatar(card, ply, (w - photo) / 2, S(32), photo)
			ui.Sound(card, w - cut - icon - S(4), h - nameTall / 2 - S(4) - icon / 2, icon)
		end)

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, b.watchers, {bar = deep})

		b.Paint = function()
			ui.Header(b, left, "impact")
			ui.Info(b, right)
			Rect(gridX, b.y, gridW, S(40), deep)
			Text(ui.Label(b, "players") .. "  x" .. #fighters, ui.Font("impact", 28), gridX + S(14), b.y + S(20), color_white, left, center)
			DrawChips()
		end
	end}
end
--//

--\\ Scug arena: a path between shelters, in the rain
do
	local node, nodeEdge, path = Color(18, 38, 44, 245), Color(130, 215, 200), Color(130, 215, 200, 70)
	local plate = Color(8, 18, 22, 225)

	zb.Boards.scugarena = {wide = 0.78, tall = 0.85, build = function(b)
		local chips = ui.ChipsTall()
		local x, y, w, h = b.x + b.gap, b.y, b.w - b.gap * 2, b.h - chips - b.gap * 2
		local count = #b.players
		local name = ui.Font("bold", 20)
		local nameTall = ui.Tall(name) + S(6)
		local gap = S(26)
		local wave = 0.24 -- how far every other node hangs lower
		local scrollBar, least = 0, ui.Least(92)
		local size, columns, rows

		local function Measure(try)
			local perRow = math.max(1, math.floor((w - scrollBar + gap) / (try + gap)))
			local amount = math.ceil(count / perRow)

			return perRow, amount, amount * (try * (1 + wave) + nameTall + gap) - gap
		end

		for try = math.max(S(170), least), least, -2 do
			local perRow, amount, tall = Measure(try)
			if tall <= h then size, columns, rows = try, perRow, amount break end
		end
		if not size then
			size, scrollBar = least, 18
			columns, rows = Measure(size)
		end

		local _, _, usedH = Measure(size)
		columns = math.min(columns, math.max(1, math.ceil(count / math.max(1, rows))))

		local scroll = ui.Scroll(b, x, y, w, h)
		local offsetY = math.max(0, (h - usedH) / 2)
		local stepX = (w - scrollBar - size) / math.max(1, columns)
		stepX = math.min(stepX + stepX / columns, size + gap * 3)
		local offsetX = (w - scrollBar - (columns - 1) * stepX - size) / 2
		local stepY = size * (1 + wave) + nameTall + gap
		local nodes = {}
		local photo = math.floor(size * 0.6)
		local edge, inner = ui.Disc(size / 2, size / 2, size / 2, 36), ui.Disc(size / 2, size / 2, size / 2 - math.max(3, S(5)), 36)
		local icon = math.max(12, S(15))

		for i, ply in ipairs(b.players) do
			local row = math.floor((i - 1) / columns)
			local column = (i - 1) % columns
			local drop = column % 2 * size * wave
			if row % 2 == 1 then column = columns - 1 - column end -- the path turns around at the end of a row

			local nodeX, nodeY = offsetX + column * stepX, offsetY + row * stepY + drop
			nodes[i] = {x = nodeX + size / 2, y = nodeY + size / 2}

			local tile = ui.Tile(b, scroll, ply, nodeX, nodeY, size, size + nameTall, function(wide, tall, target, self)
				ui.Fill(edge, self:IsHovered() and color_white or nodeEdge)
				ui.Fill(inner, node)
				Rect(0, tall - nameTall, wide, nameTall, plate)
				Text(target:Name(), name, S(5), tall - nameTall / 2, color_white, left, center, wide - icon - S(14))
			end)
			ui.Avatar(tile, ply, (size - photo) / 2, (size - photo) / 2, photo)
			ui.Sound(tile, size - icon - S(4), size + (nameTall - icon) / 2, icon)
			tile.PaintOver = function(_, wide)
				if IsValid(ply) then ui.PingBars(wide / 2 - S(8), size - S(20), S(12), ply, nodeEdge) end
			end
		end

		local lines = {}
		for i = 2, #nodes do lines[#lines + 1] = ui.Bar(nodes[i - 1].x, nodes[i - 1].y, nodes[i].x, nodes[i].y, math.max(3, S(6))) end

		scroll:GetCanvas().Paint = function()
			for _, line in ipairs(lines) do ui.Fill(line, path) end
		end

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, b.watchers, {bar = plate})

		b.Paint = function()
			ui.Header(b, center, "bold")
			ui.Info(b, left)
			DrawChips()
		end
	end}
end
--//

--\\ Hot potato: everybody stands in a circle around the potato. It never tells who is holding it.
do
	local skin, skinLight, spot = Color(176, 122, 62), Color(204, 152, 88), Color(112, 70, 32)
	local steam = Color(255, 240, 220, 60)

	zb.Boards.patates = {wide = 0.66, tall = 0.9, build = function(b)
		local chips = ui.ChipsTall()
		local x, y, w, h = b.x, b.y, b.w, b.h - chips - b.gap
		local middleX, middleY = x + w / 2, y + h / 2

		local round = ui.Around(b, x, y, w, h, b.players, {ratio = 1.24, min = 84, max = 128, hole = 96})

		local function Oval(radiusX, radiusY, moveX, moveY)
			local poly = {}
			for i = 0, 39 do
				local angle = math.rad(i * 9 - 90)
				local bump = 1 + math.sin(angle * 3 + 0.6) * 0.045
				poly[#poly + 1] = {x = middleX + moveX + math.cos(angle) * radiusX * bump, y = middleY + moveY + math.sin(angle) * radiusY * bump}
			end

			return poly
		end

		local table1, table2 = ui.Disc(middleX, middleY, h * 0.27, 60), ui.Disc(middleX, middleY, h * 0.25, 60)
		local potato, shine = Oval(S(92), S(66), 0, 0), Oval(S(70), S(42), -S(8), -S(12))
		local spots = {}
		for _, at in ipairs({{-46, -14, 6}, {22, -30, 5}, {50, 8, 7}, {-14, 26, 6}, {-62, 14, 4}, {8, -4, 4}}) do
			spots[#spots + 1] = ui.Disc(middleX + at[1] * S(100) / 100, middleY + at[2] * S(100) / 100, S(at[3]), 14)
		end

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, b.watchers, {bar = Color(24, 14, 6, 235)})

		b.Paint = function()
			ui.Header(b, center, "bold")
			ui.Info(b, left)
			DrawChips()
			if not round then return end -- the grid covers the middle

			ui.Fill(table1, hg.MenuTheme.line)
			ui.Fill(table2, hg.MenuTheme.main)

			for column = -1, 1 do
				for i = 0, 5 do
					local rise = (CurTime() * 0.4 + i / 6) % 1
					local size = S(5) + S(5) * rise
					surface.SetDrawColor(steam.r, steam.g, steam.b, steam.a * (1 - rise))
					surface.DrawRect(middleX + column * S(34) + math.sin(rise * 7 + column) * S(7), middleY - S(70) - rise * S(66), size, size)
				end
			end

			ui.Fill(potato, skin)
			ui.Fill(shine, skinLight)
			for _, disc in ipairs(spots) do ui.Fill(disc, spot) end
		end
	end}
end
--//
