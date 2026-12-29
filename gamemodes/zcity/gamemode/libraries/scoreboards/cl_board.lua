-- Scoreboards. They look like a worn out video tape: a dark picture with tracking errors and camera lettering on it.
-- GM:ScoreboardShow in cl_init.lua opens a window over the whole screen, zb.OpenBoard fills it.
--
-- zb.Boards.<theme name> says how the tape of a mode looks (cl_board_modes.lua), theme names are the ones in cl_mode_themes.lua:
--   layout      "list" (names on one side), "teams" (one list per team) or "credits" (names in the middle, like after a film)
--   side        "left" or "right", for "list"
--   picture     name of a picture from tools/make_board_art.py. Without one the tape shows what the player sees at the moment.
--   grade       settings for DrawColorModify, for tapes without a picture. The contrast follows the light around the player.
--   light       colour of the picture
--   color       colour of the title
--   teams       colours of the team names. The names are in cl_mode_themes.lua.
--   swap        the second team stands on the left side
--   extra       {team, phrase, color}, a third team
--   damage      1 is normal
--   film        old film with scratches instead of a video tape
-- Modes without an entry use zb.Boards.default.
--
-- Never show who is alive, who has a role or how many kills somebody has: players would open the board to find the traitor.

zb.Boards = {}

local ui = {}
zb.BoardUI = ui

local left, center, right = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT

local white, bone, grey, faint = Color(255, 255, 255), Color(206, 203, 192), Color(154, 151, 142), Color(118, 115, 108)
local bar, ink, alarm = Color(214, 211, 200), Color(12, 12, 11), Color(206, 26, 20)

--\\ Sizes
-- Pixels on a 1920x1080 screen
function ui.S(size)
	return math.Round(size * math.min(ScrW() / 1920, ScrH() / 1080))
end

local S = ui.S

local function Low()
	return hg.ConVars.potatopc:GetBool()
end

-- Same number between 0 and 1 for the same input
local function Random(seed)
	return (math.sin(seed * 127.1 + 311.7) * 43758.5453) % 1
end
--//

--\\ State of the tape, updated once per frame
local board -- the open one
local step = 0 -- the dirt changes 24 times per second
local bandY, bandTall = -1000, 1 -- where the lines are out of place
local jump, static = 0, 0 -- the whole picture jumps, the screen is full of noise while the tape starts
local top = 0 -- top edge of the panel that is painted

local function Wind()
	local now = RealTime()
	step = math.floor(now * 24) % 4096
	bandTall = S(44)

	if Low() then
		bandY, jump, static = -1000, 0, 0

		return
	end

	local age = now - board.born
	static = math.Clamp(1 - age / 0.25, 0, 1)

	local shaking = now % 7.3 < 0.12 * board.damage
	jump = (static + (shaking and 0.35 or 0)) * (Random(step) - 0.5) * S(90)
	bandY = board.film and -1000 or (now * S(70) * board.damage) % (ScrH() * 1.6) - S(120)
end

-- Letters stand still after this, for text outside of a board (hg.Tape). The board calls Wind again before it paints.
function ui.Still()
	bandY, jump = -1000, 0
end

-- How many pixels a line of the screen is out of place
local function Shift(y)
	local far = (y - bandY) / bandTall
	if far < -1 or far > 1 then return jump end

	return jump + (1 - far * far) * S(20) * (0.35 + 0.35 * math.sin(y * 0.45 + step) + 0.6 * (Random(step + math.floor(y)) - 0.5))
end
--//

--\\ Letters
-- The camera lettering is a picture (VT323) with cells of 24x60, a letter in it is 20 wide. All sizes here are the width of a letter in pixels.
-- Letters that are not in it, like Cyrillic ones, use a font of the game.
local cellW, cellH, sheetW, sheetH = 24, 60, 1024, 512
local columns = math.floor(sheetW / cellW)
local cells, lines, fonts = {}, {}, {}
local cached = 0
local dots, speaker, muted = 0x2026, 0xE000, 0xE001

local function Prepare()
	local index = 0

	for _, code in utf8.codes(zb.BoardArt.letters) do
		cells[code] = {index % columns * cellW / sheetW, math.floor(index / columns) * cellH / sheetH}
		index = index + 1
	end
end

function ui.Letter(size)
	return math.max(5, math.Round(ui.S(size) * 0.4))
end

local function Font(letter)
	if not fonts[letter] then
		fonts[letter] = "ZB_Tape_" .. letter
		surface.CreateFont(fonts[letter], {font = "Lucida Console", extended = true, size = math.max(8, math.Round(letter * 1.75)), weight = 700, antialias = true})
	end

	return fonts[letter]
end

-- Places the letters of a text. limit: longest width, the rest is cut
local function Lay(text, letter, limit)
	limit = limit and math.floor(limit) or 0

	local key = letter .. " " .. limit .. " " .. text
	local line = lines[key]
	if line then return line end

	if not next(cells) then Prepare() end
	if cached > 400 then ui.ClearCache() end -- the chat brings new texts all the time
	line = {wide = 0}
	lines[key] = line
	cached = cached + 1

	for _, code in utf8.codes(utf8.force(text)) do
		local cell = cells[code]
		local wide = letter

		if not cell and code ~= 32 then
			surface.SetFont(Font(letter))
			wide = math.max(letter, (surface.GetTextSize(utf8.char(code))))
		end

		line[#line + 1] = {code = code, cell = cell, x = line.wide, wide = wide}
		line.wide = line.wide + wide
	end

	if limit > 0 and line.wide > limit then
		while #line > 1 and line[#line].x + letter > limit do line[#line] = nil end

		local last = line[#line]
		last.code, last.cell, last.wide = dots, cells[dots], letter
		line.wide = last.x + letter
	end

	return line
end

function ui.Wide(text, letter, limit)
	return Lay(text, letter, limit).wide
end

function ui.Tall(letter)
	return letter * 2.5
end

function ui.ClearCache()
	lines, cached = {}, 0
end

-- One layer of the letters. from, to: which part of their height
local function Letters(line, letter, x, y, from, to)
	local scale = letter / 20
	local wide, tall = math.Round(cellW * scale), cellH * scale
	local partY, partTall = math.floor(y + from * tall), math.ceil((to - from) * tall)
	local cellU, cellV = cellW / sheetW, cellH / sheetH

	for i = 1, #line do
		local cell = line[i].cell

		if cell then
			surface.DrawTexturedRectUV(math.floor(x + line[i].x), partY, wide, partTall, cell[1], cell[2] + from * cellV, cell[1] + cellU, cell[2] + to * cellV)
		end
	end
end

-- x, y: upper corner of the text or its middle (alignX). plain: without the late colour. Returns the width.
function ui.Write(text, letter, x, y, color, alignX, limit, plain)
	local line = Lay(text, letter, limit)
	local material = zb.BoardArt.Get("letters")

	if alignX == center then x = x - line.wide / 2 elseif alignX == right then x = x - line.wide end
	x, y = math.Round(x), math.Round(y)

	local scale = letter / 20
	local cornerX, cornerY, tall = x - 2 * scale, y - 5 * scale, cellH * scale
	local screenY = top + cornerY

	if material then
		surface.SetMaterial(material)

		if color ~= ink and not plain and not Low() then -- the colour comes late on a tape
			surface.SetDrawColor(color.r, color.g, color.b, 7 * color.a / 255) -- in linear light 7 looks like 46
			Letters(line, letter, cornerX + jump + math.max(2, letter * 0.32), cornerY, 0, 1)
		end

		surface.SetDrawColor(color.r, color.g, color.b, color.a)

		if screenY + tall < bandY - bandTall or screenY > bandY + bandTall then
			Letters(line, letter, cornerX + jump, cornerY, 0, 1)
		else -- names have to stay readable, so they move less than the picture
			for part = 0, 5 do
				local shift = Shift(screenY + (part + 0.5) / 6 * tall)
				Letters(line, letter, cornerX + jump + (shift - jump) * 0.3, cornerY, part / 6, (part + 1) / 6)
			end
		end
	end

	for i = 1, #line do
		local one = line[i]

		if one.code ~= 32 and (not one.cell or not material) then
			draw.SimpleText(utf8.char(one.code), Font(letter), x + one.x + jump, y + ui.Tall(letter) / 2, color, left, center)
		end
	end

	return line.wide
end

local function Icon(code, letter, x, y, color)
	local material, cell = zb.BoardArt.Get("letters"), cells[code]
	if not material or not cell then return end

	-- The speaker is 20x20 in the lower half of its cell.
	surface.SetMaterial(material)
	surface.SetDrawColor(color)
	surface.DrawTexturedRectUV(x, y, letter, letter, cell[1] + 2 / sheetW, cell[2] + 21 / sheetH, cell[1] + 22 / sheetW, cell[2] + 41 / sheetH)
end
--//

--\\ The picture and the dirt on it
local edges = {up = Material("vgui/gradient-u"), down = Material("vgui/gradient-d"), left = Material("vgui/gradient-l"), right = Material("vgui/gradient-r")}

-- The game mixes transparent colours in linear light: black is weaker there and a pale colour is bright even with little alpha.
-- alpha: how dark it looks, 0 to 255
local function Black(alpha)
	surface.SetDrawColor(0, 0, 0, 255 * (1 - (1 - alpha / 255) ^ 2.2))
end

-- Black that fades out. from: the dark side
local function Shade(from, x, y, w, h, alpha)
	surface.SetMaterial(edges[from])
	Black(alpha)
	surface.DrawTexturedRect(x, y, w, h)
end

local function Dirt(y, h, alpha, seed)
	local material = zb.BoardArt.Get("noise")
	if not material or alpha < 1 then return end

	local moveX, moveY = Random(step + seed), Random(step + seed + 0.5)
	surface.SetMaterial(material)
	local grey = 160 * (alpha / 255) ^ 0.55
	surface.SetDrawColor(grey, grey * 0.98, grey * 0.91, alpha)
	surface.DrawTexturedRectUV(0, y, board.w, h, moveX, moveY, moveX + board.w / (256 * math.max(1.5, S(24) / 10)), moveY + h / (128 * math.max(1.5, S(22) / 10)))
end

-- Short white lines where the tape lost the signal
local function Holes(amount, y, h, seed)
	surface.SetMaterial(edges.left)

	for i = 1, amount do
		local one = seed + step * 0.37 + i * 3.1
		surface.SetDrawColor(236, 232, 214, 50 + 170 * Random(one))
		surface.DrawTexturedRect(Random(one + 0.2) * board.w, y + Random(one + 0.4) * h, S(16) + S(230) * Random(one + 0.6) ^ 4, math.max(1, S(2)))
	end
end

-- What the player sees, taken before the HUD is drawn
local viewName, view, viewMaterial

local function ViewMaterial()
	local name = "zb_tape_" .. ScrW() .. "x" .. ScrH()

	if viewName ~= name then
		viewName = name
		view = GetRenderTarget(name, ScrW(), ScrH())
		viewMaterial = CreateMaterial(name, "UnlitGeneric", {["$basetexture"] = view:GetName(), ["$vertexcolor"] = 1, ["$ignorez"] = 1})
	end

	return viewMaterial
end

hook.Add("RenderScreenspaceEffects", "zb_board_tape", function()
	if not board or not IsValid(board.frame) or board.picture or Low() then return end

	ViewMaterial()
	DrawColorModify(board.view)
	render.CopyRenderTargetToTexture(view)
	board.recorded = true
end)

local function Picture()
	local w, h = board.w, board.h
	local material, u, v = nil, 0, 0 -- u, v: how much of the picture is cut off at both sides

	if board.picture then
		material = zb.BoardArt.Get(board.picture)

		if w / h > 16 / 9 then v = (1 - 16 / 9 / (w / h)) / 2 else u = (1 - w / h / (16 / 9)) / 2 end
	elseif board.recorded then
		material = ViewMaterial()
	end

	if not material then return end
	surface.SetMaterial(material)

	-- u moves instead of the rectangle, so there is no gap at the edge.
	local function Part(from, to, shift)
		from, to = math.Clamp(from, 0, h), math.Clamp(to, 0, h)
		if to <= from then return end

		shift = shift / w
		surface.DrawTexturedRectUV(0, from, w, to - from, u - shift, v + from / h * (1 - 2 * v), 1 - u - shift, v + to / h * (1 - 2 * v))
	end

	local light = board.light or white
	local weave = board.film and not Low() and math.sin(step * 1.9) * S(2) or 0
	surface.SetDrawColor(light)

	if Low() then
		Part(0, h, 0)

		return
	end

	local head = h - S(24) -- the last lines are always broken
	local thin = math.max(2, S(5))
	local from, to = math.floor(bandY - bandTall), math.floor(bandY + bandTall)

	if board.film then
		Part(0, h, jump + weave)
	else
		Part(0, math.min(from, head), jump)
		for y = math.max(from, 0), math.min(to, head) - 1, thin do Part(y, math.min(y + thin, to, head), Shift(y)) end
		Part(math.max(to, 0), head, jump)
		for y = head, h - 1, thin do Part(y, y + thin, jump + ((y - head) / (h - head)) ^ 2 * S(150) + S(8)) end
	end
end

-- Everything behind the names
local function Background()
	local w, h = board.w, board.h

	surface.SetDrawColor(6, 6, 5, Low() and not board.picture and 240 or 255)
	surface.DrawRect(0, 0, w, h)
	Picture()

	Shade("up", 0, 0, w, S(330), 190)
	if board.Shade then board.Shade(w, h) end
	if Low() then return end

	Dirt(0, h, 40 + 16 * board.damage + 190 * static, 0)

	if board.film then
		for i = 1, 4 do
			local one = math.floor(step / 7) + i * 5.3
			surface.SetDrawColor(226, 214, 186, 14 + 40 * Random(one + step))
			surface.DrawRect(Random(one) * w, 0, math.max(1, S(1 + Random(one + 0.3) * 2)), h)
		end

		Black(34 * Random(step + 0.7))
		surface.DrawRect(0, 0, w, h)
		Holes(3, 0, h, 1)
	else
		Dirt(bandY - bandTall * 0.7, bandTall * 1.4, 70, 0.2)
		Dirt(h - S(24), S(24), 120, 0.3)
		Holes(math.Round(9 * board.damage), 0, h, 1)
		Holes(9, bandY - bandTall, bandTall * 2, 2)
		Holes(7, h - S(24), S(24), 3)
	end
end

-- Everything in front of them
local function Foreground()
	if Low() then return end
	local w, h = board.w, board.h
	local material = zb.BoardArt.Get("lines")

	Dirt(0, h, 14 + 60 * static, 0.6)

	if material then
		local gap = math.max(2, math.Round(h / 360))
		surface.SetMaterial(material)
		surface.SetDrawColor(255, 255, 255, 110)
		surface.DrawTexturedRectUV(0, 0, w, h, 0, 0, w / 4, h / gap)
	end

	Shade("up", 0, 0, w, S(130), 150)
	Shade("down", 0, h - S(110), w, S(110), 150)
	Shade("left", 0, 0, S(150), h, 150)
	Shade("right", w - S(150), 0, S(150), h, 150)
end
--//

--\\ Players
-- One name. The bar under the mouse is the only box on the screen. style:
--   letter   width of a letter
--   flip     from right to left
--   near     the ping stands next to the name instead of at the other end of the line
--   plain    no ping
local function Row(parent, ply, x, y, w, h, style)
	local tile = board.AddPlayer(parent, ply)
	local letter = style.letter
	local small = math.max(5, math.Round(letter * 0.8))
	local mine = ply == LocalPlayer()
	local icon = math.max(16, math.Round(letter * 1.2))
	local flip = style.flip

	tile:SetPos(math.floor(x), math.floor(y))
	tile:SetSize(math.floor(w), math.floor(h))
	tile.sound:SetSize(icon, math.floor(h))

	tile.Paint = function(self, wide, high)
		if not IsValid(ply) then return end

		local _, screenY = self:LocalToScreen(0, 0)
		top = screenY

		local lit, silent = self:IsHovered() or self.sound:IsHovered(), ply:IsMuted()
		local ping = style.plain and "" or tostring(ply:Ping() or 0)
		local pingWide = style.plain and 0 or 3 * small + letter
		local name = ply:Name()
		local limit = wide - pingWide - icon - letter * 0.5
		local nameWide = ui.Wide(name, letter, limit)
		local textY, pingY = (high - ui.Tall(letter)) / 2, (high - ui.Tall(small)) / 2 + (letter - small) * 0.45

		-- Places from the outer end of the line
		local iconAt = style.near and nameWide + pingWide + letter * 0.4 or wide - icon
		local pingAt = style.near and nameWide + letter or wide - icon - letter * 0.6
		local used = style.near and iconAt + icon or wide

		if lit then
			surface.SetDrawColor(bar)
			surface.DrawRect(flip and wide - used - letter * 0.3 or 0, 0, used + letter * 0.3, high)
		end

		ui.Write(name, letter, flip and wide or 0, textY, lit and ink or silent and grey or mine and white or bone, flip and right or left, limit)

		if not style.plain then
			-- Next to the name it starts there, at the end of the line it ends there.
			local toLeft = flip == style.near
			ui.Write(ping, small, flip and wide - pingAt or pingAt, pingY, lit and ink or grey, toLeft and right or left)
		end

		local iconX = math.Round(flip and wide - iconAt - icon or iconAt)
		if self.sound:GetX() ~= iconX then self.sound:SetPos(iconX, 0) end
		if lit or silent then
			Icon(silent and muted or speaker, icon, iconX, math.Round((high - icon) / 2), silent and alarm or ink)
		end

		top = 0
	end

	return tile
end

local function Scroll(x, y, w, h)
	local scroll = vgui.Create("DScrollPanel", board.frame)
	scroll:SetPos(math.floor(x), math.floor(y))
	scroll:SetSize(math.floor(w), math.floor(h))
	scroll.Paint = function() end

	local grip = scroll:GetVBar()
	grip:SetWide(math.max(8, S(12)))
	grip:SetHideButtons(true)
	grip.Paint = function() end
	grip.btnGrip.Paint = function(_, wide, high)
		surface.SetDrawColor(grey)
		surface.DrawRect(wide / 2, 0, wide / 2, high)
	end

	return scroll
end

-- Height of a line and number of columns, so that everybody fits. most: how many columns there may be
local function Measure(amount, h, most, normal)
	local least = math.max(S(24), 18)

	for count = 1, most do
		local tall = math.min(S(normal), math.floor(h / math.max(1, math.ceil(amount / count))))
		if tall >= (count < most and math.max(S(34), 18) or least) then return tall, count end
	end

	return least, most
end

-- Names below each other
local function List(list, x, y, w, h, tall, count, style)
	local gap = S(40)
	local rows = math.ceil(#list / count)
	local lineW = math.min(S(style.wide or 720), (w - gap * (count - 1)) / count)
	local parent, used = board.frame, lineW * count + gap * (count - 1)

	style.letter = math.floor(tall * 0.46)

	local startX, startY = style.flip and x + w - used or x, y
	if rows * tall > h + 1 then
		parent = Scroll(startX, y, used + S(20), h)
		startX, startY = 0, 0
	end

	for i, ply in ipairs(list) do
		local column, row = math.floor((i - 1) / rows), (i - 1) % rows
		if style.flip then column = count - 1 - column end
		Row(parent, ply, startX + column * (lineW + gap), startY + row * tall, lineW, tall, style)
	end
end

-- Lines of names with different lengths. Returns {{ply, wide}, ..., wide =} for each line.
local function Flow(list, letter, w, plain)
	local rows, gap = {{wide = 0}}, letter * 1.4
	local small = math.max(5, math.Round(letter * 0.8))
	local rest = (plain and 0 or 3 * small + letter) + math.max(16, math.Round(letter * 1.2)) + letter * 0.5

	for _, ply in ipairs(list) do
		local wide = math.ceil(math.min(ui.Wide(ply:Name(), letter), letter * 24) + rest)
		local row = rows[#rows]

		if #row > 0 and row.wide + gap + wide > w then
			row = {wide = 0}
			rows[#rows + 1] = row
		end

		row.wide = row.wide + (#row > 0 and gap or 0) + wide
		row[#row + 1] = {ply, wide}
	end

	return rows, gap
end
--//

--\\ Parts of the screen
local function Elapsed()
	if zb.ROUND_STATE ~= 1 then return "--:--" end

	return string.FormattedTime(math.max(0, CurTime() - zb.ROUND_START), "%02i:%02i")
end

-- Round time with the map and the date, like the stamp of a camera
local function Stamp(x, align)
	local big, small = ui.Letter(96), ui.Letter(42)
	local y = S(64)

	ui.Write(Elapsed(), big, x, y, bone, align)
	ui.Write(game.GetMap(), small, x, y + ui.Tall(big) * 0.98, grey, align, board.w * 0.3)
	ui.Write(os.date("%d.%m.%Y %H:%M"), small, x, y + ui.Tall(big) * 0.98 + ui.Tall(small) * 0.92, grey, align)
end

-- Biggest letters that fit
local function Fitting(text, size, w)
	local letter = ui.Letter(size)
	local wide = ui.Wide(text, letter)

	return wide > w and math.max(6, math.floor(letter * w / wide)) or letter
end

local function Title()
	local title = zb.GetModeTitle() or hg.L("mode-themes.title_default")

	return (title:gsub(" | ", ": ")) -- "Homicide | Standard"
end

-- Spectators in the lower left corner, up to the buttons. Takes the space of both from b.tall.
local function Audience(b)
	local letter = ui.Letter(40)
	local tall = math.ceil(letter * 2.2)

	if #b.watchers == 0 then
		b.tall = b.tall - tall - S(18)

		return function() end
	end

	local label = hg.L("mode-themes.watchers")
	local x = b.x + ui.Wide(label, letter) + letter
	local w = b.buttons - S(40) - x
	local rows, gap = Flow(b.watchers, letter, w, true)
	local shown = math.min(#rows, 3)
	local y = b.y + b.tall - shown * tall

	b.tall = b.tall - shown * tall - S(18)

	local parent, startX, startY = b.frame, x, y
	if #rows > shown then parent, startX, startY = Scroll(x, y, w + S(20), shown * tall), 0, 0 end

	for i, row in ipairs(rows) do
		local at = startX
		for _, one in ipairs(row) do
			Row(parent, one[1], at, startY + (i - 1) * tall, one[2], tall, {letter = letter, near = true, plain = true})
			at = at + one[2] + gap
		end
	end

	return function() ui.Write(label, letter, b.x, y + (tall - ui.Tall(letter)) / 2, faint) end
end

local layouts = {}

function layouts.list(b)
	local flip = b.side == "right"
	local y = S(206)
	local h = b.y + b.tall - y
	local tall, count = Measure(#b.players, h, 3, 46)

	-- More columns reach below the round time.
	if count > 1 then
		y, h = y + S(50), h - S(50)
		tall, count = Measure(#b.players, h, 3, 46)
	end

	local w = count == 1 and b.wide * 0.5 or b.wide
	local used = math.min(S(720) * count + S(40) * (count - 1), w)
	local start = flip and b.x + b.wide - used or b.x
	List(b.players, start, y, w, h, tall, count, {})

	local title = Title()
	local letter = Fitting(title, 96, flip and count == 1 and used or b.wide * 0.62)

	-- The names stand on the dark side of the picture, more columns need more darkness.
	b.Shade = function(wide, high)
		local dark = used + S(300)
		Black(count > 1 and 150 or 0)
		surface.DrawRect(0, 0, wide, high)
		for _ = 1, b.picture and 1 or 2 do
			Shade(flip and "right" or "left", flip and wide - dark - b.x or 0, 0, dark + b.x, high, b.picture and 235 or 190)
		end
	end

	return function()
		if flip and count > 1 then
			ui.Write(title, letter, start + used, S(64), b.color, right)
		else
			ui.Write(title, letter, start, S(64), b.color)
		end

		Stamp(flip and b.x or b.x + b.wide, flip and left or right)
	end
end

function layouts.teams(b)
	local groups = {{list = {}, team = 0, flip = b.swap}, {list = {}, team = 1, flip = not b.swap}}
	if b.extra then groups[3] = {list = {}, team = b.extra[1], extra = true} end

	-- Everybody else is only watching.
	for _, ply in ipairs(b.players) do
		local found

		for _, group in ipairs(groups) do
			if ply:Team() == group.team then found = group.list end
		end

		table.insert(found or b.watchers, ply)
	end

	local audience = Audience(b)
	if groups[3] and #groups[3].list == 0 then groups[3] = nil end

	local bottom = b.y + b.tall
	local gap = S(60)
	local w = (b.wide - gap * (#groups - 1)) / #groups
	local most = #groups == 2 and 2 or 1
	local longest = 0
	for _, group in ipairs(groups) do longest = math.max(longest, #group.list) end

	-- The lists grow upwards into the picture when there are many players.
	local tall, count = Measure(longest, bottom - S(620), most, 42)
	if tall < math.max(S(30), 18) then tall, count = Measure(longest, bottom - S(330), most, 34) end

	local used = math.min(math.ceil(longest / count) * tall, bottom - S(330))
	local y = math.min(S(630), bottom - used)

	for i, group in ipairs(groups) do
		local theme = hg.MenuTheme.teams and hg.MenuTheme.teams[group.team]
		group.title = group.extra and hg.L(b.extra[2]) or theme and hg.L(theme.key) or ""
		group.color = group.extra and b.extra[3] or b.teams[i]
		group.x = b.x + (group.extra and 1 or group.flip and #groups - 1 or 0) * (w + gap)
		group.letter = Fitting(group.title, 84, w)
		if #group.list > 0 then List(group.list, group.x, y, w, bottom - y, tall, count, {near = true, flip = group.flip or nil, wide = 860}) end
	end

	b.Shade = function(wide, high)
		if y < S(600) then
			Black(170)
			surface.DrawRect(0, y - S(100), wide, high)
			Shade("down", 0, y - S(300), wide, S(200), 170)
		end
	end

	return function()
		for _, group in ipairs(groups) do
			ui.Write(group.title, group.letter, group.flip and group.x + w or group.x, y - ui.Tall(group.letter) * 0.98, group.color, group.flip and right or left)
		end

		ui.Write(Title(), ui.Letter(42), b.x, S(74), grey, left, b.wide * 0.34)
		Stamp(b.w / 2, center)
		audience()
	end
end

function layouts.credits(b)
	local bottom = b.y + b.tall - S(16)
	local most = bottom - S(330)
	local size, rows, gap, tall = 60

	-- As big as possible. The lists may use the lower half, more only when the letters get too small.
	for _, space in ipairs({bottom - S(600), most}) do
		size = 60

		repeat
			local letter = ui.Letter(size)
			tall = math.ceil(letter * 2.25)
			rows, gap = Flow(b.players, letter, b.wide * 0.9)
			size = size - 2
		until #rows * tall <= space or size < (space == most and 24 or 40)

		if #rows * tall <= space then break end
	end

	local letter = ui.Letter(size + 2)
	local h = math.min(#rows * tall, most)
	local y = bottom - h
	local parent, startX, startY = b.frame, b.x, y
	if #rows * tall > h + 1 then parent, startX, startY = Scroll(b.x, y, b.wide + S(20), h), 0, 0 end

	for i, row in ipairs(rows) do
		local x = startX + (b.wide - row.wide) / 2
		for _, one in ipairs(row) do
			Row(parent, one[1], x, startY + (i - 1) * tall, one[2], tall, {letter = letter, near = true})
			x = x + one[2] + gap
		end
	end

	local title = Title()
	local big = Fitting(title, 112, b.wide * 0.9)

	b.Shade = function(wide, high)
		if y < S(560) then -- the names stand on the bright part of the picture
			Black(120)
			surface.DrawRect(0, 0, wide, high)
		end

		Shade("down", 0, y - S(420), wide, high - y + S(420), 255)
		Shade("down", 0, y - S(200), wide, high - y + S(200), 200)
	end

	return function()
		ui.Write(title, big, b.w / 2, y - ui.Tall(big) - S(10), b.color, center)
		Stamp(b.x + b.wide, right)
	end
end
--//

-- Text button for the lower right corner. on: function that says if it is switched on
function ui.StyleButton(button, on)
	button:SetText("")

	local letter = ui.Letter(40)
	local label = ""

	function button:SetLabel(text)
		label = text
		self:SetSize(ui.Wide(on and "[x] " .. text or text, letter) + letter, math.ceil(letter * 2.2))
	end

	button.Paint = function(self, w, h)
		local lit, active = self:IsHovered(), on and on()
		local _, screenY = self:LocalToScreen(0, 0)
		top = screenY

		if lit then
			surface.SetDrawColor(bar)
			surface.DrawRect(0, 0, w, h)
		end

		ui.Write(on and (active and "[x] " or "[ ] ") .. label or label, letter, letter / 2, (h - ui.Tall(letter)) / 2, lit and ink or active and alarm or grey)
		top = 0
	end
end

-- b: frame, players, watchers, AddPlayer(parent, ply), w, h, buttons (left edge of the buttons), info() (small text in the lower left corner)
-- Returns the functions that paint behind and in front of the names.
function zb.OpenBoard(b, name)
	local tape = zb.Boards[name] or zb.Boards.default

	for key, value in pairs(tape) do b[key] = value end
	b.damage = b.damage or 1
	b.color = b.color or alarm
	b.born = RealTime()
	b.x, b.y = S(120), S(60)
	b.wide = b.w - 2 * b.x
	b.tall = b.h - b.y - S(84)

	-- Dark places get brighter and bright ones darker, like a camera does it.
	if b.grade then
		local light = render.GetLightColor(EyePos())
		b.view = table.Copy(b.grade)
		b.view["$pp_colour_contrast"] = b.grade["$pp_colour_contrast"] * math.Clamp(0.5 / (0.12 + (light.x + light.y + light.z) / 3), 0.75, 2.6)
	end

	board = b
	ui.ClearCache()

	-- Teams move players to the spectators first.
	local audience = b.layout ~= "teams" and Audience(b)
	local paint = layouts[b.layout](b)
	local small = ui.Letter(28)

	return function()
		Wind()
		Background()

		if static < 0.8 then
			paint()
			if audience then audience() end
			ui.Write(b.info(), small, b.x, b.h - S(56), faint, left, b.wide)
		end
	end, Foreground
end
