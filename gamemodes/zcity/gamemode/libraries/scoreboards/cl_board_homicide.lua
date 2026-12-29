-- Scoreboards of the Homicide types.
local ui = zb.BoardUI
local Tint, S, Art, Stamp, Write, Random = ui.Tint, ui.S, ui.Art, ui.Stamp, ui.Write, ui.Random
local left, center, top = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP

--\\ Standard: photos dry on ropes in a darkroom
function zb.Boards.hmcd_standard(b)
	local ink, cream = Tint(38, 26, 24), Tint(240, 228, 210)
	local red, blood, rope = Tint(255, 40, 30), Tint(150, 8, 12), Tint(150, 120, 92)
	local audience = ui.Audience(b, {face = "hand", size = 19, title = Tint(255, 120, 105), color = cream, ring = Tint(150, 40, 36)})

	local function Tall(w) return math.floor(w * 208 / 176) end
	local function Bend(t, row) return S(row % 2 == 0 and 46 or 58) * (1 - (2 * t - 1) ^ 2) end

	local places, tileW, scrolls = ui.Cluster(b, b.x, b.y + S(14), b.wide, b.tall - S(14), b.players, {max = 210, min = 104, gap = 20, line = 26, tall = Tall, bend = Bend}, function(parent, ply, x, y, w, h, index)
		local scale = w / 176
		local name = math.Clamp(w / S(1) * 0.115, 17, 24)
		local pegW, pegH = 26 * scale, 62 * scale

		ui.Token(b, parent, ply, x, y, w, h, {
			face = {"square", 18 * scale, 18 * scale, 140 * scale, 140 * scale},
			badge = {146 * scale, 145 * scale},
			tilt = (Random(index) - 0.5) * 9,
			sway = 1.6,
			pivot = 0,
			back = function(_, hover, wide, high)
				Stamp("softbox", wide / 2 + S(5), high / 2 + S(8), wide * 1.5, high * 1.5, color_black, 200)
				Stamp("photo", wide / 2, high / 2, wide, high, color_white)
				if hover > 0 then Stamp("glow", wide / 2, high / 2, wide * 1.8, high * 1.8, red, 90 * hover) end
			end,
			front = function(target, _, wide, high)
				Art("shine", 10 * scale, 14 * scale, 120 * scale, 120 * scale, color_white, 34)
				Write(target:Name(), "hand", name, wide / 2, 178 * scale, ink, center, center, 146 * scale, false)

				local ping = tostring(target:Ping() or 0)
				Stamp("disc", 30 * scale, 145 * scale, S(9), S(9), ui.PingColor(target))
				Write(ping, "bold", 15, 30 * scale + S(9), 145 * scale, color_white, left, center)
				Stamp("peg", wide / 2, pegH * 0.12, pegW, pegH, color_white)
			end,
		})
	end)

	-- One rope for every row, hanging like the photos on it
	local ropes = {}
	if not scrolls then
		for i, place in ipairs(places) do
			if i == 1 or places[i - 1].row ~= place.row then
				local t = (place.x + tileW / 2 - b.x) / b.wide
				local height = place.y - Bend(t, place.row)
				local points = {}

				for step = 0, 24 do
					local along = step / 24
					local rowT = (along * b.w - b.x) / b.wide
					points[#points + 1] = {x = along * b.w, y = height + Bend(rowT, place.row)}
				end
				ropes[#ropes + 1] = points
			end
		end
	end

	b.Paint = function(w, h)
		local flicker = 1 + 0.06 * math.sin(ui.Now() * 9) * math.sin(ui.Now() * 2.3)

		ui.Backdrop(b, Tint(16, 4, 5), 215)
		Stamp("glow", w / 2, -h * 0.1, w * 1.3, h * 1.9, red, 105 * flicker)
		Stamp("splat1", w * 0.9, h * 0.76, S(620), S(620), blood, 105, 40)
		Stamp("splat2", w * 0.06, h * 0.62, S(360), S(360), blood, 95, 200)

		Stamp("brushwide", w / 2 + S(30), S(92), S(980), S(210), blood, 245, 2)
		ui.Title(b, w / 2, S(78), {face = "serif", size = 92, color = cream, angle = -2, sub = cream, subFace = "hand", subGap = -4})
		ui.Info(b, Tint(255, 110, 95), "serif")

		for _, points in ipairs(ropes) do ui.Trail(points, S(4), rope) end
		audience()
	end
end
--//

--\\ State of emergency: searchlights over a dark city, every player is a radio signal
function zb.Boards.hmcd_soe(b)
	local yellow, black, red, blue = Tint(255, 205, 0), Tint(14, 13, 12), Tint(255, 45, 40), Tint(60, 110, 255)
	local audience = ui.Audience(b, {title = yellow, ring = yellow})
	local style = {
		ring = yellow, face = "bold", size = 21, part = 0.74, gap = 14,
		back = function(_, hover, x, y, size)
			local now = ui.Now() * 0.55

			for i = 0, 1 do
				local wave = ui.Low() and 0.5 * i or (now + i / 2 + x * 0.01) % 1
				local wide = size * (1.1 + 0.55 * wave)
				Stamp("ringthin", x, y, wide, wide, yellow, (1 - wave) * (110 + 120 * hover))
			end
			Stamp("glow", x, y, size * 2.1, size * 2.1, yellow, 26 + 90 * hover)
		end,
	}

	ui.Cluster(b, b.x, b.y + S(30), b.wide, b.tall - S(40), b.players, {
		max = 230, min = 88, gap = 22, line = 18,
		tall = function(w) return ui.PersonTall(style, w) end,
		bend = function(t) return S(70) * (2 * t - 1) ^ 2 end,
	}, function(parent, ply, x, y, w, h) ui.Person(b, parent, ply, x, y, w, h, style) end)

	-- Warning tape across two corners
	local tapes = {}
	local wide, stripe = S(1000), S(44)
	for i = 0, math.ceil(wide / stripe / 2) do
		local x = i * stripe * 2
		tapes[#tapes + 1] = {x, x + stripe, x + stripe * 0.55, x - stripe * 0.45}
	end

	local function Tape(x, y, angle)
		local tall = S(46)

		ui.Push(b.frame, x, y, angle, 1)
		Stamp("softbox", x, y + S(8), wide * 1.5, tall * 2.6, color_black, 170)
		ui.Rect(x - wide / 2, y - tall / 2, wide, tall, yellow, 235)
		draw.NoTexture()
		surface.SetDrawColor(black)
		for _, tape in ipairs(tapes) do
			surface.DrawPoly({
				{x = x - wide / 2 + tape[1], y = y - tall / 2}, {x = x - wide / 2 + tape[2], y = y - tall / 2},
				{x = x - wide / 2 + tape[3], y = y + tall / 2}, {x = x - wide / 2 + tape[4], y = y + tall / 2},
			})
		end
		ui.Pop()
	end

	b.Paint = function(w, h)
		local now = ui.Now()
		local pulse = math.sin(now * 3)

		ui.Backdrop(b, Tint(8, 10, 18), 205)
		Stamp("glow", 0, h * 0.55, w * 0.9, h * 1.5, red, 60 + 45 * pulse)
		Stamp("glow", w, h * 0.55, w * 0.9, h * 1.5, blue, 70 - 45 * pulse)

		-- The beams start behind the houses.
		for i = -1, 1 do
			local angle = math.rad(i * 26 + math.sin(now * 0.35 + i * 2) * 14)
			local long = h * 1.05
			local x, y = w * (0.5 + i * 0.3), h * 0.96
			Stamp("beam", x + math.sin(angle) * long / 2, y - math.cos(angle) * long / 2, S(420), long, Tint(225, 235, 255), 80, 180 - math.deg(angle))
		end
		for i = 0, 5 do Stamp("smoke", w * (i / 5) + math.sin(now * 0.2 + i) * S(60), h * 0.86, S(700), S(360), Tint(70, 76, 96), 70) end
		ui.Horizon(b, "city", 170, Tint(5, 6, 10), ui.Ground(b) * 0.8)

		Tape(S(150), S(250), -38)
		Tape(w - S(130), h - S(300), -38)

		ui.Title(b, w / 2, S(80), {face = "impact", size = 104, color = yellow, glow = Tint(130, 60, 0)})
		ui.Info(b, yellow, "impact")
		audience()
	end
end
--//

--\\ Wild west: wanted posters in the evening sun
function zb.Boards.hmcd_wildwest(b)
	local ink, sepia, sun, ground = Tint(62, 34, 16), Tint(232, 200, 146), Tint(255, 176, 70), Tint(26, 13, 10)
	local audience = ui.Audience(b, {face = "serif", size = 18, title = sun, ring = Tint(190, 130, 70), color = Tint(250, 226, 188)})

	local function Tall(w) return math.floor(w * 1.3) end

	ui.Cluster(b, b.x, b.y + S(10), b.wide, b.tall - S(20), b.players, {max = 236, min = 106, gap = 22, line = 18, tall = Tall, loose = 0.7}, function(parent, ply, x, y, w, h, index)
		local scale = w / 200
		local wanted = math.Clamp(26 * scale / S(1), 15, 26)
		local name = math.Clamp(20 * scale / S(1), 15, 21)

		ui.Token(b, parent, ply, x, y, w, h, {
			face = {"oval", 46 * scale, 54 * scale, 108 * scale, 118 * scale},
			badge = {160 * scale, 168 * scale},
			tilt = (Random(index + 9) - 0.5) * 11,
			sway = 0.8,
			pivot = 0,
			back = function(_, hover, wide, high)
				Stamp("softbox", wide / 2 + S(6), high / 2 + S(9), wide * 1.5, high * 1.5, color_black, 200)
				Stamp("paper", wide / 2, high / 2, wide * 1.04, high * 1.03, hover > 0.5 and Tint(255, 226, 176) or sepia)
				Write(hg.L("mode-themes.wanted"), "serif", wanted, wide / 2, 34 * scale, ink, center, center, 164 * scale, false)
				ui.Rect(28 * scale, 48 * scale, 30 * scale, math.max(1, S(2)), ink, 160)
				ui.Rect(142 * scale, 48 * scale, 30 * scale, math.max(1, S(2)), ink, 160)
			end,
			front = function(target, _, wide)
				ui.Fill(ui.Shape("oval", 46 * scale, 54 * scale, 108 * scale, 118 * scale), Tint(120, 66, 20), 58)
				Stamp("ring", wide / 2, 113 * scale, 108 * scale * 0.88, 118 * scale * 1.09, ink)
				Write(target:Name(), "serif", name, wide / 2, 198 * scale, ink, center, center, 166 * scale, false)

				local ping = tostring(target:Ping() or 0)
				Stamp("disc", wide / 2 - ui.Wide(ping, "serif", 15) / 2 - S(3), 225 * scale, S(9), S(9), ui.PingColor(target))
				Write(ping, "serif", 15, wide / 2 + S(5), 225 * scale, ink, center, center, nil, false)
				Stamp("disc", wide / 2 + S(1), 13 * scale + S(2), S(15), S(15), color_black, 130)
				Stamp("disc", wide / 2, 13 * scale, S(13), S(13), Tint(120, 116, 112))
				Stamp("disc", wide / 2 - S(2), 13 * scale - S(2), S(5), S(5), Tint(230, 226, 220))
			end,
		})
	end)

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, Tint(54, 16, 20), 190, Tint(24, 6, 8))
		ui.Gradient("down", 0, h * 0.3, w, h * 0.7, Tint(255, 118, 30), 175)
		Stamp("glow", w / 2, h * 0.78, w * 1.1, h * 1.4, sun, 150)
		Stamp("disc", w / 2, h * 0.72, S(560), S(560), Tint(255, 206, 110), 190)
		for i = 0, 4 do
			Stamp("smoke", (w * i / 4 + now * S(14)) % (w * 1.3) - w * 0.15, h * 0.86, S(760), S(240), Tint(255, 176, 110), 55)
		end
		ui.Horizon(b, "desert", 250, ground, ui.Ground(b))

		local wide = ui.Wide(ui.Label(b, "title"), "serif", 92) / 2 + S(70)
		for side = -1, 1, 2 do
			ui.Line(w / 2 + side * wide, S(80), w / 2 + side * (wide + S(170)), S(80), S(3), sepia, 200)
			Stamp("spark", w / 2 + side * wide, S(80), S(54), S(54), sepia)
		end
		ui.Title(b, w / 2, S(80), {face = "serif", size = 92, color = Tint(255, 226, 170), glow = Tint(70, 16, 0), subFace = "serif", sub = Tint(255, 226, 190)})
		ui.Info(b, sun, "serif")
		audience()
	end
end
--//

--\\ Gun free zone: everybody is a pin button, next to a big "no guns" sign
function zb.Boards.hmcd_gunfreezone(b)
	local pins = {Tint(120, 205, 255), Tint(255, 205, 90), Tint(255, 130, 120), Tint(140, 225, 150), Tint(200, 165, 255)}
	local signRed = Tint(230, 40, 44)
	local audience = ui.Audience(b, {title = pins[1], ring = pins[1]})
	local styles = {}

	for i, color in ipairs(pins) do
		styles[i] = {
			part = 0.84, size = 21, gap = 12,
			back = function(_, hover, x, y, size)
				Stamp("glow", x + S(5), y + S(14), size * 1.7, size * 1.7, color_black, 235)
				Stamp("disc", x, y, size * 1.17, size * 1.17, color)
				Stamp("disc", x, y + size * 0.02, size * 1.06, size * 1.06, color_black, 70)
				if hover > 0 then Stamp("ring", x, y, size * (1.2 + 0.12 * hover), size * (1.2 + 0.12 * hover), color_white, 200 * hover) end
			end,
			front = function(_, _, x, y, size)
				Stamp("ring", x, y, size * 1.1, size * 1.1, color)
				Stamp("shine", x, y, size * 1.08, size * 1.08, color_white, 150)
			end,
		}
	end

	ui.Cluster(b, b.x, b.y + S(16), b.wide, b.tall - S(16), b.players, {
		max = 226, min = 88, gap = 30, line = 18, loose = 0.9,
		tall = function(w) return ui.PersonTall(styles[1], w) end,
	}, function(parent, ply, x, y, w, h, index)
		local style = table.Copy(styles[(index - 1) % #pins + 1])
		style.tilt = (Random(index) - 0.5) * 12

		ui.Person(b, parent, ply, x, y, w, h, style)
	end)

	b.Paint = function(w, h)
		local size = h * 0.86

		ui.Backdrop(b, Tint(8, 34, 52), 200, Tint(2, 12, 22))
		Stamp("glow", w * 0.5, h * 0.55, w * 1.2, h * 1.5, pins[1], 70)

		ui.Push(b.frame, w / 2, h * 0.55, -8, 1)
		Stamp("pistol", w / 2, h * 0.55, size * 0.66, size * 0.45, color_white, 40)
		Stamp("ring", w / 2, h * 0.55, size, size, signRed, 95)
		ui.Line(w / 2 - size * 0.32, h * 0.55 - size * 0.32, w / 2 + size * 0.32, h * 0.55 + size * 0.32, size * 0.05, signRed, 95)
		ui.Pop()

		Stamp("brush1", w / 2 + S(20), S(84), S(1000), S(150), Tint(16, 92, 140), 235, 1)
		ui.Title(b, w / 2, S(74), {size = 82, color = color_white, glow = Tint(0, 40, 70), subGap = 0})
		ui.Info(b, pins[1])
		audience()
	end
end
--//

--\\ Suicide lunatic: a wire runs from the bomb to everybody
function zb.Boards.hmcd_suicidelunatic(b)
	local orange, dark = Tint(255, 120, 40), Tint(24, 10, 6)
	local wires = {Tint(225, 50, 40), Tint(60, 130, 235), Tint(240, 200, 60), Tint(80, 190, 90), Tint(235, 235, 235)}
	local audience = ui.Audience(b, {title = orange, ring = orange})
	local style = {ring = orange, size = 20, part = 0.76, gap = 10, bob = S(4)}
	local curves = {}
	local middleX, middleY = b.w / 2, b.y + b.tall / 2

	style.back = function(_, hover, x, y, size)
		Stamp("glow", x, y, size * 2, size * 2, hover > 0 and orange or color_black, 150)
	end

	local places, tileW, rows, tileH = ui.Ring(b, b.x + b.wide * 0.04, b.y, b.wide * 0.92, b.tall, b.players, {
		max = 190, min = 84, gap = 16, line = 10, hole = 150,
		tall = function(w) return ui.PersonTall(style, w) end,
	}, function(parent, ply, x, y, w, h) ui.Person(b, parent, ply, x, y, w, h, style) end)

	for i, place in ipairs(rows and {} or places) do
		local x, y = place.x + tileW / 2, place.y + tileW * 0.38
		local angle = math.atan2(y - middleY, x - middleX)
		local pull = (Random(i) - 0.5) * S(190)

		curves[i] = ui.Curve(middleX + math.cos(angle) * S(100), middleY + math.sin(angle) * S(100), x, y,
			(x + middleX) / 2 - math.sin(angle) * pull, (y + middleY) / 2 + math.cos(angle) * pull + S(40), 12)
	end

	b.Paint = function(w, h)
		local now = ui.Now()
		local beat = math.max(0, math.sin(now * 5)) ^ 6
		local size = S(rows and 520 or 300) * (1 + 0.02 * beat)

		ui.Backdrop(b, dark, 205, Tint(8, 2, 0))
		Stamp("glow", middleX, middleY, h * 2.1, h * 1.7, orange, 90 + 80 * beat)
		if not ui.Low() then
			for i = 0, 2 do
				local wave = (now * 0.22 + i / 3) % 1
				Stamp("ringthin", middleX, middleY, wave * w * 1.1, wave * w * 0.75, orange, (1 - wave) * 110)
			end
		end

		for i, curve in ipairs(curves) do
			ui.Trail(curve, S(8), color_black, 150)
			ui.Trail(curve, S(5), wires[(i - 1) % #wires + 1])
		end

		Stamp("glow", middleX, middleY + size * 0.1, size * 1.7, size * 1.7, color_black, 235)
		Stamp("bomb", middleX + size * 0.05, middleY - size * 0.08, size, size, color_white, rows and 120 or 255)

		-- The fuse and its sparks
		local fuseX, fuseY = middleX + size * 0.25, middleY - size * 0.41
		local tipX, tipY = fuseX + size * 0.2, fuseY - size * 0.17
		ui.Trail(ui.Curve(fuseX, fuseY, tipX, tipY, fuseX + size * 0.07, fuseY - size * 0.2, 8), S(8), Tint(214, 186, 140))
		Stamp("glow", tipX, tipY, size * 0.9, size * 0.9, orange, 210)
		for i = 1, 4 do
			local spin = now * 160 + i * 47
			local spark = size * (0.24 + 0.16 * Random(math.floor(now * 12) + i))
			Stamp("spark", tipX, tipY, spark, spark, i % 2 == 0 and Tint(255, 240, 180) or orange, 255, spin)
		end

		if not rows then
			Write(ui.Elapsed(), "mono", 50, middleX, middleY + size * 0.06, Tint(255, 70, 50), center, center, nil, Tint(200, 20, 0))
		end

		ui.Particles(b, 40, 0.1, function(x, y, progress, i)
			local dot = S(4 + 8 * Random(i))
			Stamp("glow", x + math.sin(now + i) * S(30), h - y, dot * 2, dot * 2, orange, 255 * (1 - progress))
		end)

		ui.Title(b, w / 2, S(76), {face = "impact", size = 96, color = Tint(255, 236, 214), glow = Tint(210, 60, 0)})
		ui.Info(b, orange, "impact", not rows)
		audience()
	end
end
--//

--\\ Super Mario: coins jump over the hills, the spectators sit in a cloud
function zb.Boards.hmcd_supermario(b)
	local gold, goldDark, outline = Tint(255, 206, 40), Tint(196, 120, 10), Tint(40, 22, 70)
	local audience, audienceY, audienceH = ui.Audience(b, {face = "comic", size = 18, title = Tint(40, 90, 200), color = Tint(40, 40, 80), glow = false, ring = Tint(40, 90, 200), wide = 860, space = 60})
	local now

	local style = {
		face = "comic", size = 20, part = 0.76, gap = 12, glow = outline,
		back = function(_, hover, x, y, size)
			Stamp("glow", x, y + size * 0.1, size * 1.6, size * 1.6, outline, 150)
			Stamp("disc", x + size * 0.04, y + size * 0.03, size * 1.24, size * 1.24, goldDark)
			Stamp("disc", x, y, size * 1.22, size * 1.22, hover > 0.5 and Tint(255, 240, 150) or gold)
			Stamp("ring", x, y, size * 1.14, size * 1.14, goldDark, 200)
		end,
		front = function(_, _, x, y, size)
			Stamp("ring", x, y, size * 1.08, size * 1.08, goldDark)
			Stamp("shine", x, y, size * 1.1, size * 1.1, color_white, 170)
		end,
		grow = 0.16,
	}

	ui.Cluster(b, b.x, b.y + S(20), b.wide, b.tall - S(30), b.players, {
		max = 206, min = 88, gap = 26, line = 40,
		tall = function(w) return ui.PersonTall(style, w) end,
		bend = function(t) return S(32) * (1 + math.sin(t * math.pi * 4)) end,
	}, function(parent, ply, x, y, w, h)
		local own = table.Copy(style)
		own.bob = S(6)
		ui.Person(b, parent, ply, x, y, w, h, own)
	end)

	b.Paint = function(w, h)
		now = ui.Now()

		ui.Backdrop(b, Tint(44, 104, 214), 235, Tint(14, 40, 120))
		ui.Gradient("down", 0, h * 0.2, w, h * 0.8, Tint(150, 226, 255), 210)
		Stamp("burst", w * 0.84, h * 0.2, S(1300), S(1300), Tint(255, 244, 170), 60, now * 4)
		Stamp("disc", w * 0.84, h * 0.2, S(170), S(170), Tint(255, 236, 120))

		for i = 0, 5 do
			local size = S(220 + 150 * Random(i))
			local x = (w * 1.3 * Random(i + 20) + now * S(8 + 14 * Random(i + 40))) % (w * 1.3) - w * 0.15
			Stamp("cloud", x, h * (0.12 + 0.5 * Random(i + 60)), size, size / 2, color_white, 175)
		end

		ui.Horizon(b, "hills", 330, Tint(44, 160, 74), 0, 0.2)
		ui.Horizon(b, "hills", 190, Tint(94, 206, 84), 0, 0.6)
		ui.Rect(0, h - S(40), w, S(40), Tint(150, 84, 40))
		ui.Repeat("bricks", 0, h - S(40), w, S(40), S(160), Tint(255, 190, 130), 90)
		ui.Rect(0, h - S(46), w, S(8), Tint(60, 170, 60))

		if audienceY then
			Stamp("cloud", w / 2, audienceY + audienceH * 0.36, S(1120), audienceH * 2.1 + S(40), color_white, 245)
		end

		-- Every letter of the title jumps on its own.
		local title, face, size = ui.Label(b, "title"), "comic", 100
		local x = w / 2 - ui.Wide(title, face, size) / 2
		local colors = {Tint(255, 80, 70), Tint(255, 214, 50), Tint(90, 214, 90), Tint(90, 170, 255)}
		for i = 1, utf8.len(title) do
			local letter = utf8.sub(title, i, i)
			ui.Outlined(letter, face, size, x, S(72) + math.sin(now * 4 - i * 0.7) * S(8), colors[(i - 1) % #colors + 1], left, center, outline, math.max(2, S(6)))
			x = x + ui.Wide(letter, face, size)
		end
		Write(ui.Subtitle(), "comic", 24, w / 2, S(134), color_white, center, top, w * 0.6, outline)

		ui.Info(b, gold, "comic")
		audience()
	end
end
--//
