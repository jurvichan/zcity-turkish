-- Scoreboard layouts. GM:ScoreboardShow in cl_init.lua opens the window with the join and mute buttons,
-- the layout of the active mode fills the rest. Modes without a layout get zb.Boards.default.
--
-- zb.Boards.<theme name> = {wide = 0.77, tall = 0.83, build = function(b) end}
--   wide, tall             window size, part of the screen
--   b.players, b.watchers  everyone who may be listed
--   b.x, b.y, b.w, b.h     free space between the header and the footer
--   b.Paint(w, h)          set it to draw the header and everything behind the player tiles
--
-- Theme names are the ones in cl_mode_themes.lua. The texts are "mode-themes.title_<name>", "players_<name>" and "watchers_<name>".
-- Never show who is alive, who has a role or how many kills somebody has: players would open the board to find the traitor.

zb.Boards = {}

local ui = {}
zb.BoardUI = ui

--\\ Sizes, fonts and text
-- Pixels on a 1920x1080 screen
function ui.S(size)
	return math.max(1, math.Round(size * math.min(ScrW() / 1920, ScrH() / 1080)))
end

local S = ui.S

-- Smallest size of a tile. It shrinks less than the rest, or the names would not fit on small screens.
function ui.Least(size)
	return math.max(S(size), math.Round(size * 0.8))
end
local faces = {mono = "Courier New", serif = "Georgia", impact = "Impact", comic = "Comic Sans MS"}
local weights = {main = 500, mono = 700, serif = 700, impact = 400, comic = 700, bold = 800}
local fonts, fitted = {}, {}

-- face: main and bold use the font the player picked, the others are listed above.
function ui.Font(face, size)
	size = math.max(13, S(size))

	local family = faces[face] or GetConVar("hg_font"):GetString()
	if family == "" then family = "Bahnschrift" end

	local key = family .. face .. size
	if not fonts[key] then
		fonts[key] = "ZB_Board_" .. key
		surface.CreateFont(fonts[key], {font = family, extended = true, size = size, weight = weights[face], antialias = true})
	end

	return fonts[key]
end

function ui.Fit(text, font, width)
	width = math.floor(width)
	fitted[font] = fitted[font] or {}
	fitted[font][width] = fitted[font][width] or {}

	local lines = fitted[font][width]
	if not lines[text] then lines[text] = zb.ModeUI.Fit(text, font, width) end

	return lines[text]
end

function ui.ClearCache()
	fitted = {}
end

function ui.Text(text, font, x, y, color, alignX, alignY, width)
	if width then text = ui.Fit(text, font, width) end

	return draw.SimpleText(text, font, x, y, color, alignX or TEXT_ALIGN_LEFT, alignY or TEXT_ALIGN_TOP)
end

function ui.Tall(font)
	surface.SetFont(font)
	local _, tall = surface.GetTextSize("Ğy")

	return tall
end

-- kind: title, players or watchers
function ui.Label(b, kind)
	return hg.L("mode-themes." .. kind .. "_" .. b.name)
end

function ui.Elapsed()
	if zb.ROUND_STATE ~= 1 then return "--:--" end

	return string.FormattedTime(math.max(0, CurTime() - zb.ROUND_START), "%02i:%02i")
end
--//

--\\ Shapes. Polygons are built once with the layout and only filled while painting.
function ui.Rect(x, y, w, h, color)
	surface.SetDrawColor(color)
	surface.DrawRect(x, y, w, h)
end

function ui.Outline(x, y, w, h, color, size)
	surface.SetDrawColor(color)
	surface.DrawOutlinedRect(x, y, w, h, size or 1)
end

-- Corners as x, y, x, y, ... in clockwise order
function ui.Poly(...)
	local points, poly = {...}, {}
	for i = 1, #points, 2 do poly[#poly + 1] = {x = points[i], y = points[i + 1]} end

	return poly
end

-- sides: 6 is a hexagon that stands on a corner
function ui.Disc(x, y, radius, sides)
	local poly = {}
	sides = sides or 40

	for i = 0, sides - 1 do
		local angle = math.rad(i / sides * 360 - 90)
		poly[#poly + 1] = {x = x + math.cos(angle) * radius, y = y + math.sin(angle) * radius}
	end

	return poly
end

function ui.Fill(poly, color)
	draw.NoTexture()
	surface.SetDrawColor(color)
	surface.DrawPoly(poly)
end

-- A thick line between two points
function ui.Bar(x1, y1, x2, y2, size)
	local length = math.max(1, math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2))
	local sideX, sideY = (y1 - y2) / length * size / 2, (x2 - x1) / length * size / 2

	return ui.Poly(x1 - sideX, y1 - sideY, x2 - sideX, y2 - sideY, x2 + sideX, y2 + sideY, x1 + sideX, y1 + sideY)
end

-- Signal bars, full below 60 ms
function ui.PingBars(x, y, tall, ply, color)
	local ping = ply:Ping() or 0
	local bars = ping < 60 and 4 or ping < 110 and 3 or ping < 180 and 2 or 1
	local width = math.max(2, math.floor(tall / 5))

	for i = 1, 4 do
		local bar = math.floor(tall * i / 4)
		surface.SetDrawColor(color.r, color.g, color.b, i <= bars and 255 or 60)
		surface.DrawRect(x + (i - 1) * (width + 1), y + tall - bar, width, bar)
	end

	return 4 * (width + 1)
end
--//

--\\ Player tiles
function ui.Scroll(b, x, y, w, h)
	local scroll = vgui.Create("DScrollPanel", b.frame)
	scroll:SetPos(math.floor(x), math.floor(y))
	scroll:SetSize(math.floor(w), math.floor(h))
	scroll.Paint = function() end

	return scroll
end

-- paint(w, h, ply, self) is skipped after the player leaves.
function ui.Tile(b, parent, ply, x, y, w, h, paint)
	local tile = b.AddPlayer(parent, ply)
	tile:SetPos(math.floor(x), math.floor(y))
	tile:SetSize(math.floor(w), math.floor(h))
	tile.Paint = function(self, wide, tall)
		if IsValid(ply) then paint(wide, tall, ply, self) end
	end

	return tile
end

function ui.Sound(tile, x, y, size)
	tile.sound:SetPos(math.floor(x), math.floor(y))
	tile.sound:SetSize(size, size)
end

-- Low-end mode shows the first letter instead of loading a picture.
function ui.Avatar(tile, ply, x, y, size)
	x, y, size = math.floor(x), math.floor(y), math.floor(size)

	if hg.ConVars.potatopc:GetBool() then
		local letter = vgui.Create("DLabel", tile)
		letter:SetPos(x, y)
		letter:SetSize(size, size)
		letter:SetFont(ui.Font("bold", 28))
		letter:SetText(utf8.sub(utf8.force(ply:Name()), 1, 1))
		letter:SetTextColor(color_white)
		letter:SetContentAlignment(5)
		letter.Paint = function(_, w, h) ui.Rect(0, 0, w, h, hg.MenuTheme.row) end

		return
	end

	local avatar = vgui.Create("AvatarImage", tile)
	avatar:SetPos(x, y)
	avatar:SetSize(size, size)
	avatar:SetPlayer(ply, size > 64 and 184 or 64)
	avatar:SetMouseInputEnabled(false)
end

-- Biggest tiles that still show everybody. Below minW the list scrolls instead. Returns columns, width and height.
function ui.GridSize(w, h, count, ratio, minW, maxW, gap)
	local columns, tileW

	for try = 1, math.max(1, count) do
		local size = math.min(maxW, math.floor((w - (try - 1) * gap) / try))
		if size < minW then break end

		if size >= (tileW or 0) and math.ceil(count / try) * (math.floor(size * ratio) + gap) - gap <= h then
			columns, tileW = try, size
		end
	end

	if not columns then
		w = w - 18 -- scroll bar
		columns = math.max(1, math.floor((w + gap) / (minW + gap)))
		tileW = math.min(maxW, math.floor((w - (columns - 1) * gap) / columns))
	end

	return columns, tileW, math.floor(tileW * ratio)
end

-- make(scroll, ply, x, y, w, h, index) places one tile. size: ratio, min, max, gap, left and top (do not center the tiles)
function ui.Grid(b, x, y, w, h, list, size, make)
	local gap = size.gap or b.gap
	local scroll = ui.Scroll(b, x, y, w, h)
	local columns, tileW, tileH = ui.GridSize(w, h, #list, size.ratio, ui.Least(size.min), math.max(ui.Least(size.min), S(size.max)), gap)
	local used = math.ceil(#list / columns) * (tileH + gap) - gap
	local top = size.top and 0 or math.max(0, (h - used) / 2)

	for i, ply in ipairs(list) do
		local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
		local inRow = math.min(columns, #list - row * columns)
		local left = size.left and 0 or (w - inRow * (tileW + gap) + gap) / 2

		make(scroll, ply, math.max(0, left) + column * (tileW + gap), top + row * (tileH + gap), tileW, tileH, i)
	end

	return scroll, columns, tileW, tileH
end

-- Full-width rows, split into more columns when they do not fit.
function ui.Rows(b, x, y, w, h, list, size, make)
	local gap = size.gap or math.max(2, S(5))
	local tall = math.max(S(size.tall), 22)
	local small = math.max(math.floor(tall * 0.62), 20)
	local columns = size.columns or 1
	local maxColumns = math.max(columns, math.floor(w / math.max(S(size.min or 420), 190)))
	local scroll = ui.Scroll(b, x, y, w, h)

	local function Fits(rowH) return math.ceil(#list / columns) * (rowH + gap) - gap <= h end
	while not Fits(tall) and columns < maxColumns do columns = columns + 1 end
	while not Fits(tall) and tall > small do tall = tall - 1 end
	if not Fits(tall) then w = w - 18 end -- scroll bar

	local perColumn = math.ceil(#list / columns)
	local rowW = math.floor((w - (columns - 1) * b.gap) / columns)

	for i, ply in ipairs(list) do
		local column, row = math.floor((i - 1) / perColumn), (i - 1) % perColumn

		make(scroll, ply, column * (rowW + b.gap), row * (tall + gap), rowW, tall, i)
	end

	return scroll, tall
end

-- Positions around an ellipse, on a second and third ring when the first one is full. Returns nothing when they do not fit.
-- hole: free space around the middle
function ui.Ring(x, y, w, h, count, tileW, tileH, hole, spacing)
	local rings, free = {}, count
	local radiusX, radiusY = (w - tileW) / 2, (h - tileH) / 2

	while free > 0 do
		if radiusY < hole + tileH / 2 or radiusX < hole + tileW / 2 then return end

		-- Measure the ellipse so the tiles are spread evenly.
		local steps, length = {0}, 0
		for i = 1, 180 do
			local a, c = math.rad((i - 1) * 2 - 90), math.rad(i * 2 - 90)
			length = length + math.sqrt(((math.cos(c) - math.cos(a)) * radiusX) ^ 2 + ((math.sin(c) - math.sin(a)) * radiusY) ^ 2)
			steps[i + 1] = length
		end

		local amount = math.min(free, math.floor(length / spacing))
		rings[#rings + 1] = {steps = steps, length = length, amount = amount, x = radiusX, y = radiusY}
		free = free - amount
		radiusX, radiusY = radiusX - tileW * 1.1, radiusY - tileH * 1.05
	end

	local places = {}
	for _, ring in ipairs(rings) do
		local step = 1

		for i = 0, ring.amount - 1 do
			local target = i / ring.amount * ring.length
			while ring.steps[step + 1] < target do step = step + 1 end

			local angle = math.rad((step - 1) * 2 - 90)
			local left, top = x + w / 2 + math.cos(angle) * ring.x - tileW / 2, y + h / 2 + math.sin(angle) * ring.y - tileH / 2

			for _, other in ipairs(places) do
				if math.abs(left - other.x) < tileW + 2 and math.abs(top - other.y) < tileH + 2 then return end
			end

			places[#places + 1] = {x = left, y = top}
		end
	end

	return places
end
--//

--\\ Parts most layouts share
-- Server name, title of the board, mode and slogan
function ui.HeaderAt(b, x, y, width, align, face, titleColor, color)
	local small, big = ui.Font("main", 20), ui.Font(face or "bold", 50)

	color = color or color_white
	ui.Text(GetHostName() or "", small, x, y, ColorAlpha(color, 150), align, nil, width)
	y = y + ui.Tall(small)
	ui.Text(ui.Label(b, "title"), big, x, y, titleColor or hg.MenuTheme.accent, align, nil, width)
	y = y + ui.Tall(big)

	local slogan = zb.GetModeSlogan()
	local mode = zb.GetModeTitle() or ""
	ui.Text(slogan ~= "" and mode .. "  •  " .. slogan or mode, small, x, y, color, align, nil, width)
end

-- align: TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER
function ui.Header(b, align, face, titleColor, color)
	local w = b.frame:GetWide()

	if align == TEXT_ALIGN_CENTER then
		ui.HeaderAt(b, w / 2, b.gap, w - b.sideW * 2, align, face, titleColor, color)
	else
		ui.HeaderAt(b, b.gap * 2, b.gap, w - b.sideW - b.gap * 3, align, face, titleColor, color)
	end
end

function ui.HeaderTall()
	return 2 * ui.Tall(ui.Font("main", 20)) + ui.Tall(ui.Font("bold", 50))
end

-- Map and round time. Under the join button, or on the left when the title is centered.
function ui.Info(b, align, color, face)
	local font = ui.Font(face or "main", 20)
	local left = align == TEXT_ALIGN_LEFT
	local x = left and b.gap * 2 or b.frame:GetWide() - b.gap * 2
	local y = left and b.gap or b.joinTall + b.gap * 2

	color = color or color_white
	ui.Text(game.GetMap(), font, x, y, ColorAlpha(color, 190), align, nil, b.sideW - b.gap * 2)
	ui.Text(ui.Elapsed(), ui.Font(face or "bold", 28), x, y + ui.Tall(font), color, align)
end

-- Players around the middle of the box, for modes about one thing everybody runs from. size: ratio, min, max, hole
-- Falls back to a grid on very full servers and returns false.
function ui.Around(b, x, y, w, h, list, size)
	local name = ui.Font("bold", 18)
	local icon = math.max(12, S(16))
	local nameTall = ui.Tall(name) + S(4)
	local dark = Color(10, 8, 8, 200)

	local function Make(parent, ply, left, top, tileW, tileH)
		local photo = math.min(tileW, tileH - nameTall)
		local photoX = math.floor((tileW - photo) / 2)

		local tile = ui.Tile(b, parent, ply, left, top, tileW, tileH, function(wide, tall, target, self)
			local accent = hg.MenuTheme.accent

			ui.Rect(photoX, 0, photo, photo, self:IsHovered() and color_white or accent)
			ui.Rect(0, tall - nameTall, wide, nameTall, dark)
			ui.Text(target:Name(), name, S(4), tall - nameTall / 2, color_white, nil, TEXT_ALIGN_CENTER, wide - icon - S(10))
		end)
		ui.Avatar(tile, ply, photoX + 2, 2, photo - 4)
		ui.Sound(tile, tileW - icon - S(3), tileH - nameTall + (nameTall - icon) / 2, icon)
		tile.PaintOver = function()
			if IsValid(ply) then ui.PingBars(photoX + 6, photo - S(18), S(13), ply, color_white) end
		end
	end

	for tileW = math.max(S(size.max), ui.Least(size.min)), ui.Least(size.min), -2 do
		local tileH = math.floor(tileW * size.ratio)

		for spacing = 1.05, 1.35, 0.1 do
			local places = ui.Ring(x, y, w, h, #list, tileW, tileH, S(size.hole), tileH * spacing)

			if places then
				for i, place in ipairs(places) do Make(b.frame, list[i], place.x, place.y, tileW, tileH) end

				return true
			end
		end
	end

	ui.Grid(b, x, y, w, h, list, size, Make)

	return false
end

-- Players in lines that wrap, mostly for the spectators. style: bar, title, text, chip, face, label (another heading)
function ui.Chips(b, x, y, w, h, list, style)
	local font = ui.Font(style.face or "main", 20)
	local tall = ui.Tall(font) + S(8)
	local icon = math.max(12, S(16))
	local gap = S(6)
	local title = ui.Font(style.face or "bold", 22)

	local label = style.label or ui.Label(b, "watchers")
	surface.SetFont(title)
	local titleW = math.min(w * 0.35, surface.GetTextSize(label) + b.gap * 3)
	local scroll = ui.Scroll(b, x + titleW, y + gap, w - titleW - gap, h - gap * 2)

	local left, top, chips = 0, 0, {}
	for _, ply in ipairs(list) do
		surface.SetFont(font)
		local chipW = math.min(w - titleW - 24, surface.GetTextSize(ply:Name()) + icon + S(18))
		if left > 0 and left + chipW > w - titleW - 24 then left, top = 0, top + tall + gap end

		chips[#chips + 1] = {ply = ply, x = left, y = top, w = chipW}
		left = left + chipW + gap
	end

	local offset = math.max(0, (h - gap * 2 - top - tall) / 2)
	for _, place in ipairs(chips) do
		local chipW = place.w
		local chip = ui.Tile(b, scroll, place.ply, place.x, offset + place.y, chipW, tall, function(wide, high, target, self)
			ui.Rect(0, 0, wide, high, self:IsHovered() and hg.MenuTheme.hover or style.chip or hg.MenuTheme.mark)
			ui.Text(target:Name(), font, S(6), high / 2, style.text or color_white, nil, TEXT_ALIGN_CENTER, wide - icon - S(16))
		end)
		ui.Sound(chip, chipW - icon - S(5), (tall - icon) / 2, icon)
	end

	return function()
		ui.Rect(x, y, w, h, style.bar or color_black)
		ui.Text(style.label or ui.Label(b, "watchers"), title, x + b.gap, y + h / 2, style.title or hg.MenuTheme.accent, nil, TEXT_ALIGN_CENTER, titleW - b.gap * 2)
		if #list == 0 then ui.Text(hg.L("mode-themes.nobody"), font, x + titleW, y + h / 2, ColorAlpha(style.title or color_white, 120), nil, TEXT_ALIGN_CENTER) end
	end
end

function ui.ChipsTall()
	return 2 * ui.Tall(ui.Font("main", 20)) + S(34)
end

-- Spectators as a list, for layouts with a side panel. style: text, face, row
function ui.List(b, x, y, w, h, list, style)
	local font = ui.Font(style.face or "main", 21)
	local tall = ui.Tall(font) + S(12)
	local icon = math.max(12, S(16))

	return ui.Rows(b, x, y, w, h, list, {tall = style.tall or 34, min = 9999, gap = style.gap}, function(scroll, ply, left, top, rowW, rowH)
		local row = ui.Tile(b, scroll, ply, left, top, rowW, rowH, function(wide, high, target, self)
			if style.row or self:IsHovered() then ui.Rect(0, 0, wide, high, self:IsHovered() and hg.MenuTheme.mark or style.row) end

			local ping = tostring(target:Ping() or 0)
			surface.SetFont(font)
			local pingW = surface.GetTextSize(ping)
			ui.Text(ping, font, wide - S(8), high / 2, ColorAlpha(style.text, 170), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			ui.Text(target:Name(), font, S(8) + icon + S(8), high / 2, style.text, nil, TEXT_ALIGN_CENTER, wide - pingW - icon - S(38))
		end)
		ui.Sound(row, S(8), (rowH - icon) / 2, icon)
	end), tall
end
--//

-- Two plain lists, the look every mode had before
zb.Boards.default = {build = function(b)
	local font = ui.Font("main", 32)
	local heading = ui.Tall(font)
	local listW = (b.w - b.gap) / 2
	local y, h = b.y + heading, b.h - heading
	local gray, grayDark, shade = Color(85, 85, 85), Color(75, 75, 75), Color(0, 0, 0, 125)

	local function Fill(x, list, top, bottom)
		ui.Rows(b, x + b.gap, y + b.gap, listW - 2 * b.gap, h - 2 * b.gap, list, {tall = 50}, function(scroll, ply, left, rowY, w, tall)
			local icon = math.max(14, S(26))
			local row = ui.Tile(b, scroll, ply, left, rowY, w, tall, function(wide, high, target)
				zb.ModeUI.DrawRow(wide, high, top, bottom)

				local ping = tostring(target:Ping() or 0)
				ui.Text(ping, font, wide - S(9), high / 2, color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
				ui.Text(target:Name(), font, S(9), high / 2, color_white, nil, TEXT_ALIGN_CENTER, wide - icon - S(110))
			end)
			ui.Sound(row, w - icon - S(76), (tall - icon) / 2, icon)
		end)
	end

	Fill(b.x, b.players, hg.MenuTheme.rowUp, hg.MenuTheme.row)
	Fill(b.x + listW + b.gap, b.watchers, gray, grayDark)

	b.Paint = function(w)
		ui.Header(b, TEXT_ALIGN_CENTER, "main", color_white)
		ui.Info(b, TEXT_ALIGN_LEFT)
		ui.Text(hg.L("gm-core.sb_players"), font, b.x + listW / 2, b.y, color_white, TEXT_ALIGN_CENTER)
		ui.Text(hg.L("gm-core.sb_spectators"), font, b.x + b.gap + listW * 1.5, b.y, color_white, TEXT_ALIGN_CENTER)
		ui.Rect(b.x, y, listW, h, shade)
		ui.Rect(b.x + listW + b.gap, y, listW, h, shade)
		ui.Outline(b.x, y, listW, h, hg.MenuTheme.line, 2)
		ui.Outline(b.x + listW + b.gap, y, listW, h, hg.MenuTheme.line, 2)
	end
end}
