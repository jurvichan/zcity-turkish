-- Scoreboards. GM:ScoreboardShow in cl_init.lua opens a window over the whole screen with the join and mute buttons,
-- the layout of the active mode draws everything else. Modes without a layout get zb.Boards.default.
--
-- zb.Boards.<theme name> = function(b) end
--   b.players, b.watchers      everyone who may be listed
--   b.w, b.h                   size of the screen
--   b.x, b.y, b.wide, b.tall   free space for the players. The title, the spectators and the buttons are outside of it.
--   b.buttons                  left edge of the mute buttons
--   b.Paint(w, h)              set it to draw the scene and the title behind the players
--
-- Theme names are the ones in cl_mode_themes.lua. The texts are "mode-themes.title_<name>", "players_<name>" and "watchers_<name>".
-- Never show who is alive, who has a role or how many kills somebody has: players would open the board to find the traitor.

zb.Boards = {}

local ui = {}
zb.BoardUI = ui

local left, center, right = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT
local top = TEXT_ALIGN_TOP

--\\ Sizes and time
-- Pixels on a 1920x1080 screen
function ui.S(size)
	return math.Round(size * math.min(ScrW() / 1920, ScrH() / 1080))
end

local S = ui.S

function ui.Low()
	return hg.ConVars.potatopc:GetBool()
end

-- Seconds for everything that moves. It stands still in low-end mode.
function ui.Now()
	return ui.Low() and 0 or RealTime()
end

-- Same number between 0 and 1 for the same input, for things that should look random but not change every frame
function ui.Random(seed)
	return (math.sin(seed * 127.1 + 311.7) * 43758.5453) % 1
end

local Random = ui.Random
--//

--\\ Text
local faces = {mono = "Courier New", serif = "Georgia", impact = "Impact", comic = "Comic Sans MS", hand = "Segoe Print"}
local weights = {main = 500, bold = 800, mono = 700, serif = 700, impact = 400, comic = 700, hand = 700}
local fonts, fitted = {}, {}
local shadow = Color(0, 0, 0, 230)

-- face: main and bold use the font the player picked, the others are listed above. blur: for the shadow behind the text
function ui.Font(face, size, blur)
	size = math.max(face == "impact" and 14 or 13, S(size))

	local family = faces[face] or GetConVar("hg_font"):GetString()
	if family == "" then family = "Bahnschrift" end

	local key = family .. face .. size .. (blur and "blur" or "")
	if not fonts[key] then
		fonts[key] = "ZB_Board_" .. key
		surface.CreateFont(fonts[key], {
			font = family,
			extended = true,
			size = size,
			weight = weights[face],
			antialias = true,
			blursize = blur and math.max(2, math.Round(size / 11)) or 0,
		})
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

function ui.Tall(face, size)
	surface.SetFont(ui.Font(face, size))
	local _, tall = surface.GetTextSize("Ğy")

	return tall
end

function ui.Wide(text, face, size)
	surface.SetFont(ui.Font(face, size))

	return (surface.GetTextSize(text))
end

-- Text on a soft shadow, so it needs no box behind it. width: longest text, the rest is cut
-- glow: colour of the shadow, false for none
function ui.Write(text, face, size, x, y, color, alignX, alignY, width, glow)
	local font = ui.Font(face, size)

	alignX, alignY = alignX or left, alignY or top
	if width then text = ui.Fit(text, font, width) end

	if glow ~= false then
		if ui.Low() then
			draw.SimpleText(text, font, x + 1, y + 1, shadow, alignX, alignY)
		else
			local soft = ui.Font(face, size, true)
			draw.SimpleText(text, soft, x, y, glow or shadow, alignX, alignY)
			draw.SimpleText(text, soft, x, y, glow or shadow, alignX, alignY)
		end
	end

	return draw.SimpleText(text, font, x, y, color, alignX, alignY)
end

-- Comic style text with a thick outline
function ui.Outlined(text, face, size, x, y, color, alignX, alignY, outline, thick)
	local font = ui.Font(face, size)

	for i = 0, 7 do
		local angle = i * math.pi / 4
		draw.SimpleText(text, font, x + math.Round(math.cos(angle) * thick), y + math.Round(math.sin(angle) * thick), outline, alignX, alignY)
	end

	return draw.SimpleText(text, font, x, y, color, alignX, alignY)
end

-- kind: title, players or watchers
function ui.Label(b, kind)
	return hg.L("mode-themes." .. kind .. "_" .. b.name)
end

function ui.Elapsed()
	if zb.ROUND_STATE ~= 1 then return "--:--" end

	return string.FormattedTime(math.max(0, CurTime() - zb.ROUND_START), "%02i:%02i")
end

-- Name of the mode and its slogan
function ui.Subtitle()
	local slogan, mode = zb.GetModeSlogan(), zb.GetModeTitle() or ""

	return slogan ~= "" and mode .. "  •  " .. slogan or mode
end
--//

--\\ Shapes and pictures
-- The same Color for the same numbers, so drawing does not create new ones every frame. Never change what it returns.
local tints = {}

function ui.Tint(r, g, b)
	local key = r * 65536 + g * 256 + b
	tints[key] = tints[key] or Color(r, g, b)

	return tints[key]
end

function ui.Rect(x, y, w, h, color, alpha)
	surface.SetDrawColor(color.r, color.g, color.b, alpha or color.a)
	surface.DrawRect(x, y, w, h)
end

local gradients = {up = Material("vgui/gradient-u"), down = Material("vgui/gradient-d"), left = Material("vgui/gradient-l"), right = Material("vgui/gradient-r")}

-- from: the side with the full colour
function ui.Gradient(from, x, y, w, h, color, alpha)
	surface.SetMaterial(gradients[from])
	surface.SetDrawColor(color.r, color.g, color.b, alpha or color.a)
	surface.DrawTexturedRect(x, y, w, h)
end

-- Picture from tools/make_board_art.py with its corner at x, y
function ui.Art(name, x, y, w, h, color, alpha)
	local material = zb.BoardArt.Get(name)
	if not material then return end

	surface.SetMaterial(material)
	surface.SetDrawColor(color.r, color.g, color.b, alpha or color.a)
	surface.DrawTexturedRect(x, y, w, h)
end

-- The same around its middle, angle is counterclockwise
function ui.Stamp(name, x, y, w, h, color, alpha, angle)
	local material = zb.BoardArt.Get(name)
	if not material then return end

	surface.SetMaterial(material)
	surface.SetDrawColor(color.r, color.g, color.b, alpha or color.a)
	surface.DrawTexturedRectRotated(x, y, w, h, angle or 0)
end

-- A picture that repeats every size pixels
function ui.Repeat(name, x, y, w, h, size, color, alpha, moveX, moveY)
	local material = zb.BoardArt.Get(name)
	if not material then return end

	moveX, moveY = moveX or 0, moveY or 0
	surface.SetMaterial(material)
	surface.SetDrawColor(color.r, color.g, color.b, alpha or color.a)
	surface.DrawTexturedRectUV(x, y, w, h, moveX, moveY, moveX + w / size, moveY + h / size)
end

local Art, Stamp = ui.Art, ui.Stamp

-- Line with soft edges
function ui.Line(x1, y1, x2, y2, size, color, alpha)
	local wide, high = x2 - x1, y2 - y1

	Stamp("line", (x1 + x2) / 2, (y1 + y2) / 2, math.sqrt(wide * wide + high * high) + math.max(1, size * 0.5), math.max(2, size * 1.4), color, alpha, -math.deg(math.atan2(high, wide)))
end

-- Line through a list of {x =, y =}. closed: back to the first point
function ui.Trail(points, size, color, alpha, closed)
	for i = 1, #points - 1 do
		ui.Line(points[i].x, points[i].y, points[i + 1].x, points[i + 1].y, size, color, alpha)
	end

	-- Thick lines get round joints.
	if size > S(14) and not alpha then
		for _, point in ipairs(points) do Stamp("disc", point.x, point.y, size * 1.06, size * 1.06, color) end
	end

	if closed then ui.Line(points[#points].x, points[#points].y, points[1].x, points[1].y, size, color, alpha) end
end

-- Points of a curve from one place to another that is pulled towards the third one
function ui.Curve(x1, y1, x2, y2, pullX, pullY, steps)
	local points = {}

	for i = 0, steps do
		local t = i / steps
		local a, c, d = (1 - t) ^ 2, 2 * t * (1 - t), t * t
		points[#points + 1] = {x = a * x1 + c * pullX + d * x2, y = a * y1 + c * pullY + d * y2}
	end

	return points
end

-- Shapes for pictures and fills, inside a square from 0 to 1. They have to be convex and clockwise.
local shapes = {}

local function Round(sides, radiusX, radiusY, turn)
	local points = {}

	for i = 0, sides - 1 do
		local angle = math.rad(i / sides * 360 + (turn or -90))
		points[#points + 1] = {0.5 + math.cos(angle) * radiusX, 0.5 + math.sin(angle) * radiusY}
	end

	return points
end

shapes.disc = Round(40, 0.5, 0.5)
shapes.hex = Round(6, 0.5, 0.5)
shapes.oval = Round(40, 0.4, 0.5)
shapes.square = {{0, 0}, {1, 0}, {1, 1}, {0, 1}}
shapes.shard = {{0.26, 0}, {1, 0}, {0.74, 1}, {0, 1}}
shapes.shield = {{0.05, 0.1}, {0.5, 0}, {0.95, 0.1}, {0.94, 0.42}, {0.86, 0.64}, {0.7, 0.85}, {0.5, 1}, {0.3, 0.85}, {0.14, 0.64}, {0.06, 0.42}}
shapes.potato = {}
for i = 0, 35 do
	local angle = math.rad(i * 10 - 90)
	shapes.potato[i + 1] = {
		0.5 + math.cos(angle) * (0.47 + 0.03 * math.cos(2 * angle + 0.9)),
		0.5 + math.sin(angle) * (0.44 + 0.05 * math.cos(2 * angle - 0.7)),
	}
end

function ui.Shape(name, x, y, w, h)
	local poly = {}
	for _, point in ipairs(shapes[name]) do poly[#poly + 1] = {x = x + point[1] * w, y = y + point[2] * h} end

	return poly
end

-- Corners as x, y, x, y, ... in clockwise order
function ui.Poly(...)
	local points, poly = {...}, {}
	for i = 1, #points, 2 do poly[#poly + 1] = {x = points[i], y = points[i + 1]} end

	return poly
end

function ui.Fill(poly, color, alpha)
	draw.NoTexture()
	surface.SetDrawColor(color.r, color.g, color.b, alpha or color.a)
	surface.DrawPoly(poly)
end

-- Turns and scales everything until ui.Pop around a point of the panel. Do not put one inside another.
local matrix, offset, turn = Matrix(), Vector(), Angle()

function ui.Push(panel, x, y, angle, scale, moveX, moveY)
	local screenX, screenY = panel:LocalToScreen(0, 0)
	x, y = x + screenX, y + screenY

	matrix:Identity()
	offset:SetUnpacked(x + (moveX or 0), y + (moveY or 0), 0)
	matrix:Translate(offset)
	turn:SetUnpacked(0, angle, 0)
	matrix:Rotate(turn)
	offset:SetUnpacked(scale, scale, 1)
	matrix:Scale(offset)
	offset:SetUnpacked(-x, -y, 0)
	matrix:Translate(offset)

	render.PushFilterMag(TEXFILTER.ANISOTROPIC)
	render.PushFilterMin(TEXFILTER.ANISOTROPIC)
	cam.PushModelMatrix(matrix)
end

function ui.Pop()
	cam.PopModelMatrix()
	render.PopFilterMag()
	render.PopFilterMin()
end

-- Dark edges and the colour of the scene over the blurred game
function ui.Backdrop(b, color, alpha, edge)
	hg.DrawBlur(b.frame, 6)
	ui.Rect(0, 0, b.w, b.h, color, alpha)
	Art("vignette", 0, 0, b.w, b.h, edge or color_black, 235)
end
--//

--\\ Players
local pingColors = {Color(110, 230, 120), Color(240, 215, 80), Color(255, 150, 60), Color(255, 80, 80)}
local iconColor, mutedColor, badgeColor = Color(255, 255, 255), Color(255, 90, 90), Color(0, 0, 0, 170)

function ui.PingColor(ply)
	local ping = ply:Ping() or 0

	return pingColors[ping < 60 and 1 or ping < 110 and 2 or ping < 180 and 3 or 4]
end

function ui.CaptionTall(face, size)
	return ui.Tall(face, size) + ui.Tall("bold", size * 0.72)
end

-- Name with the ping below it, around x
function ui.Caption(ply, face, size, x, y, width, color, glow)
	ui.Write(ply:Name(), face, size, x, y, color, center, top, width, glow)
	y = y + ui.Tall(face, size)

	local small, ping = size * 0.72, tostring(ply:Ping() or 0)
	local dot = math.max(5, S(8))
	local wide = ui.Wide(ping, "bold", small)

	Stamp("disc", x - wide / 2 - dot * 0.2, y + ui.Tall("bold", small) / 2, dot, dot, ui.PingColor(ply))
	ui.Write(ping, "bold", small, x + dot / 2 + S(1), y, color, center, top, nil, glow)
end

-- Runs paint only inside the shape
local function Masked(poly, paint)
	render.SetStencilWriteMask(255)
	render.SetStencilTestMask(255)
	render.SetStencilReferenceValue(1)
	render.SetStencilPassOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)
	render.ClearStencil()
	render.SetStencilEnable(true)

	render.SetStencilCompareFunction(STENCIL_NEVER)
	render.SetStencilFailOperation(STENCIL_REPLACE)
	ui.Fill(poly, color_white)

	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilFailOperation(STENCIL_KEEP)
	paint()
	render.SetStencilEnable(false)
end

-- Picture of a player cut into a shape. Returns the function that draws it. Low-end mode shows the first letter instead of loading a picture.
local function Face(tile, ply, shape, x, y, w, h)
	local poly = ui.Shape(shape, x, y, w, h)
	local size = math.ceil(math.max(w, h))

	if ui.Low() then
		local letter = utf8.sub(utf8.force(ply:Name()), 1, 1)

		return function()
			ui.Fill(poly, hg.MenuTheme.row, 255)
			ui.Write(letter, "bold", size / math.max(S(100), 1) * 50, x + w / 2, y + h / 2, color_white, center, center)
		end
	end

	local avatar = vgui.Create("AvatarImage", tile)
	avatar:SetPos(math.floor(x + (w - size) / 2), math.floor(y + (h - size) / 2))
	avatar:SetSize(size, size)
	avatar:SetPlayer(ply, size > 64 and 184 or 64)
	avatar:SetMouseInputEnabled(false)
	avatar:SetPaintedManually(true)

	local function Paint() avatar:PaintManual() end

	return function()
		if IsValid(avatar) then Masked(poly, Paint) end
	end
end

-- One player. x, y, w and h are the tile that reacts to the mouse. look:
--   face = {shape, x, y, w, h}   picture of the player inside the tile
--   badge = {x, y}               middle of the mute button
--   back, front                  function(ply, hover, w, h), drawn before and after the picture. hover goes from 0 to 1.
--   tilt, sway, bob              angle, angle of the slow swinging, pixels of the slow floating
--   pivot                        height of the point it turns around, 0 is the top edge
--   grow                         how much bigger it gets under the mouse, 0.08 by default
local opened = 0

function ui.Token(b, parent, ply, x, y, w, h, look)
	local tile = b.AddPlayer(parent, ply)
	tile:SetPos(math.floor(x), math.floor(y))
	tile:SetSize(math.floor(w), math.floor(h))

	b.tokens = (b.tokens or 0) + 1
	opened = b.tokens == 1 and RealTime() or opened

	local seed = b.tokens
	local born = opened + math.min(seed * 0.012, 0.35)
	local free = parent == b.frame
	local paintFace = look.face and Face(tile, ply, unpack(look.face))
	local size = math.max(18, S(24))
	local badgeX, badgeY = look.badge[1], look.badge[2]
	local hover = 0

	tile.sound:SetSize(size, size)
	tile.sound:SetPos(math.Clamp(math.floor(badgeX - size / 2), 0, math.floor(w) - size), math.Clamp(math.floor(badgeY - size / 2), 0, math.floor(h) - size))
	badgeX, badgeY = tile.sound:GetX() + size / 2, tile.sound:GetY() + size / 2

	tile.OnCursorEntered = function(self) self:MoveToFront() end
	tile.Paint = function(self, wide, high)
		if not IsValid(ply) then return end

		local target = (self:IsHovered() or self.sound:IsHovered()) and 1 or 0
		local now, open, scale = ui.Now(), 1, 1

		if ui.Low() then
			hover = target
		else
			hover = math.Approach(hover, target, FrameTime() * 8)
			open = math.Clamp((RealTime() - born) / 0.3, 0, 1)
			open = 1 - (1 - open) ^ 3
			scale = (0.6 + 0.4 * open) * (1 + (look.grow or 0.08) * hover)
		end

		if open == 0 then return end

		local angle = (look.tilt or 0) * (1 - hover) + (look.sway or 0) * math.sin(now * 1.3 + seed * 1.7)
		local float = (look.bob or 0) * math.sin(now * 1.6 + seed * 2.3)
		local clipping = free and DisableClipping(true)

		ui.Push(self, wide / 2, look.pivot or high / 2, angle, scale, 0, float)
		if look.back then look.back(ply, hover, wide, high) end
		if paintFace then paintFace() end
		if look.front then look.front(ply, hover, wide, high) end

		local muted = ply:IsMuted()
		Stamp("disc", badgeX, badgeY, size, size, badgeColor)
		Stamp(muted and "mute" or "sound", badgeX, badgeY, size * 0.66, size * 0.66, muted and mutedColor or iconColor, (muted or self.sound:IsHovered()) and 255 or 150 + 80 * hover)
		ui.Pop()

		if free then DisableClipping(clipping) end
	end

	return tile
end

-- Picture with the name and the ping below, the usual player. style:
--   shape, part            shape of the picture and its size compared to the tile (0.8 by default)
--   face, size, color      the name. glow: its shadow
--   ring                   colour of the ring around round pictures
--   back, front            function(ply, hover, x, y, size), x and y are the middle of the picture
--   tilt, sway, bob, grow  see ui.Token
function ui.PersonTall(style, w)
	return math.floor(w * (style.part or 0.8) + S(style.gap or 10)) + ui.CaptionTall(style.face or "bold", style.size or 20)
end

function ui.Person(b, parent, ply, x, y, w, h, style)
	local size = math.floor(w * (style.part or 0.8))
	local middleX, middleY = w / 2, size / 2
	local mine = ply == LocalPlayer()
	local ring, color = style.ring, style.color or color_white
	local captionY = size + S(style.gap or 10)

	return ui.Token(b, parent, ply, x, y, w, h, {
		face = {style.shape or "disc", middleX - size / 2, 0, size, size},
		badge = {middleX + size * 0.36, size * 0.86},
		tilt = style.tilt, sway = style.sway, bob = style.bob, grow = style.grow,
		back = function(target, hover)
			if style.back then style.back(target, hover, middleX, middleY, size) end
		end,
		front = function(target, hover)
			if ring then
				Stamp("ring", middleX, middleY, size * 1.1, size * 1.1, (hover > 0.5 or mine) and color_white or ring)
			end
			if style.front then style.front(target, hover, middleX, middleY, size) end
			ui.Caption(target, style.face or "bold", style.size or 20, middleX, captionY, w * 1.05, color, style.glow)
		end,
	})
end
--//

--\\ Places for the players
function ui.Scroll(b, x, y, w, h)
	local scroll = vgui.Create("DScrollPanel", b.frame)
	scroll:SetPos(math.floor(x), math.floor(y))
	scroll:SetSize(math.floor(w), math.floor(h))
	scroll.Paint = function() end

	local bar = scroll:GetVBar()
	bar:SetWide(math.max(8, S(12)))
	bar:SetHideButtons(true)
	bar.Paint = function() end
	bar.btnGrip.Paint = function(_, wide, high)
		draw.RoundedBox(wide / 2, wide / 4, 0, wide / 2, high, hg.MenuTheme.line)
	end

	return scroll
end

-- Rows that are shifted against each other, like a honeycomb. Players are as big as possible, the area scrolls when even the smallest size does not fit.
-- make(parent, ply, x, y, w, h, index). size:
--   max, min      width of a player
--   tall(w)       its height
--   gap, line     space between players and between rows, negative when rows may overlap
--   bend(t, row)  how much lower the row hangs at t, 0 is the left and 1 the right edge
--   loose         0 to 1, moves everybody a bit out of the line
--   snake         every second row runs from right to left
--   align         left, center or right
-- Returns the places in the order of the list, the width of a player and if the area scrolls.
function ui.Cluster(b, x, y, w, h, list, size, make)
	local bend = size.bend or function() return 0 end
	local least = math.max(S(size.min), math.Round(size.min * 0.7))
	local extra = 0
	for i = 0, 10 do extra = math.max(extra, bend(i / 10, 1), bend(i / 10, 2)) end
	if #list == 0 then return {}, S(size.max) end

	-- Small players stand closer together.
	local gap, line
	local function Space(tileW)
		local part = 0.4 + 0.6 * tileW / math.max(least, S(size.max))
		gap, line = math.Round(S(size.gap or 14) * part), math.Round(S(size.line or size.gap or 14) * part)
	end

	local function Rows(tileW, columns)
		local rows, rest = {}, #list

		while rest > 0 do
			local amount = math.min(rest, columns - (#rows % 2 == 1 and columns > 2 and 1 or 0))
			rows[#rows + 1] = amount
			rest = rest - amount
		end

		return rows, #rows * (size.tall(tileW) + line) - line + extra
	end

	local tileW, rows, used, columns = math.max(least, S(size.max))
	while true do
		Space(tileW)
		columns = math.max(1, math.floor((w + gap) / (tileW + gap)))
		rows, used = Rows(tileW, columns)
		if used <= h or tileW <= least then break end
		tileW = math.max(least, tileW - 2)
	end

	-- The same number of rows with less players in the first one, so the last row is not nearly empty.
	while columns > 1 do
		local fewer, height = Rows(tileW, columns - 1)
		if #fewer > #rows or height > math.max(h, used) then break end
		rows, columns = fewer, columns - 1
	end

	local scrolls = used > h + 1
	local parent, offsetX, offsetY = b.frame, x, y + math.max(0, (h - used) / 2)
	if scrolls then parent, offsetX, offsetY, w = ui.Scroll(b, x, y, w, h), 0, 0, w - S(20) end

	local places, tileH, index = {}, size.tall(tileW), 0
	for row, amount in ipairs(rows) do
		local rowW = amount * (tileW + gap) - gap
		local start = size.align == left and (row % 2 == 0 and columns > 2 and (tileW + gap) / 2 or 0)
			or size.align == right and w - rowW - (row % 2 == 0 and columns > 2 and (tileW + gap) / 2 or 0)
			or (w - rowW) / 2

		for i = 1, amount do
			index = index + 1

			local column = size.snake and row % 2 == 0 and amount - i or i - 1
			local loose = (size.loose or 0) * math.min(gap, line)
			local tileX = start + column * (tileW + gap) + (Random(index) - 0.5) * loose
			local tileY = (row - 1) * (tileH + line) + bend((tileX + tileW / 2) / w, row) + (Random(index + 50) - 0.5) * loose

			tileX = math.Clamp(tileX, 0, math.max(0, w - tileW))
			places[index] = {x = offsetX + tileX, y = offsetY + math.max(0, tileY), row = row}
		end
	end

	for i, ply in ipairs(list) do make(parent, ply, places[i].x, places[i].y, tileW, tileH, i) end

	return places, tileW, scrolls, tileH
end

-- Fills an oval from the middle. size: max, min, tall(w), gap, hole (radius that stays free)
-- Everybody goes into rows when there is not enough space, the last value is true then.
function ui.Disk(b, x, y, w, h, list, size, make)
	local gap, hole = S(size.gap or 10), S(size.hole or 0)
	local least = math.max(S(size.min), math.Round(size.min * 0.7))

	for tileW = math.max(least, S(size.max)), least, -2 do
		local tileH = size.tall(tileW)
		local stepX, stepY = tileW + gap, size.step and size.step(tileW) or tileH + gap
		local radiusX, radiusY = w / 2, h / 2
		local places = {}

		for row = -math.ceil(radiusY / stepY), math.ceil(radiusY / stepY) do
			for column = -math.ceil(radiusX / stepX) - 1, math.ceil(radiusX / stepX) do
				local placeX, placeY = (column + (row % 2) / 2) * stepX, row * stepY
				local far = math.sqrt(((math.abs(placeX) + tileW * 0.35) / radiusX) ^ 2 + ((math.abs(placeY) + tileH * 0.35) / radiusY) ^ 2)
				local fits = math.abs(placeX) + tileW / 2 <= radiusX and math.abs(placeY) + tileH / 2 <= radiusY

				if far <= 1 and fits and (hole == 0 or math.sqrt(placeX ^ 2 + placeY ^ 2) > hole + tileW * 0.5) then
					places[#places + 1] = {x = placeX, y = placeY, far = (placeX / radiusX) ^ 2 + (placeY / radiusY) ^ 2 + math.atan2(placeY, placeX) * 0.0001}
				end
			end
		end

		if #places >= #list then
			table.sort(places, function(one, two) return one.far < two.far end)

			-- Few players would sit off the middle, because the places around it are not taken evenly.
			local middleX, middleY = 0, 0
			for i = 1, #list do middleX, middleY = middleX + places[i].x / #list, middleY + places[i].y / #list end
			if hole > 0 then middleX, middleY = 0, 0 end

			for i, ply in ipairs(list) do
				local place = places[i]
				place.x, place.y = x + w / 2 + place.x - middleX - tileW / 2, y + h / 2 + place.y - middleY - tileH / 2
				make(b.frame, ply, place.x, place.y, tileW, tileH, i)
			end

			return places, tileW
		end
	end

	local places, tileW = ui.Cluster(b, x, y, w, h, list, size, make)

	return places, tileW, true
end

-- Everybody around the middle of the area, on more rings when one is full. size: max, min, tall(w), hole
-- Falls back to rows like ui.Disk.
function ui.Ring(b, x, y, w, h, list, size, make)
	local least = math.max(S(size.min), math.Round(size.min * 0.7))
	local hole = S(size.hole)

	local function Try(tileW, tileH, spacing)
		local places, rest = {}, #list
		local radiusX, radiusY = (w - tileW) / 2, (h - tileH) / 2

		while rest > 0 do
			if radiusY < hole + tileH / 2 or radiusX < hole + tileW / 2 then return end

			-- Measure the oval, so everybody gets the same distance.
			local steps, length = {0}, 0
			for i = 1, 180 do
				local from, to = math.rad((i - 1) * 2 - 90), math.rad(i * 2 - 90)
				length = length + math.sqrt(((math.cos(to) - math.cos(from)) * radiusX) ^ 2 + ((math.sin(to) - math.sin(from)) * radiusY) ^ 2)
				steps[i + 1] = length
			end

			local amount = math.min(rest, math.floor(length / spacing))
			local step = 1

			for i = 0, amount - 1 do
				local goal = (i + (rest ~= #list and 0.5 or 0)) / amount * length
				while steps[step + 1] and steps[step + 1] < goal do step = step + 1 end

				local angle = math.rad((step - 1) * 2 - 90)
				local place = {x = x + w / 2 + math.cos(angle) * radiusX - tileW / 2, y = y + h / 2 + math.sin(angle) * radiusY - tileH / 2}

				for _, other in ipairs(places) do
					if math.abs(place.x - other.x) < tileW + 2 and math.abs(place.y - other.y) < tileH + 2 then return end
				end

				places[#places + 1] = place
			end

			rest = rest - amount
			radiusX, radiusY = radiusX - tileW * 1.15, radiusY - tileH * 1.05
		end

		return places
	end

	for tileW = math.max(least, S(size.max)), least, -2 do
		local tileH = size.tall(tileW)

		for spacing = 1.05, 1.45, 0.1 do
			local places = Try(tileW, tileH, tileH * spacing)

			if places then
				for i, place in ipairs(places) do make(b.frame, list[i], place.x, place.y, tileW, tileH, i) end

				return places, tileW
			end
		end
	end

	local places, tileW = ui.Cluster(b, x, y, w, h, list, size, make)

	return places, tileW, true
end

-- One player per line, in more columns when they do not fit. size:
--   tall, min    height and smallest width of a line
--   first        how much a line may shrink before there is another column, 0.8 by default
--   shift(t)     moves a line sideways, t is 0 at the top and 1 at the bottom
--   flip         the first column is on the right side
function ui.Lines(b, x, y, w, h, list, size, make)
	local gap = S(size.gap or 8)
	local tall, small = S(size.tall), math.max(S(size.tall * 0.55), 26)
	local shift = size.shift or function() return 0 end
	local columns, most = 1, math.max(1, math.floor(w / math.max(S(size.min), 150)))

	local function Fits() return math.ceil(#list / columns) * (tall + gap) - gap <= h end
	while not Fits() and tall > S(size.tall * (size.first or 0.8)) do tall = tall - 1 end
	while not Fits() and columns < most do columns = columns + 1 end
	while not Fits() and tall > small do tall = tall - 1 end

	local perColumn = math.ceil(#list / columns)
	local used = perColumn * (tall + gap) - gap
	local parent, offsetX, offsetY = b.frame, x, y + math.max(0, (h - used) / 2)
	if not Fits() then parent, offsetX, offsetY, w = ui.Scroll(b, x, y, w, h), 0, 0, w - S(20) end

	local lineW = math.floor((w - (columns - 1) * gap * 2) / columns)
	for i, ply in ipairs(list) do
		local column, row = math.floor((i - 1) / perColumn), (i - 1) % perColumn
		if size.flip then column = columns - 1 - column end

		local lineY = offsetY + row * (tall + gap)
		make(parent, ply, offsetX + column * (lineW + gap * 2) + shift(parent == b.frame and (lineY + tall / 2 - y) / h or 0.5), lineY, lineW, tall, i)
	end

	return tall, columns
end
--//

--\\ Parts most layouts share
-- Server, map and round time in the top left corner. face: font of the time
function ui.Info(b, color, face, noTime)
	local x, y, width = b.x, S(34), b.w * 0.22

	if not noTime then
		ui.Write(ui.Elapsed(), face or "bold", 44, x, y, color)
		y = y + ui.Tall(face or "bold", 44)
	end

	ui.Write(game.GetMap(), "bold", 20, x, y, color_white, nil, nil, width)
	ui.Write(GetHostName() or "", "main", 18, x, y + ui.Tall("bold", 20), color_white, nil, nil, width)
end

-- Title of the board with the mode and slogan below it. x, y: middle of the title
-- style: face, size, color, angle, glow, outline, sub (colour of the second line), subFace, subGap, subGlow, text (instead of the title)
function ui.Title(b, x, y, style)
	local face, size = style.face or "bold", style.size or 84
	local text = style.text or ui.Label(b, "title")
	local width = b.w * 0.56

	-- Long titles get smaller, the corners are taken.
	local wide = ui.Wide(text, face, size)
	if wide > width then size = size * width / wide end

	ui.Push(b.frame, x, y, style.angle or 0, 1)
	if style.outline then
		ui.Outlined(text, face, size, x, y, style.color, center, center, style.outline, math.max(2, S(size / 16)))
	else
		ui.Write(text, face, size, x, y, style.color, center, center, nil, style.glow)
	end
	ui.Pop()

	ui.Write(ui.Subtitle(), style.subFace or "main", 24, x, y + ui.Tall(face, size) / 2 + S(style.subGap or 4), style.sub or color_white, center, top, b.w * 0.6, style.subGlow)
end

-- The spectators in the middle of the bottom edge: small pictures with names. Nothing is shown when there are none.
-- style: face, size, color, title (colour of the heading), glow, shape, ring
-- Call it before the players are placed, it takes its space from b.tall. Returns a function that draws the heading, for b.Paint.
function ui.Audience(b, style)
	style = style or {}
	local list = style.list or b.watchers
	if #list == 0 then return function() end end

	local face, size = style.face or "main", style.size or 19
	local picture = math.max(22, S(32))
	local tall, gap = picture + S(6), S(18)
	local icon = math.max(18, S(24))
	local areaW = math.min(style.wide and S(style.wide) or b.w * 0.52, 2 * (b.buttons - S(24)) - b.w)
	local lines = {{w = -gap}}

	for _, ply in ipairs(list) do
		local w = picture + S(8) + math.min(S(210), ui.Wide(ply:Name(), face, size)) + S(6) + icon
		if lines[#lines].w + gap + w > areaW and #lines[#lines] > 0 then lines[#lines + 1] = {w = -gap} end

		local current = lines[#lines]
		current[#current + 1] = {ply = ply, w = w}
		current.w = current.w + gap + w
	end

	local heading = ui.Tall(face, 24)
	local shown = math.min(#lines, 3)
	local height = heading + shown * tall
	local y = b.y + b.tall - height
	b.tall = b.tall - height - S(style.space or 14)

	local parent, offsetX, offsetY = b.frame, (b.w - areaW) / 2, y + heading
	if #lines > shown then parent, offsetX, offsetY = ui.Scroll(b, offsetX, offsetY, areaW + S(20), shown * tall), 0, 0 end

	local color = style.color or color_white
	for row, current in ipairs(lines) do
		local x = offsetX + (areaW - current.w) / 2

		for _, one in ipairs(current) do
			local w = one.w
			ui.Token(b, parent, one.ply, x, offsetY + (row - 1) * tall, w, tall, {
				face = {style.shape or "disc", 0, (tall - picture) / 2, picture, picture},
				badge = {w - icon / 2, tall / 2},
				grow = 0.05,
				front = function(ply, hover)
					if style.shape == nil then Stamp("ring", picture / 2, tall / 2, picture * 1.1, picture * 1.1, hover > 0.5 and color_white or style.ring or hg.MenuTheme.accent) end
					ui.Write(ply:Name(), face, size, picture + S(8), tall / 2, color, left, center, S(210) + 2, style.glow)
				end,
			})
			x = x + w + gap
		end
	end

	return function()
		ui.Write((style.text or ui.Label(b, "watchers")) .. "  •  " .. #list, face, 24, b.w / 2, y, style.title or hg.MenuTheme.accent, center, top, nil, style.glow)
	end, y, height
end

-- Soft dots that rise or fall over the whole screen. paint(x, y, progress, index)
function ui.Particles(b, amount, speed, paint)
	if ui.Low() then return end

	local now = RealTime()
	for i = 1, amount do
		local progress = (Random(i) + now * speed * (0.5 + Random(i + 0.5))) % 1
		paint(Random(i + 0.25) * b.w, progress * b.h, progress, i)
	end
end

-- Silhouette along the bottom of the screen. lift: height of the solid ground below it in pixels, shift: 0 to 1, moves it sideways
function ui.Horizon(b, name, tall, color, lift, shift)
	tall, lift = S(tall), lift or 0

	local wide = tall * 1024 / 224
	for i = 0, math.ceil(b.w / wide + 1) do
		Art(name, (i - (shift or 0)) * wide, b.h - lift - tall, wide, tall + 1, color)
	end
	ui.Rect(0, b.h - lift, b.w, lift, color)
end

-- Space for the ground: enough for the spectators and the buttons
function ui.Ground(b)
	return b.h - b.y - b.tall
end
--//

-- Round button for the join and mute buttons. icon: function that returns the name of a picture
function ui.StyleButton(button, icon)
	button:SetText("")

	local face, size = "bold", 20
	local label, lit = "", 0
	local tall = math.max(24, S(38))
	local space = icon and S(30) or 0

	function button:SetLabel(text)
		label = text
		self:SetSize(ui.Wide(text, face, size) + space + S(34), tall)
	end

	button.Paint = function(self, w, h)
		local theme = hg.MenuTheme
		lit = ui.Low() and (self:IsHovered() and 1 or 0) or math.Approach(lit, self:IsHovered() and 1 or 0, FrameTime() * 8)

		draw.RoundedBox(h / 2, 0, 0, w, h, badgeColor)
		draw.RoundedBox(h / 2, 0, 0, w, h, ColorAlpha(theme.accent, 25 + 95 * lit))

		if icon then
			local picture = icon()
			Stamp(picture, S(28), h / 2, h * 0.55, h * 0.55, picture == "mute" and mutedColor or iconColor)
		end
		ui.Write(label, face, size, S(17) + space, h / 2, color_white, left, center, nil, false)
	end
end

-- Look of a mode without its own layout
function zb.Boards.default(b)
	local audience = ui.Audience(b)
	local style = {}

	ui.Cluster(b, b.x, b.y, b.wide, b.tall, b.players, {max = 170, min = 84, gap = 22, tall = function(w) return ui.PersonTall(style, w) end}, function(parent, ply, x, y, w, h)
		style.ring = hg.MenuTheme.accent
		ui.Person(b, parent, ply, x, y, w, h, style)
	end)

	b.Paint = function(w, h)
		ui.Backdrop(b, hg.MenuTheme.background, 170)
		ui.Stamp("glow", w / 2, 0, w * 1.1, h * 0.9, hg.MenuTheme.accent, 60)
		ui.Title(b, w / 2, S(82), {color = color_white, glow = hg.MenuTheme.main})
		ui.Info(b, hg.MenuTheme.accent)
		audience()
	end
end
