-- Scoreboards of the modes everybody plays together.
local ui = zb.BoardUI
local Tint, S, Stamp, Write, Random = ui.Tint, ui.S, ui.Stamp, ui.Write, ui.Random
local left, center = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER

--\\ Event: balloons, strings of lights and fireworks
function zb.Boards.event(b)
	local colors = {Tint(255, 92, 110), Tint(255, 200, 70), Tint(100, 214, 130), Tint(96, 176, 255), Tint(206, 126, 255), Tint(255, 150, 80)}
	local violet, night = Tint(205, 125, 255), Tint(22, 10, 44)
	local audience = ui.Audience(b, {title = violet, ring = violet})

	local function Tall(w) return math.floor(w * 224 / 176) + ui.CaptionTall("bold", 20) end

	ui.Cluster(b, b.x, b.y + S(24), b.wide, b.tall - S(24), b.players, {
		max = 196, min = 90, gap = 24, line = 32, tall = Tall, loose = 1,
		bend = function(t) return S(24) * (1 + math.sin(t * math.pi * 4)) end,
	}, function(parent, ply, x, y, w, h, index)
		local scale = w / 176
		local size = 112 * scale
		local color = colors[(index - 1) % #colors + 1]
		local captionY = 216 * scale

		ui.Token(b, parent, ply, x, y, w, h, {
			face = {"disc", w / 2 - size / 2, 92 * scale - size / 2, size, size},
			badge = {w / 2 + 56 * scale, 142 * scale},
			sway = 2.4, bob = S(7), grow = 0.12,
			pivot = h,
			back = function(_, hover, wide, high)
				local wave = math.sin(ui.Now() * 1.6 + index) * S(9)
				if parent == b.frame then
					ui.Trail(ui.Curve(wide / 2, 200 * scale, wide / 2 - wave, high + S(52), wide / 2 + wave * 2.4, high * 0.98, 7), S(2), color, 170)
				end
				Stamp("glow", wide / 2, 96 * scale, wide * 1.9, wide * 1.9, color, 60 + 130 * hover)
				Stamp("balloon", wide / 2, 112 * scale, wide, 224 * scale, color)
			end,
			front = function(target, hover, wide)
				Stamp("ring", wide / 2, 92 * scale, size * 1.1, size * 1.1, (hover > 0.5 or target == LocalPlayer()) and color_white or color)
				Stamp("shine", wide / 2, 90 * scale, 150 * scale, 150 * scale, color_white, 165)
				ui.Caption(target, "bold", 20, wide / 2, captionY, wide * 1.1, color_white)
			end,
		})
	end)

	-- Strings of lights from side to side
	local strings = {}
	for i = 0, 1 do
		strings[#strings + 1] = ui.Curve(-S(20), S(158 + i * 74), b.w * 0.5, S(4), b.w * 0.25, S(270 + i * 60), 14)
		strings[#strings + 1] = ui.Curve(b.w * 0.5, S(4), b.w + S(20), S(158 + i * 74), b.w * 0.75, S(270 + i * 60), 14)
	end

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, night, 210, Tint(10, 4, 26))
		Stamp("glow", w * 0.2, h * 0.8, w * 0.9, h * 1.2, colors[1], 60)
		Stamp("glow", w * 0.8, h * 0.7, w * 0.9, h * 1.2, colors[4], 70)
		Stamp("glow", w * 0.5, 0, w * 1.1, h, violet, 90)

		-- Fireworks
		if not ui.Low() then
			for i = 1, 5 do
				local time = now * 0.35 + i / 5
				local round, age = math.floor(time), time % 1
				local x, y = w * (0.08 + 0.84 * Random(round * 7 + i)), h * (0.18 + 0.4 * Random(round * 3 + i * 5))
				local far = S(190) * (1 - (1 - age) ^ 3)
				local color = colors[(round + i) % #colors + 1]
				for ray = 0, 17 do
					local angle = math.rad(ray * 20 + i * 11)
					local rayFar = far * (ray % 2 == 0 and 1 or 0.62)
					local px, py = x + math.cos(angle) * rayFar, y + math.sin(angle) * rayFar + S(60) * age * age
					Stamp("spark", px, py, S(26) * (1 - age) + 2, S(26) * (1 - age) + 2, color, 230 * (1 - age))
					ui.Line(x + math.cos(angle) * rayFar * 0.7, y + math.sin(angle) * rayFar * 0.7 + S(60) * age * age, px, py, S(2), color, 130 * (1 - age))
				end
			end
		end

		for row, points in ipairs(strings) do
			ui.Trail(points, S(3), Tint(12, 8, 24))
			for i = 1, #points - 1 do
				local color = colors[(i + row) % #colors + 1]
				local lit = 0.6 + 0.4 * math.sin(now * 3 + i * 1.7 + row)
				local x, y = (points[i].x + points[i + 1].x) / 2, (points[i].y + points[i + 1].y) / 2 + S(13)
				Stamp("glow", x, y, S(110), S(110), color, 170 * lit)
				Stamp("disc", x, y, S(19), S(25), color)
				Stamp("disc", x, y, S(9), S(13), color_white, 200 * lit)
			end
		end

		ui.Particles(b, 46, 0.09, function(x, y, _, i)
			Stamp("line", x + math.sin(now * 1.5 + i) * S(26), y, S(15), S(9) * math.abs(math.sin(now * 3 + i)) + 1, colors[i % #colors + 1], 220, now * 70 + i * 40)
		end)

		ui.Title(b, w / 2, S(94), {text = zb.GetModeTitle() or "", size = 98, color = color_white, glow = Tint(150, 40, 230)})
		ui.Info(b, Tint(255, 200, 70))
		audience()
	end
end
--//

--\\ Coop: the crew around a campfire
function zb.Boards.coop(b)
	local fire, warm, night = Tint(255, 142, 40), Tint(255, 224, 170), Tint(10, 14, 30)
	local audience = ui.Audience(b, {title = fire, ring = fire, color = warm})
	local ground = ui.Ground(b)
	local fireY = b.h - ground - S(20)
	local areaH = b.tall - (#b.players > 32 and 0 or S(196)) -- a big crew sits in front of the fire

	local style = {
		size = 21, part = 0.76, gap = 12, color = warm,
		back = function(_, hover, x, y, size)
			Stamp("glow", x, y + size * 0.3, size * 2.2, size * 2.2, fire, 70 + 120 * hover)
		end,
		front = function(target, hover, x, y, size)
			-- Light from the fire below
			local flicker = 0.75 + 0.25 * math.sin(ui.Now() * 7 + x)
			Stamp("ring", x, y, size * 1.1, size * 1.1, Tint(84, 46, 24))
			Stamp("ring", x, y, size * 1.1, size * 1.1, (hover > 0.5 or target == LocalPlayer()) and color_white or fire, 255 * flicker)
		end,
	}

	ui.Cluster(b, b.x, b.y + S(6), b.wide, areaH, b.players, {
		max = 206, min = 90, gap = 26, line = 24,
		tall = function(w) return ui.PersonTall(style, w) end,
		bend = function(t) return S(96) * (1 - (2 * t - 1) ^ 2) end,
	}, function(parent, ply, x, y, w, h) ui.Person(b, parent, ply, x, y, w, h, style) end)

	b.Paint = function(w, h)
		local now = ui.Now()
		local flicker = 0.85 + 0.1 * math.sin(now * 9) + 0.05 * math.sin(now * 23)
		local x, y = w / 2, fireY

		ui.Backdrop(b, night, 226, Tint(4, 6, 16))
		ui.Gradient("down", 0, h * 0.3, w, h * 0.7, Tint(56, 40, 74), 150)

		-- Stars and moon
		for i = 1, 70 do
			local size = S(8 + 16 * Random(i + 0.7))
			Stamp("spark", Random(i) * w, Random(i + 0.3) * h * 0.62, size, size, color_white, 90 + 110 * math.abs(math.sin(now * 0.8 + i)))
		end
		Stamp("glow", w * 0.83, h * 0.2, S(520), S(520), Tint(180, 200, 255), 90)
		Stamp("disc", w * 0.83, h * 0.2, S(116), S(116), Tint(226, 232, 248))
		Stamp("disc", w * 0.83 + S(26), h * 0.2 - S(10), S(100), S(100), Tint(30, 34, 60))

		ui.Horizon(b, "forest", 330, Tint(20, 22, 38), ground, 0.3)
		Stamp("glow", x, y - S(40), w * 1.15, h * 1.35, fire, 125 * flicker)
		ui.Horizon(b, "forest", 200, Tint(10, 10, 16), ground * 0.94, 0.7)
		Stamp("glow", x, y + S(26), S(1100), S(180), fire, 150 * flicker)

		-- Fire
		local size = S(210)
		for i = -2, 2 do
			local tall = size * (1.12 - math.abs(i) * 0.2) * (1 + 0.12 * math.sin(now * 8 + i * 2))
			Stamp("flame", x + i * size * 0.15, y - tall / 2, size * 0.42, tall, Tint(255, 96, 24), 225, -i * 4)
		end
		for i = -1, 1 do
			local tall = size * (0.74 - math.abs(i) * 0.16) * (1 + 0.16 * math.sin(now * 11 + i * 3))
			Stamp("flame", x + i * size * 0.13, y - tall / 2, size * 0.3, tall, Tint(255, 206, 80), 240, -i * 4)
		end
		Stamp("flame", x, y - size * 0.18, size * 0.2, size * 0.36, Tint(255, 250, 220), 240)
		for i = -1, 1, 2 do
			ui.Line(x - i * S(92), y + S(14), x + i * S(74), y - S(12), S(26), Tint(58, 34, 22))
			Stamp("disc", x - i * S(94), y + S(14), S(27), S(27), Tint(140, 92, 56))
		end

		if not ui.Low() then
			for i = 1, 34 do
				local rise = (Random(i) + now * (0.1 + 0.16 * Random(i + 5))) % 1
				local dot = S(7 + 7 * Random(i + 2))
				Stamp("glow", x + math.sin(now * 1.4 + i * 2) * S(40 + 150 * rise) + (Random(i + 9) - 0.5) * S(160), y - S(60) - rise * h * 0.72, dot * 2, dot * 2, fire, 255 * (1 - rise))
			end
			for i = 1, 3 do
				local rise = (i / 3 + now * 0.07) % 1
				Stamp("smoke", x + math.sin(now * 0.6 + i) * S(50), y - S(200) - rise * h * 0.4, S(260 + 380 * rise), S(260 + 380 * rise), Tint(150, 140, 150), 46 * (1 - rise), i * 60)
			end
		end

		ui.Title(b, w / 2, S(80), {size = 90, color = warm, glow = Tint(150, 60, 0)})
		ui.Info(b, fire)
		audience()
	end
end
--//

--\\ Defense: a radar table with the squad on it
function zb.Boards.defense(b)
	local green, dark, pale = Tint(140, 230, 90), Tint(6, 18, 8), Tint(222, 246, 206)
	local audience = ui.Audience(b, {face = "mono", size = 18, title = green, ring = green, color = pale})
	local middleX, middleY = b.w / 2, b.y + b.tall / 2 - S(4)
	local wide, tall = math.min(b.wide, S(1760)), b.tall + S(16)

	local style = {
		face = "mono", size = 20, part = 0.72, gap = 12, color = pale, ring = green,
		back = function(_, hover, x, y, size)
			Stamp("glow", x, y, size * 1.9, size * 1.9, color_black, 190)
			local ping = ui.Low() and 0.4 or (ui.Now() * 0.5 + x * 0.013 + y * 0.007) % 1
			Stamp("ringthin", x, y, size * (1.1 + 0.6 * ping), size * (1.1 + 0.6 * ping), green, (1 - ping) * (120 + 135 * hover))
		end,
	}

	ui.Disk(b, middleX - wide / 2, middleY - tall / 2, wide, tall, b.players, {
		max = 190, min = 88, gap = 16,
		tall = function(w) return ui.PersonTall(style, w) end,
	}, function(parent, ply, x, y, w, h) ui.Person(b, parent, ply, x, y, w, h, style) end)

	-- The glowing trail of the sweep
	local sweep = {}
	for i = 1, 26 do sweep[i] = (i - 1) * 2.4 end

	local function Point(angle, part)
		angle = math.rad(angle)

		return middleX + math.cos(angle) * wide / 2 * part, middleY + math.sin(angle) * tall / 2 * part
	end

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, Tint(8, 16, 8), 215, Tint(0, 4, 0))
		ui.Repeat("topo", 0, 0, w, h, S(860), green, 14)
		ui.Horizon(b, "city", 150, Tint(5, 10, 5), ui.Ground(b) * 0.4)

		Stamp("disc", middleX, middleY, wide * 1.03, tall * 1.04, Tint(20, 34, 16))
		Stamp("disc", middleX, middleY, wide, tall, dark)
		Stamp("glow", middleX, middleY, wide * 1.2, tall * 1.3, green, 62)

		draw.NoTexture()
		for i, behind in ipairs(sweep) do
			local x1, y1 = Point(now * 40 - behind - 2.4, 0.995)
			local x2, y2 = Point(now * 40 - behind, 0.995)
			surface.SetDrawColor(green.r, green.g, green.b, 78 * (1 - i / #sweep))
			surface.DrawPoly({{x = middleX, y = middleY}, {x = x1, y = y1}, {x = x2, y = y2}})
		end
		local endX, endY = Point(now * 40, 0.995)
		ui.Line(middleX, middleY, endX, endY, S(4), green, 230)

		for i = 1, 4 do Stamp("ringthin", middleX, middleY, wide * i / 4, tall * i / 4, green, i == 4 and 255 or 90) end
		for i = 0, 11 do
			local x1, y1 = Point(i * 30, i % 3 == 0 and 0 or 0.93)
			local x2, y2 = Point(i * 30, 1)
			ui.Line(x1, y1, x2, y2, S(2), green, i % 3 == 0 and 60 or 200)
		end

		ui.Title(b, w / 2, S(76), {face = "mono", size = 84, color = green, glow = Tint(20, 80, 0)})
		ui.Info(b, green, "mono")
		audience()
	end
end
--//

--\\ Pathowogen: cells under a microscope
function zb.Boards.pathowogen(b)
	local pink, lilac, dark = Tint(255, 120, 200), Tint(190, 130, 255), Tint(30, 8, 26)
	local kinds = {pink, lilac, Tint(130, 226, 190), Tint(255, 176, 130)}
	local audience = ui.Audience(b, {face = "comic", size = 18, title = pink, ring = pink})
	local middleX, middleY = b.w / 2, b.y + b.tall / 2
	local wide, tall = b.wide, b.tall - S(4)
	local styles = {}

	for i, kind in ipairs(kinds) do
		styles[i] = {
			face = "comic", size = 20, part = 0.66, gap = 34, bob = S(6), sway = 3, grow = 0.12,
			back = function(_, hover, x, y, size)
				local now = ui.Now()
				local wobble = 1 + 0.05 * math.sin(now * 2 + x)
				Stamp("glow", x, y, size * 2, size * 2, kind, 60 + 130 * hover)
				Stamp("cell", x, y, size * 1.62 * wobble, size * 1.62 / wobble, kind, 235, now * (i % 2 == 0 and 9 or -7) + y)
			end,
			front = function(target, hover, x, y, size)
				Stamp("ring", x, y, size * 1.1, size * 1.1, (hover > 0.5 or target == LocalPlayer()) and color_white or kind)
				Stamp("shine", x, y, size, size, color_white, 120)
			end,
		}
	end

	ui.Disk(b, middleX - wide / 2, middleY - tall / 2, wide, tall, b.players, {
		max = 216, min = 96, gap = 10,
		tall = function(w) return ui.PersonTall(styles[1], w) end,
	}, function(parent, ply, x, y, w, h, index) ui.Person(b, parent, ply, x, y, w, h, styles[(index - 1) % #kinds + 1]) end)

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, dark, 225, Tint(8, 0, 8))

		-- View through the lens
		Stamp("disc", middleX, middleY, wide * 1.06, tall * 1.1, Tint(14, 6, 14))
		Stamp("disc", middleX, middleY, wide * 1.03, tall * 1.06, Tint(92, 28, 72))
		Stamp("glow", middleX - wide * 0.1, middleY - tall * 0.1, wide * 1.3, tall * 1.5, pink, 130)
		for i = 1, 16 do
			local angle, far = i * 2.4 + now * 0.03 * (i % 2 == 0 and 1 or -1), 0.12 + 0.3 * Random(i)
			local x, y = middleX + math.cos(angle) * wide * far, middleY + math.sin(angle) * tall * far
			local size = S(60 + 130 * Random(i + 3))
			Stamp(i % 3 == 0 and "cell" or "disc", x, y, size, size * 0.9, kinds[i % #kinds + 1], i % 3 == 0 and 70 or 26, now * 6 + i * 30)
		end
		Stamp("ring", middleX, middleY, wide * 1.08, tall * 1.12, Tint(20, 8, 20))
		Stamp("ringthin", middleX, middleY, wide * 1.02, tall * 1.05, pink, 200)
		Stamp("shine", middleX - wide * 0.14, middleY - tall * 0.1, wide * 0.7, tall * 0.8, color_white, 26)

		ui.Title(b, w / 2, S(76), {face = "comic", size = 84, color = Tint(255, 214, 240), glow = Tint(190, 20, 120), subFace = "comic"})
		ui.Info(b, pink, "comic")
		audience()
	end
end
--//
