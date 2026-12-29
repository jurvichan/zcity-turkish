-- Scoreboards of the event, coop, defense and pathowogen modes. Nobody is marked as dead, infected or commander.
local ui = zb.BoardUI
local S, Rect, Text = ui.S, ui.Rect, ui.Text
local left, center, right = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT

local function Ping(ply) return tostring(ply:Ping() or 0) end

--\\ Event: tickets under party flags. The title is the name the admin gave the event.
do
	local paper, paperHover, ink = Color(246, 236, 214), color_white, Color(46, 26, 66)
	local colors = {Color(232, 72, 110), Color(66, 150, 232), Color(246, 178, 40), Color(74, 184, 108), Color(162, 92, 228)}

	zb.Boards.event = {wide = 0.8, tall = 0.86, build = function(b)
		local chips = ui.ChipsTall()
		local flags = {}
		local flagW, flagH = S(46), S(38)
		local wide = b.frame:GetWide()
		local flagY = b.y - S(4)
		local amount = math.ceil(wide / flagW)

		for i = 0, amount - 1 do
			local x = i * wide / amount
			local sag = math.sin((i + 0.5) / amount * math.pi * 3) ^ 2 * S(14)
			flags[#flags + 1] = {color = colors[i % #colors + 1], poly = ui.Poly(x + 2, flagY + sag, x + wide / amount - 2, flagY + sag, x + wide / amount / 2, flagY + sag + flagH)}
		end

		local gridY = b.y + flagH + S(22)
		local name, number, small = ui.Font("bold", 24), ui.Font("mono", 24), ui.Font("main", 17)

		ui.Grid(b, b.x + b.gap, gridY, b.w - b.gap * 2, b.y + b.h - chips - b.gap - gridY, b.players, {ratio = 0.32, min = 250, max = 400, gap = S(14)}, function(scroll, ply, x, y, w, h, i)
			local color = colors[(i - 1) % #colors + 1]
			local stub = math.floor(w * 0.2)
			local photo = h - S(16)
			local icon = math.max(12, S(16))
			local textX = stub + photo + S(22)

			local ticket = ui.Tile(b, scroll, ply, x, y, w, h, function(tileW, tileH, target, self)
				Rect(0, 0, tileW, tileH, self:IsHovered() and paperHover or paper)
				Rect(0, 0, stub, tileH, color)
				Text(string.format("%03d", i), number, stub / 2, tileH / 2, ink, center, center)
				for dash = S(4), tileH - S(4), S(12) do Rect(stub - 1, dash, 2, S(6), paper) end
				Rect(tileW - S(6), 0, S(6), tileH, color)
				Text(target:Name(), name, textX, tileH / 2 + S(2), ink, left, TEXT_ALIGN_BOTTOM, tileW - textX - S(14))
				Text(hg.L("mode-themes.ping", target:Ping() or 0), small, textX + icon + S(6), tileH / 2 + S(6) + icon / 2, ink, left, center)
			end)
			ui.Avatar(ticket, ply, stub + S(10), S(8), photo)
			ui.Sound(ticket, textX, h / 2 + S(6), icon)
		end)

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, b.watchers, {bar = Color(30, 14, 46, 235)})

		b.Paint = function(w)
			local head, big = ui.Font("main", 20), ui.Font("bold", 50)
			local headW = w - b.sideW * 2
			Text(GetHostName(), head, w / 2, b.gap, ColorAlpha(color_white, 150), center, nil, headW)
			Text(zb.GetModeTitle() or "", big, w / 2, b.gap + ui.Tall(head), hg.MenuTheme.accent, center, nil, headW)
			Text(zb.GetModeSlogan(), head, w / 2, b.gap + ui.Tall(head) + ui.Tall(big), color_white, center, nil, headW)
			ui.Info(b, left)
			for _, flag in ipairs(flags) do ui.Fill(flag.poly, flag.color) end
			DrawChips()
		end
	end}
end
--//

--\\ Coop: the HUD of a certain orange suit
do
	local plate, plateHover = Color(0, 0, 0, 120), Color(70, 45, 5, 190)
	local dim = Color(255, 176, 0, 130)

	zb.Boards.coop = {wide = 0.78, tall = 0.82, build = function(b)
		local sideW = S(330)
		local listW = b.w - sideW - b.gap
		local headTall = S(44)
		local name, big, small = ui.Font("bold", 25), ui.Font("bold", 34), ui.Font("bold", 15)
		local orange = Color(255, 176, 0)
		local sideX = b.x + listW + b.gap
		local suitH = S(210)
		local ring, hole = ui.Disc(sideX + sideW / 2, b.y + suitH / 2, S(84), 48), ui.Disc(sideX + sideW / 2, b.y + suitH / 2, S(72), 48)

		ui.Rows(b, b.x, b.y + headTall, listW, b.h - headTall, b.players, {tall = 76, min = 400, columns = 2, gap = S(10)}, function(scroll, ply, x, y, w, h)
			local icon = math.max(12, S(18))
			local photo = h - S(12)

			local row = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				draw.RoundedBox(8, 0, 0, wide, tall, self:IsHovered() and plateHover or plate)
				Text(target:Name(), name, photo + S(20), tall / 2, orange, left, center, wide - photo - icon - S(150))
				Text(hg.L("mode-themes.latency"), small, wide - S(66), tall - S(12), dim, right, TEXT_ALIGN_BOTTOM)
				Text(Ping(target), big, wide - S(12), tall / 2, orange, right, center)
			end)
			ui.Avatar(row, ply, S(6), S(6), photo)
			ui.Sound(row, w - S(66) - icon, S(10), icon)
		end)

		local watchY = b.y + suitH + b.gap
		ui.List(b, sideX + S(8), watchY + S(44), sideW - S(16), b.h - suitH - b.gap - S(52), b.watchers, {text = orange})

		b.Paint = function()
			ui.Header(b, left, "bold", orange)
			ui.Info(b, right, orange)
			Text(ui.Label(b, "players") .. " (" .. #b.players .. ")", ui.Font("bold", 26), b.x + S(4), b.y + S(4), orange)

			draw.RoundedBox(8, sideX, b.y, sideW, suitH, plate)
			ui.Fill(ring, orange)
			ui.Fill(hole, hg.MenuTheme.background)
			Text("λ", ui.Font("serif", 120), sideX + sideW / 2, b.y + suitH / 2 - S(6), orange, center, center)

			draw.RoundedBox(8, sideX, watchY, sideW, b.h - suitH - b.gap, plate)
			Text(ui.Label(b, "watchers"), ui.Font("bold", 24), sideX + S(14), watchY + S(10), orange, nil, nil, sideW - S(28))
			if #b.watchers == 0 then Text(hg.L("mode-themes.nobody"), ui.Font("main", 20), sideX + S(14), watchY + S(46), dim) end
		end
	end}
end
--//

--\\ Defense: radar room and squad list
do
	local screen, panel, panelAlt = Color(6, 18, 6, 240), Color(16, 28, 12, 225), Color(24, 40, 18, 225)

	zb.Boards.defense = {wide = 0.8, tall = 0.84, build = function(b)
		local sideW = S(420)
		local listX = b.x + sideW + b.gap
		local listW = b.w - sideW - b.gap
		local headTall = S(46)
		local radarH = math.min(sideW, math.floor(b.h * 0.58))
		local radius = radarH / 2 - S(16)
		local middleX, middleY = b.x + sideW / 2, b.y + radarH / 2
		local mono, bold, name = ui.Font("mono", 21), ui.Font("mono", 25), ui.Font("bold", 23)
		local round = ui.Disc(middleX, middleY, radius, 60)

		ui.Rows(b, listX, b.y + headTall, listW, b.h - headTall, b.players, {tall = 48, min = 420}, function(scroll, ply, x, y, w, h, i)
			local icon = math.max(12, S(18))
			local boxW = S(58)
			local row = ui.Tile(b, scroll, ply, x, y, w, h, function(wide, tall, target, self)
				local accent = hg.MenuTheme.accent
				Rect(0, 0, wide, tall, self:IsHovered() and hg.MenuTheme.hover or i % 2 == 0 and panelAlt or panel)
				Rect(0, 0, S(4), tall, accent)
				Text(string.format("%02d", i), bold, S(4) + boxW / 2, tall / 2, accent, center, center)
				Text(target:Name(), name, boxW + tall + S(14), tall / 2, color_white, left, center, wide - boxW - tall - icon - S(130))
				Text(Ping(target), mono, wide - S(12), tall / 2, accent, right, center)
			end)
			ui.Avatar(row, ply, boxW + S(4), 3, h - 6)
			ui.Sound(row, w - S(74) - icon, (h - icon) / 2, icon)
		end)

		local watchY = b.y + radarH + b.gap
		ui.List(b, b.x + b.gap, watchY + S(46), sideW - b.gap * 2, b.h - radarH - b.gap - S(54), b.watchers, {text = color_white, row = panelAlt, face = "mono"})

		b.Paint = function()
			local accent = hg.MenuTheme.accent

			ui.Header(b, left, "mono")
			ui.Info(b, right, nil, "mono")

			Rect(b.x, b.y, sideW, radarH, panel)
			ui.Outline(b.x, b.y, sideW, radarH, hg.MenuTheme.line, 2)
			ui.Fill(round, screen)
			for i = 1, 4 do surface.DrawCircle(middleX, middleY, radius * i / 4, accent.r, accent.g, accent.b, 110) end
			Rect(middleX - radius, middleY, radius * 2, 1, ColorAlpha(accent, 90))
			Rect(middleX, middleY - radius, 1, radius * 2, ColorAlpha(accent, 90))

			-- The sweep is only decoration, it shows nobody.
			local angle = CurTime() * 90 % 360
			for i = 0, 34 do
				local a = math.rad(angle - i * 1.2)
				surface.SetDrawColor(accent.r, accent.g, accent.b, 170 * (1 - i / 35))
				surface.DrawLine(middleX, middleY, middleX + math.cos(a) * radius, middleY + math.sin(a) * radius)
			end

			Text(ui.Label(b, "players") .. " (" .. #b.players .. ")", bold, listX, b.y + headTall / 2, accent, left, center)
			Text(hg.L("mode-themes.latency"), mono, listX + listW - S(12), b.y + headTall / 2, ColorAlpha(color_white, 150), right, center)

			Rect(b.x, watchY, sideW, b.h - radarH - b.gap, panel)
			ui.Outline(b.x, watchY, sideW, b.h - radarH - b.gap, hg.MenuTheme.line, 2)
			Text(ui.Label(b, "watchers"), bold, b.x + S(16), watchY + S(10), accent, nil, nil, sideW - S(32))
			if #b.watchers == 0 then Text(hg.L("mode-themes.nobody"), mono, b.x + S(16), watchY + S(48), ColorAlpha(color_white, 120)) end
		end
	end}
end
--//

--\\ Pathowogen: petri dishes. Every dish looks the same, so it does not tell who is infected.
do
	local glass, jelly, jellyHover = Color(255, 226, 244), Color(92, 30, 74), Color(140, 48, 112)
	local germ, label, ink = Color(255, 150, 214, 110), Color(255, 240, 249), Color(92, 22, 70)

	zb.Boards.pathowogen = {wide = 0.76, tall = 0.87, build = function(b)
		local chips = ui.ChipsTall()
		local name = ui.Font("comic", 19)
		local nameTall = ui.Tall(name) + S(6)

		ui.Grid(b, b.x + b.gap, b.y + b.gap, b.w - b.gap * 2, b.h - chips - b.gap * 3, b.players, {ratio = 1.22, min = 104, max = 200, gap = S(18)}, function(scroll, ply, x, y, w, h, i)
			local radius = math.min(w, h - nameTall * 0.6) / 2
			local rim = ui.Disc(w / 2, radius, radius, 44)
			local inside = ui.Disc(w / 2, radius, radius - math.max(3, S(6)), 44)
			local photo = math.floor(radius * 1.12)
			local icon = math.max(12, S(15))
			local germs = {}

			for dot = 1, 9 do
				local angle = math.rad(dot * 137.5 + i * 47)
				local far = radius * (0.7 + dot * 0.618 % 1 * 0.14)
				germs[dot] = ui.Disc(w / 2 + math.cos(angle) * far, radius + math.sin(angle) * far, S(4) + dot % 3 * S(2), 12)
			end

			local dish = ui.Tile(b, scroll, ply, x, y, w, h, function(_, _, _, self)
				ui.Fill(rim, glass)
				ui.Fill(inside, self:IsHovered() and jellyHover or jelly)
				for _, dot in ipairs(germs) do ui.Fill(dot, germ) end
			end)
			ui.Avatar(dish, ply, (w - photo) / 2, radius - photo / 2, photo)
			ui.Sound(dish, w - icon - S(5), h - nameTall / 2 - icon / 2, icon)
			dish.PaintOver = function(_, wide, tall)
				if not IsValid(ply) then return end
				ui.PingBars((wide - photo) / 2 + S(6), radius + photo / 2 - S(20), S(14), ply, color_white)
			end

			-- Under the mute button, over the dish
			local tag = vgui.Create("Panel", dish)
			tag:SetPos(0, h - nameTall)
			tag:SetSize(w, nameTall)
			tag:SetMouseInputEnabled(false)
			tag.Paint = function(_, wide, tall)
				if not IsValid(ply) then return end
				Rect(0, 0, wide, tall, label)
				Text(ply:Name(), name, S(6), tall / 2, ink, left, center, wide - icon - S(16))
			end
			dish.sound:MoveToFront()
		end)

		local DrawChips = ui.Chips(b, b.x, b.y + b.h - chips, b.w, chips, b.watchers, {bar = Color(44, 12, 36, 235), face = "comic"})

		b.Paint = function()
			ui.Header(b, center, "comic")
			ui.Info(b, left, nil, "comic")
			DrawChips()
		end
	end}
end
--//
