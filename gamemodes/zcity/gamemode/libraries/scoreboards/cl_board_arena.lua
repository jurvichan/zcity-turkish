-- Scoreboards of the modes where everybody fights alone.
local ui = zb.BoardUI
local Tint, S, Art, Stamp, Write, Random = ui.Tint, ui.S, ui.Art, ui.Stamp, ui.Write, ui.Random
local left, center, top = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP

--\\ Deathmatch: a honeycomb in the crosshair
function zb.Boards.dm(b)
	local neon, hot, dark = Tint(255, 60, 92), Tint(255, 150, 80), Tint(14, 5, 10)
	local audience = ui.Audience(b, {title = neon, ring = neon})
	local middleX, middleY = b.w / 2, b.y + b.tall / 2

	local function Tall(w) return math.floor(w * 1.1547) end

	ui.Disk(b, b.x, b.y - S(6), b.wide, b.tall + S(6), b.players, {max = 236, min = 96, gap = 10, tall = Tall, step = function(w) return w * 0.866 + S(9) end}, function(parent, ply, x, y, w, h)
		local size = h * 0.94
		local shape = ui.Shape("hex", (w - size) / 2, (h - size) / 2, size, size)
		local name = math.Clamp(w / S(1) * 0.115, 16, 23)

		ui.Token(b, parent, ply, x, y, w, h, {
			face = {"hex", (w - size) / 2, (h - size) / 2, size, size},
			badge = {w / 2, h * 0.14},
			grow = 0.12,
			back = function(_, hover, wide, high)
				Stamp("glow", wide / 2, high / 2, high * 1.8, high * 1.8, hover > 0.5 and hot or neon, 70 + 150 * hover)
			end,
			front = function(target, hover, wide, high)
				ui.Fill(ui.Poly(wide * 0.09, high * 0.7, wide * 0.91, high * 0.7, wide * 0.91, high * 0.735, wide / 2, high * 0.97, wide * 0.09, high * 0.735), dark, 170)
				ui.Gradient("down", wide * 0.09, high * 0.46, wide * 0.82, high * 0.24 + 1, dark, 170)
				ui.Trail(shape, S(6), (hover > 0.5 or target == LocalPlayer()) and color_white or neon, 255, true)
				Write(target:Name(), "bold", name, wide / 2, high * 0.69, color_white, center, center, wide * 0.78)

				local ping = tostring(target:Ping() or 0)
				Stamp("disc", wide / 2 - ui.Wide(ping, "bold", 15) / 2 - S(4), high * 0.81, S(8), S(8), ui.PingColor(target))
				Write(ping, "bold", 15, wide / 2 + S(4), high * 0.81, color_white, center, center, nil, false)
			end,
		})
	end)

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, Tint(26, 6, 16), 205)
		Stamp("glow", middleX, middleY, w * 1.2, h * 1.7, neon, 110)
		Stamp("burst", middleX, middleY, w * 1.3, w * 1.3, neon, 34, now * 3)

		-- Crosshair
		for i, size in ipairs({0.7, 1.0, 1.34}) do
			Stamp("ringthin", middleX, middleY, h * size, h * size, neon, 120 - i * 26)
		end
		for i = 0, 3 do
			local angle = math.rad(i * 90 + math.sin(now * 0.4) * 5)
			local from, to = h * 0.44, h * 0.62
			ui.Line(middleX + math.cos(angle) * from, middleY + math.sin(angle) * from, middleX + math.cos(angle) * to, middleY + math.sin(angle) * to, S(7), neon, 170)
		end

		ui.Particles(b, 50, 0.12, function(x, y, progress, i)
			local dot = S(8 + 14 * Random(i))
			Stamp("glow", x + math.sin(now + i) * S(24), h - y, dot, dot, i % 2 == 0 and hot or neon, 255 * (1 - progress))
		end)

		ui.Title(b, w / 2, S(80), {face = "impact", size = 112, color = color_white, glow = Tint(255, 0, 60)})
		ui.Info(b, neon, "impact")
		audience()
	end
end
--//

--\\ Superfighters: fighter select in front of comic rays
function zb.Boards.superfighters(b)
	local yellow, purple, pink, black = Tint(255, 224, 50), Tint(74, 44, 170), Tint(255, 70, 130), Tint(18, 10, 34)
	local colors = {yellow, Tint(80, 214, 255), pink, Tint(130, 240, 110)}
	local audience = ui.Audience(b, {face = "comic", size = 18, title = yellow, ring = yellow})
	local me, rivals = LocalPlayer(), {}
	local playing = false

	for _, ply in ipairs(b.players) do
		if ply == me then playing = true else rivals[#rivals + 1] = ply end
	end

	local function Fighter(parent, ply, x, y, w, h, color, big)
		local scale = big and 1.5 or 1
		local size = w * 0.96
		local name = math.Clamp(w / S(1) * 0.12, 17, big and 44 or 24)
		local shape = ui.Shape("shard", (w - size) / 2, 0, size, size)
		local under = ui.Shape("shard", (w - size) / 2 + S(9 * scale), S(10 * scale), size, size)

		return ui.Token(b, parent, ply, x, y, w, h, {
			face = {"shard", (w - size) / 2, 0, size, size},
			badge = {w * 0.76, size * 0.14},
			tilt = big and -3 or 0,
			sway = big and 1.2 or 0,
			grow = 0.12,
			back = function(_, hover)
				ui.Fill(under, black, 220)
				ui.Trail(under, S(8 * scale), black, 220, true)
				if hover > 0 then Stamp("burst", w / 2, size / 2, size * 1.9, size * 1.9, color, 190 * hover, ui.Now() * 40) end
			end,
			front = function(target, hover, wide)
				ui.Trail(shape, S(13 * scale), black, 255, true)
				ui.Trail(shape, S(7 * scale), hover > 0.5 and color_white or color, 255, true)
				ui.Outlined(ui.Fit(target:Name(), ui.Font("comic", name), wide * (big and 1.05 or 0.94)), "comic", name, wide / 2, size * 0.98, color_white, center, center, black, math.max(2, S(4 * scale)))

				local ping = tostring(target:Ping() or 0)
				local pingY = size * 0.98 + ui.Tall("comic", name) * 0.5 + S(11)
				Stamp("disc", wide / 2 - ui.Wide(ping, "bold", 16) / 2 - S(5), pingY, S(9), S(9), ui.PingColor(target))
				Write(ping, "bold", 16, wide / 2 + S(4), pingY, color_white, center, center)
			end,
		})
	end

	local function Tall(w) return math.floor(w * 0.96 + math.Clamp(w * 0.12, S(17), S(24)) * 0.6) + S(24) end

	local areaX, heroX, heroY, heroSize = b.x, 0, 0, 0
	if playing then
		heroSize = math.min(S(470), b.tall * 0.62, b.w * 0.25)
		heroX, heroY = b.x + S(10), b.y + (b.tall - heroSize) / 2 + S(14)
		Fighter(b.frame, me, heroX, heroY, heroSize, heroSize * 1.12, yellow, true)
		areaX = b.x + heroSize + S(60)
	end

	ui.Cluster(b, areaX, b.y + S(10), b.w - b.x - areaX, b.tall - S(20), rivals, {max = 224, min = 100, gap = 2, line = 12, tall = Tall}, function(parent, ply, x, y, w, h, index)
		Fighter(parent, ply, x, y, w, h, colors[index % #colors + 1])
	end)

	b.Paint = function(w, h)
		local now = ui.Now()
		local focusX = playing and heroX + heroSize / 2 or w / 2
		local focusY = playing and heroY + heroSize / 2 or h * 0.55

		ui.Backdrop(b, purple, 215, Tint(20, 8, 60))
		Stamp("burst", focusX, focusY, w * 2.1, w * 2.1, pink, 105, now * 5)
		Stamp("glow", focusX, focusY, h * 1.7, h * 1.7, yellow, 150)
		Art("halftone", 0, 0, w * 0.5, h * 0.5, black, 70)
		Art("halftone", w * 0.5, 0, w * 0.5, h * 0.5, black, 70)

		if playing then
			Stamp("splat1", focusX, focusY, heroSize * 1.95, heroSize * 1.95, yellow, 235, now * 2)
			ui.Push(b.frame, heroX + S(96), heroY - S(52), 12, 1 + 0.05 * math.sin(now * 5))
			ui.Outlined(hg.L("mode-themes.you") .. "!", "comic", 92, heroX + S(96), heroY - S(52), pink, center, center, color_white, S(7))
			ui.Pop()
		end

		ui.Push(b.frame, w / 2, S(78), 3, 1)
		ui.Outlined(ui.Label(b, "title"), "impact", 122, w / 2 + S(8), S(86), black, center, center, black, S(7))
		ui.Outlined(ui.Label(b, "title"), "impact", 122, w / 2, S(78), yellow, center, center, black, S(7))
		ui.Pop()
		Write(ui.Subtitle(), "comic", 24, w / 2, S(144), color_white, center, top, w * 0.6, black)
		ui.Info(b, yellow, "impact")
		audience()
	end
end
--//

--\\ Slugcat arena: round slugcats sit on a vine and wait for the rain
function zb.Boards.scugarena(b)
	local moss, glow, night = Tint(38, 82, 66), Tint(130, 225, 205), Tint(8, 20, 26)
	local furs = {Tint(240, 240, 236), Tint(255, 226, 120), Tint(255, 150, 150), Tint(140, 190, 250), Tint(190, 160, 240), Tint(120, 210, 170)}
	local audience = ui.Audience(b, {title = glow, ring = glow, space = 24})
	local ground = ui.Ground(b)
	local styles = {}

	for i, fur in ipairs(furs) do
		styles[i] = {
			part = 0.7, size = 21, gap = 14, bob = S(4), sway = 1.6,
			back = function(_, hover, x, y, size)
				local now = ui.Now()
				local twitch = math.max(0, math.sin(now * 1.7 + x + i)) ^ 12 * 10 + hover * 8

				Stamp("glow", x, y, size * 2, size * 2, hover > 0 and glow or night, 170)
				-- Tail and ears
				ui.Trail(ui.Curve(x + size * 0.4, y + size * 0.36, x + size * 0.84, y + size * (0.1 + 0.05 * math.sin(now * 2 + i)), x + size * 0.86, y + size * 0.62, 20), size * 0.13, fur)
				Stamp("disc", x - size * 0.37, y - size * 0.5, size * 0.26, size * 0.62, fur, 255, 24 + twitch)
				Stamp("disc", x + size * 0.37, y - size * 0.5, size * 0.26, size * 0.62, fur, 255, -24 - twitch)
				Stamp("disc", x - size * 0.38, y - size * 0.5, size * 0.12, size * 0.4, color_black, 60, 24 + twitch)
				Stamp("disc", x + size * 0.38, y - size * 0.5, size * 0.12, size * 0.4, color_black, 60, -24 - twitch)
				Stamp("disc", x, y, size * 1.16, size * 1.12, fur)
			end,
			front = function(target, _, x, y, size)
				Stamp("ring", x, y, size * 1.08, size * 1.08, target == LocalPlayer() and glow or fur)
			end,
		}
	end

	local function Tall(w) return ui.PersonTall(styles[1], w) + math.floor(w * 0.2) end

	local places, tileW, scrolls = ui.Cluster(b, b.x, b.y + S(20), b.wide, b.tall - S(30), b.players, {
		max = 214, min = 96, gap = 24, line = 16, tall = Tall, snake = true,
		bend = function(t) return S(26) * (1 + math.sin(t * math.pi * 3)) end,
	}, function(parent, ply, x, y, w, h, index)
		local ears = math.floor(w * 0.2)
		ui.Person(b, parent, ply, x, y + ears, w, h - ears, styles[(index - 1) % #furs + 1])
	end)

	-- The vine passes under everybody.
	local vine = {}
	if not scrolls and #places > 0 then
		local low = tileW * 0.2 + tileW * 0.62
		local lastX, lastY = -S(40), places[1].y + low + S(60)

		for i = 1, #places + 1 do
			local place = places[i]
			local x = place and place.x + tileW / 2 or lastX > b.w / 2 and b.w + S(40) or -S(40)
			local y = place and place.y + low or lastY + S(60)
			for _, point in ipairs(ui.Curve(lastX, lastY, x, y, (lastX + x) / 2, (lastY + y) / 2 + S(46), 8)) do vine[#vine + 1] = point end
			lastX, lastY = x, y
		end
	end

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, night, 205, Tint(2, 8, 12))
		Stamp("glow", w * 0.5, h * 0.35, w * 1.1, h * 1.3, Tint(70, 160, 170), 90)
		for i = 0, 4 do Stamp("smoke", (w * i / 4 + now * S(10)) % (w * 1.3) - w * 0.15, h * 0.72, S(900), S(420), Tint(90, 150, 150), 50, i * 70) end

		-- Rain
		if not ui.Low() then
			for i = 1, 90 do
				local fall = (Random(i) + now * (0.9 + 0.7 * Random(i + 7))) % 1
				local x, long = Random(i + 100) * w * 1.1 - fall * S(60), S(60 + 70 * Random(i + 3))
				ui.Line(x, fall * (h + long) - long, x - S(5), fall * (h + long), S(2), Tint(170, 220, 230), 50 + 60 * Random(i))
			end
			for i = 1, 12 do
				local wave = (Random(i) + now * 0.7) % 1
				Stamp("ringthin", Random(i + math.floor(Random(i) + now * 0.7) * 3) * w, h - ground * (0.25 + 0.6 * Random(i + 30)), S(130) * wave, S(34) * wave, glow, 200 * (1 - wave))
			end
		end

		Art("drips", -S(20), -S(10), w * 0.5 + S(20), S(230), Tint(20, 52, 42))
		Art("drips", w * 0.5 - S(4), -S(10), w * 0.5 + S(30), S(190), Tint(20, 52, 42))
		Art("drips", -w * 0.1, -S(20), w * 0.62, S(150), moss)
		Art("drips", w * 0.5, -S(20), w * 0.62, S(130), moss)

		ui.Trail(vine, S(18), Tint(16, 40, 32))
		ui.Trail(vine, S(9), moss)
		for i = 4, #vine, 7 do
			local side = i % 2 == 0 and 1 or -1
			Stamp("disc", vine[i].x + S(8), vine[i].y + side * S(13), S(28), S(12), Tint(72, 140, 96), 255, side * 40)
		end

		ui.Title(b, w / 2, S(94), {size = 86, color = Tint(226, 252, 244), glow = Tint(0, 60, 54)})
		ui.Info(b, glow)
		audience()
	end
end
--//

--\\ Hot potato: everybody sits around it
function zb.Boards.patates(b)
	local hot, brown, cream = Tint(255, 128, 32), Tint(92, 56, 28), Tint(255, 236, 204)
	local skins = {Tint(222, 172, 98), Tint(200, 146, 80), Tint(236, 190, 120), Tint(186, 128, 74)}
	local audience = ui.Audience(b, {face = "comic", size = 18, title = hot, ring = hot, color = cream})
	local middleX, middleY = b.w / 2, b.y + b.tall / 2
	local styles = {}

	for i, skin in ipairs(skins) do
		styles[i] = {
			shape = "potato", part = 0.78, size = 20, gap = 12, face = "comic", color = cream, bob = S(3),
			back = function(_, hover, x, y, size)
				Stamp("glow", x, y + size * 0.1, size * 1.9, size * 1.9, hover > 0 and hot or color_black, 170)
				ui.Fill(ui.Shape("potato", x - size * 0.6, y - size * 0.59, size * 1.2, size * 1.2), brown)
				ui.Fill(ui.Shape("potato", x - size * 0.58, y - size * 0.58, size * 1.14, size * 1.14), skin)
			end,
			front = function(target, _, x, y, size)
				ui.Trail(ui.Shape("potato", x - size * 0.59, y - size * 0.585, size * 1.17, size * 1.17), S(6), target == LocalPlayer() and color_white or brown, 255, true)
				ui.Trail(ui.Shape("potato", x - size / 2, y - size / 2, size, size), S(5), brown, 255, true)
				Stamp("disc", x - size * 0.42, y + size * 0.36, S(7), S(5), brown)
				Stamp("disc", x + size * 0.1, y + size * 0.54, S(8), S(4), brown)
				Stamp("disc", x + size * 0.5, y - size * 0.12, S(5), S(7), brown)
			end,
		}
	end

	local _, _, rows = ui.Ring(b, b.x + b.wide * 0.03, b.y, b.wide * 0.94, b.tall, b.players, {
		max = 186, min = 88, gap = 16, line = 10, hole = 160,
		tall = function(w) return ui.PersonTall(styles[1], w) end,
	}, function(parent, ply, x, y, w, h, index)
		local own = table.Copy(styles[(index - 1) % #skins + 1])
		own.tilt = (Random(index) - 0.5) * 14
		ui.Person(b, parent, ply, x, y, w, h, own)
	end)

	b.Paint = function(w, h)
		local now = ui.Now()
		local jump = math.abs(math.sin(now * 3)) * S(14)
		local size = S(rows and 560 or 330)
		local alpha = rows and 110 or 255

		ui.Backdrop(b, Tint(40, 20, 8), 205, Tint(14, 6, 2))
		Stamp("glow", middleX, middleY, w * 1.1, h * 1.6, hot, 120)
		Stamp("burst", middleX, middleY, w * 1.2, w * 1.2, Tint(255, 190, 80), 26, now * 4)

		-- Flames, potato, steam
		for i = -3, 3 do
			local flicker = 1 + 0.16 * math.sin(now * 9 + i * 2)
			Stamp("flame", middleX + i * size * 0.17, middleY + size * 0.12 - size * 0.16 * flicker, size * 0.36, size * (0.86 - math.abs(i) * 0.1) * flicker, hot, alpha * 0.82, i * -5)
		end
		for i = -2, 2 do
			local flicker = 1 + 0.2 * math.sin(now * 11 + i * 3)
			Stamp("flame", middleX + i * size * 0.16, middleY + size * 0.2 - size * 0.12 * flicker, size * 0.24, size * 0.52 * flicker, Tint(255, 216, 90), alpha * 0.9, i * -5)
		end
		Stamp("glow", middleX, middleY + size * 0.42, size * 1.3, size * 0.34, color_black, alpha)
		Stamp("potato", middleX, middleY - jump, size, size * 0.8, color_white, alpha, math.sin(now * 3) * 5)
		if not ui.Low() then
			for i = 1, 5 do
				local rise = (i / 5 + now * 0.22) % 1
				Stamp("smoke", middleX + math.sin(now + i * 2) * size * 0.2, middleY - size * (0.35 + 0.55 * rise), size * (0.3 + 0.4 * rise), size * (0.3 + 0.4 * rise), cream, 90 * (1 - rise), i * 50)
			end
		end

		ui.Title(b, w / 2, S(78), {face = "comic", size = 88, color = Tint(255, 214, 120), outline = Tint(70, 30, 8), subFace = "comic", sub = cream})
		ui.Info(b, hot, "comic")
		audience()
	end
end
--//
