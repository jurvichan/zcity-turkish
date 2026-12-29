-- Scoreboards of the team modes. The teams are the ones from cl_mode_themes.lua.
local ui = zb.BoardUI
local Tint, S, Art, Stamp, Write, Random = ui.Tint, ui.S, ui.Art, ui.Stamp, ui.Write, ui.Random
local left, center, right, top = TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP

-- Returns the players of both teams. Everybody else goes to the spectators, except players of the team called extra.
local function Split(b, extra)
	local teams, others, extras = {[0] = {}, [1] = {}}, {}, {}

	for _, ply in ipairs(b.players) do table.insert(teams[ply:Team()] or (ply:Team() == extra and extras) or others, ply) end
	for _, ply in ipairs(b.watchers) do others[#others + 1] = ply end

	return teams[0], teams[1], others, extras
end

local function Lighter(color, mul)
	return Color(math.min(255, color.r * mul), math.min(255, color.g * mul), math.min(255, color.b * mul))
end

local function TeamName(index)
	return hg.L(hg.MenuTheme.teams[index].key)
end

-- Ping as a dot and a number. x is the outer end.
local function Ping(ply, size, x, y, align, color)
	local ping = tostring(ply:Ping() or 0)
	local dot, side = math.max(5, S(9)), align == right and -1 or 1

	Stamp("disc", x + side * dot / 2, y, dot, dot, ui.PingColor(ply))
	Write(ping, "bold", size, x + side * (dot + S(5)), y, color, align, center)
end

--\\ Team deathmatch: two brush strokes crash into each other
function zb.Boards.tdm(b)
	local colors = {[0] = Tint(196, 32, 34), Tint(28, 98, 196)}
	local bright = {[0] = Tint(255, 120, 96), Tint(130, 196, 255)}
	local red, blue, others = Split(b)
	local audience = ui.Audience(b, {list = others, title = Tint(220, 226, 235), ring = Tint(150, 160, 175)})
	local slope = S(120)
	local headY = b.y + S(20)
	local listY, listH = b.y + S(96), b.tall - S(110)
	local listW = b.w / 2 - S(150) - b.x - slope

	local function Squad(list, index, x)
		local flip = index == 1

		ui.Lines(b, x, listY, listW, listH, list, {tall = 78, min = 300, gap = 9, first = 0.72, flip = not flip, shift = function(t) return slope * (1 - 2 * t) end}, function(parent, ply, lineX, y, w, h)
			local faceX = flip and h / 2 or w - h / 2
			local name = math.Clamp(h / S(1) * 0.36, 19, 27)
			local size = h * 0.9

			ui.Token(b, parent, ply, lineX, y, w, h, {
				face = {"disc", faceX - size / 2, h * 0.05, size, size},
				badge = {faceX + (flip and 1 or -1) * h * 0.4, h * 0.82},
				grow = 0.05,
				back = function(_, hover, wide, high)
					local long = wide * (1.02 + 0.06 * hover)
					Stamp(ply:EntIndex() % 2 == 0 and "brush1" or "brush2", flip and long / 2 or wide - long / 2, high / 2, long, high * 1.12, colors[index], 215 + 40 * hover, flip and 0 or 180)
				end,
				front = function(target, hover, wide, high)
					local x1 = flip and high + S(12) or wide - high - S(12)
					Stamp("ring", faceX, high / 2, size * 1.1, size * 1.1, (hover > 0.5 or target == LocalPlayer()) and color_white or bright[index])
					Write(target:Name(), "bold", name, x1, high / 2, color_white, flip and left or right, center, wide - high - S(96))
					Ping(target, name * 0.75, flip and wide - S(10) or S(10), high / 2, flip and right or left, color_white)
				end,
			})
		end)
	end

	Squad(red, 0, b.x + slope)
	Squad(blue, 1, b.w - b.x - slope - listW)

	-- The crack between the teams
	local crack = {}
	for i = 0, 10 do
		local t = i / 10
		crack[#crack + 1] = {x = b.w / 2 + S(190) * (1 - 2 * t) + (i % 2 == 0 and -1 or 1) * S(18 + 26 * Random(i)), y = b.y - S(8) + t * (b.tall + S(14))}
	end

	b.Paint = function(w, h)
		local now = ui.Now()
		local flash = 0.75 + 0.25 * math.sin(now * 7) * math.sin(now * 3.1)

		ui.Backdrop(b, Tint(10, 12, 18), 190)
		Stamp("glow", 0, h / 2, w * 1.2, h * 1.8, colors[0], 170)
		Stamp("glow", w, h / 2, w * 1.2, h * 1.8, colors[1], 170)
		Stamp("brushwide", w * 0.17, h * 0.58, w * 0.8, h * 0.95, colors[0], 60, 186)
		Stamp("brushwide", w * 0.83, h * 0.5, w * 0.8, h * 0.95, colors[1], 60, 6)

		ui.Trail(crack, S(60), Tint(200, 220, 255), 26 * flash)
		ui.Trail(crack, S(22), Tint(210, 226, 255), 90 * flash)
		ui.Trail(crack, S(7), color_white, 255)

		-- VS
		ui.Push(b.frame, w / 2, h * 0.54, -9, 1)
		Stamp("splat1", w / 2, h * 0.54, S(390), S(390), Tint(12, 12, 16), 240)
		ui.Outlined("VS", "impact", 170, w / 2, h * 0.54, color_white, center, center, Tint(20, 20, 26), S(9))
		ui.Pop()

		for index = 0, 1 do
			local x = w / 2 + (index == 0 and -1 or 1) * (listW * 0.55 + S(150)) + slope * 0.8
			ui.Push(b.frame, x, headY + S(24), -4, 1)
			Write(TeamName(index) .. "  " .. #(index == 0 and red or blue), "impact", 66, x, headY + S(24), bright[index], center, center, nil, Tint(0, 0, 0))
			ui.Pop()
		end

		ui.Title(b, w / 2, S(76), {face = "impact", size = 100, color = color_white, angle = 0})
		ui.Info(b, color_white, "impact")
		audience()
	end
end
--//

--\\ Counter-Strike: both teams bend around the round clock
function zb.Boards.cstrike(b)
	local colors = {[0] = Tint(240, 172, 52), Tint(84, 172, 255)}
	local terrorists, counters, others = Split(b)
	local audience = ui.Audience(b, {list = others, title = Tint(210, 220, 230), ring = Tint(140, 150, 160)})
	local middleX, middleY = b.w / 2, b.y + b.tall / 2 + S(6)
	local radius = math.min(S(430), b.w * 0.27)
	local listW = middleX - radius - b.x
	local listH = b.tall
	local listY = middleY - listH / 2

	-- How much a line at t moves towards the middle to follow the circle
	local function Bow(t)
		local far = math.min(math.abs(t - 0.5) * listH, radius * 0.86)

		return radius - math.sqrt(radius ^ 2 - far ^ 2)
	end

	local function Squad(list, index, x)
		local flip = index == 1

		ui.Lines(b, x, listY, listW, listH, list, {tall = 72, min = 230, gap = 8, first = 0.68, flip = not flip, shift = function(t) return (flip and -1 or 1) * Bow(t) end}, function(parent, ply, lineX, y, w, h)
			local size = h * 0.86
			local faceX = flip and h / 2 or w - h / 2
			local name = math.Clamp(h / S(1) * 0.35, 18, 25)

			ui.Token(b, parent, ply, lineX, y, w, h, {
				face = {"disc", faceX - size / 2, (h - size) / 2, size, size},
				badge = {faceX + (flip and 1 or -1) * h * 0.38, h * 0.82},
				grow = 0.05,
				back = function(target, hover, wide, high)
					local own = target == LocalPlayer()
					Stamp("glow", faceX, high / 2, size * 2, size * 2, colors[index], 60 + 120 * hover)
					ui.Gradient(flip and "left" or "right", flip and high / 2 or 0, high * 0.2, wide - high / 2, high * 0.6, colors[index], (own and 90 or 38) + 80 * hover)
				end,
				front = function(target, hover, wide, high)
					local x1 = flip and high + S(10) or wide - high - S(10)
					Stamp("ring", faceX, high / 2, size * 1.1, size * 1.1, (hover > 0.5 or target == LocalPlayer()) and color_white or colors[index])
					Write(target:Name(), "bold", name, x1, high / 2, color_white, flip and left or right, center, wide - high - S(84))
					Ping(target, name * 0.75, flip and wide - S(4) or S(4), high / 2, flip and right or left, color_white)
				end,
			})
		end)
	end

	Squad(terrorists, 0, b.x)
	Squad(counters, 1, middleX + radius)

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, Tint(14, 17, 20), 205)
		Stamp("glow", 0, middleY, w * 1.1, h * 1.6, colors[0], 105)
		Stamp("glow", w, middleY, w * 1.1, h * 1.6, colors[1], 105)
		ui.Repeat("topo", 0, 0, w, h, S(900), color_white, 14)

		local inner = radius * 2 - S(50)
		Stamp("glow", middleX, middleY, inner * 1.5, inner * 1.5, color_black, 255)
		Stamp("ringthin", middleX, middleY, inner, inner, color_white, 110)
		Stamp("ring", middleX, middleY, inner * 0.86, inner * 0.86, color_white, 14)

		-- Marks of the clock, one lights up every second
		local second = math.floor(CurTime() - zb.ROUND_START) % 60
		for i = 0, 59 do
			local angle = math.rad(i * 6 - 90)
			local far = inner / 2 - S(14)
			local long = i % 5 == 0 and S(22) or S(11)
			local color = math.cos(angle) < 0 and colors[0] or colors[1]
			local on = zb.ROUND_STATE == 1 and i <= second
			ui.Line(middleX + math.cos(angle) * far, middleY + math.sin(angle) * far, middleX + math.cos(angle) * (far - long), middleY + math.sin(angle) * (far - long), S(4), color, on and 255 or 60)
		end
		for i = 0, 1 do
			local angle = math.rad(now * (i == 0 and 12 or -8) + i * 90)
			for side = 0, 1 do
				local turned = angle + side * math.pi
				Stamp("disc", middleX + math.cos(turned) * inner * 0.4, middleY + math.sin(turned) * inner * 0.4, S(12), S(12), colors[side], 200)
			end
		end

		Write(ui.Elapsed(), "bold", 150, middleX, middleY - S(6), color_white, center, center)
		Write(game.GetMap(), "bold", 26, middleX, middleY - S(124), Tint(190, 200, 210), center, center, inner * 0.6)
		for index = 0, 1 do
			local side = index == 0 and -1 or 1
			Write(tostring(#(index == 0 and terrorists or counters)), "bold", 84, middleX + side * S(78), middleY + S(124), colors[index], center, center)
			Write(TeamName(index), "bold", 20, middleX + side * S(92), middleY + S(182), colors[index], center, center, S(180))
		end
		ui.Line(middleX, middleY + S(96), middleX, middleY + S(152), S(4), color_white, 120)

		ui.Title(b, w / 2, S(70), {size = 78, color = color_white})
		ui.Info(b, color_white, nil, true)
		audience()
	end
end
--//

--\\ Riot: cardboard signs over the crowd against a wall of shields
function zb.Boards.riot(b)
	local fire, police = Tint(255, 110, 36), Tint(70, 130, 255)
	local cardboard, ink, steel = Tint(214, 164, 108), Tint(44, 26, 18), Tint(150, 180, 230)
	local rioters, cops, others = Split(b)
	local audience = ui.Audience(b, {list = others, title = Tint(225, 225, 235), ring = Tint(140, 140, 160), space = 34})
	local ground = ui.Ground(b)
	local half = b.w / 2 - b.x - S(50)
	local headY = b.y + S(22)
	local listY, listH = b.y + S(74), b.tall - S(120)

	local function SignTall(w) return math.floor(w * 1.16) end

	ui.Cluster(b, b.x, listY, half, listH, rioters, {max = 210, min = 96, gap = 14, line = 12, tall = SignTall, loose = 1}, function(parent, ply, x, y, w, h, index)
		local scale = w / 200
		local stick = math.min(h * 1.75, b.h - ground + S(24) - y) -- the crowd holds it, it ends above the spectators

		ui.Token(b, parent, ply, x, y, w, h, {
			face = {"square", 44 * scale, 26 * scale, 112 * scale, 112 * scale},
			badge = {152 * scale, 132 * scale},
			tilt = (Random(index + 3) - 0.5) * 16,
			sway = 3,
			pivot = h * 1.3,
			back = function(_, hover, wide, high)
				if parent == b.frame then ui.Line(wide / 2, high * 0.8, wide / 2, stick, S(13), Tint(120, 82, 48)) end
				Stamp("softbox", wide / 2 + S(5), high / 2 + S(8), wide * 1.5, high * 1.5, color_black, 190)
				Stamp("paper", wide / 2, high / 2, high * 1.02, wide * 1.04, hover > 0.5 and Tint(255, 206, 146) or cardboard, 255, 90)
				Stamp("softbox", wide / 2, 82 * scale, 178 * scale, 178 * scale, ink, 120)
			end,
			front = function(target, _, wide)
				ui.Line(36 * scale, 40 * scale, 62 * scale, 16 * scale, 15 * scale, Tint(238, 232, 214), 210)
				ui.Line(138 * scale, 16 * scale, 164 * scale, 40 * scale, 15 * scale, Tint(238, 232, 214), 210)
				Write(target:Name(), "impact", math.Clamp(27 * scale / S(1), 17, 28), wide / 2, 170 * scale, ink, center, center, 170 * scale, false)

				local ping = tostring(target:Ping() or 0)
				Stamp("disc", wide / 2 - ui.Wide(ping, "bold", 16) / 2 - S(4), 201 * scale, S(9), S(9), ui.PingColor(target))
				Write(ping, "bold", 16, wide / 2 + S(4), 201 * scale, ink, center, center, nil, false)
			end,
		})
	end)

	local shields = {
		shape = "shield", part = 0.76, size = 21, gap = 16,
		back = function(_, hover, x, y, size)
			Stamp("glow", x, y + size * 0.1, size * 2, size * 2, color_black, 220)
			Stamp("shield", x, y + size * 0.01, size * 1.16, size * 1.22, hover > 0.5 and color_white or steel)
			Stamp("shield", x, y, size * 1.06, size * 1.13, Tint(18, 30, 66))
		end,
		front = function(_, _, x, y, size)
			ui.Trail(ui.Shape("shield", x - size / 2, y - size / 2, size, size), S(5), Tint(18, 30, 66), 255, true)
			Stamp("shine", x, y - size * 0.05, size * 0.95, size * 0.95, color_white, 110)
		end,
	}

	ui.Cluster(b, b.w / 2 + S(50), listY, half, listH, cops, {max = 200, min = 92, gap = 14, line = 12, tall = function(w) return ui.PersonTall(shields, w) end}, function(parent, ply, x, y, w, h)
		ui.Person(b, parent, ply, x, y, w, h, shields)
	end)

	b.Paint = function(w, h)
		local now = ui.Now()
		local burn = 0.8 + 0.2 * math.sin(now * 8) * math.sin(now * 3.3)
		local siren = math.sin(now * 4)

		ui.Backdrop(b, Tint(10, 10, 18), 200)
		Stamp("glow", w * 0.14, h * 0.95, w * 1.1, h * 1.7, fire, 190 * burn)
		Stamp("glow", w * 0.86, h * 0.35, w * 1, h * 1.6, police, 130 + 60 * siren)
		Stamp("glow", w * 0.98, h * 0.2, w * 0.4, h * 0.7, Tint(255, 50, 50), 90 - 70 * siren)

		for i = 0, 7 do
			local x = (Random(i) * w * 1.3 + now * S(20 + 20 * Random(i + 9))) % (w * 1.3) - w * 0.15
			Stamp("smoke", x, h * (0.5 + 0.4 * Random(i + 5)), S(720), S(520), x < w / 2 and Tint(190, 110, 70) or Tint(120, 136, 180), 60, i * 40)
		end
		ui.Horizon(b, "crowd", 210, Tint(8, 7, 11), ground, now * 0.004 % 1)

		for index = 0, 1 do
			local x = index == 0 and b.x + half / 2 or w - b.x - half / 2
			Write(TeamName(index) .. "  " .. #(index == 0 and rioters or cops), "impact", 50, x, headY + S(14), index == 0 and Tint(255, 178, 110) or Tint(160, 200, 255), center, center)
		end

		-- The banner with the title
		Stamp("brushwide", w / 2 + S(24), S(88), S(900), S(196), Tint(238, 232, 222), 245, 2)
		ui.Title(b, w / 2, S(74), {face = "impact", size = 108, color = Tint(176, 22, 22), angle = -2, glow = false, subFace = "bold", subGap = 30})
		ui.Info(b, Tint(255, 178, 110), "impact")
		audience()
	end
end
--//

--\\ Gang wars: tags on a brick wall
function zb.Boards.gwars(b)
	local colors = {[0] = Tint(238, 42, 50), Tint(58, 206, 84)}
	local violet, swat = Tint(190, 90, 255), Tint(120, 176, 255)
	local reds, greens, others, units = Split(b, 2)
	local audience = ui.Audience(b, {list = others, face = "impact", size = 19, title = violet, ring = violet})
	local styles = {}

	local function Tag(color, picture)
		return {
			face = "impact", size = 23, part = 0.7, gap = 14,
			back = function(_, hover, x, y, size)
				Stamp(picture, x, y, size * 1.75, size * 1.75, color, 235, x * 3 % 360)
				Stamp("glow", x, y, size * 1.5, size * 1.5, color_black, 160 - 90 * hover)
			end,
			front = function(target, hover, x, y, size)
				Stamp("scratch", x, y, size * 1.26, size * 1.26, (hover > 0.5 or target == LocalPlayer()) and color_white or Lighter(color, 1.25), 255, size)
			end,
		}
	end

	styles[0], styles[1] = Tag(colors[0], "spray"), Tag(colors[1], "spray")
	styles[2] = Tag(swat, "spray")

	local function Tall(w) return ui.PersonTall(styles[0], w) end
	local function Make(style)
		return function(parent, ply, x, y, w, h, index)
			local own = table.Copy(style)
			own.tilt = (Random(index + 7) - 0.5) * 10
			ui.Person(b, parent, ply, x, y, w, h, own)
		end
	end

	local swatX, swatY
	if #units > 0 then
		local tall = Tall(S(112))
		b.tall = b.tall - tall - S(20)
		swatY = b.y + b.tall + S(16)
		swatX = ui.Cluster(b, b.w * 0.2, swatY, b.w * 0.6, tall, units, {max = 112, min = 84, gap = 26, tall = Tall}, Make(styles[2]))[1].x
	end

	local half = b.w / 2 - b.x - S(40)
	local listY, listH = b.y + S(110), b.tall - S(120)
	ui.Cluster(b, b.x, listY, half, listH, reds, {max = 200, min = 92, gap = 18, line = 14, loose = 1, tall = Tall}, Make(styles[0]))
	ui.Cluster(b, b.w / 2 + S(40), listY, half, listH, greens, {max = 200, min = 92, gap = 18, line = 14, loose = 1, tall = Tall}, Make(styles[1]))

	b.Paint = function(w, h)
		ui.Backdrop(b, Tint(30, 20, 38), 225)
		ui.Repeat("bricks", 0, 0, w, h, S(420), Tint(196, 150, 190), 46)
		Stamp("splat1", w * 0.13, h * 0.72, S(860), S(860), colors[0], 75, 20)
		Stamp("splat1", w * 0.88, h * 0.66, S(860), S(860), colors[1], 70, 130)
		Stamp("splat2", w * 0.52, h * 0.62, S(560), S(560), violet, 60, 80)
		Art("vignette", 0, 0, w, h, color_black, 200)

		for index = 0, 1 do
			local x, y = index == 0 and b.x + half * 0.5 or w - b.x - half * 0.5, b.y + S(48)
			ui.Push(b.frame, x, y, index == 0 and -5 or 4, 1)
			Stamp("brush1", x + S(index == 0 and 60 or -60), y + S(4), S(600), S(120), colors[index], 235, index == 0 and 0 or 180)
			ui.Outlined(TeamName(index) .. "  " .. #(index == 0 and reds or greens), "impact", 72, x, y, color_white, center, center, Tint(16, 10, 22), S(5))
			ui.Pop()
		end

		if swatY then Write("SWAT", "impact", 44, swatX - S(30), swatY + S(42), swat, right, center) end

		-- The title is sprayed in three layers.
		local title, size = ui.Label(b, "title"), 122
		local x, y = w / 2, S(84)
		local wide = ui.Wide(title, "impact", size)
		ui.Push(b.frame, x, y, -3, 1)
		Stamp("spray", x - wide * 0.3, y, S(420), S(230), violet, 150)
		Stamp("spray", x + wide * 0.3, y, S(420), S(230), violet, 150)
		ui.Outlined(title, "impact", size, x + S(9), y + S(9), Tint(16, 8, 30), center, center, Tint(16, 8, 30), S(6))
		ui.Outlined(title, "impact", size, x, y, Tint(255, 232, 80), center, center, Tint(130, 30, 190), S(6))
		Stamp("crown", x - wide / 2 - S(4), y - S(64), S(110), S(74), Tint(255, 232, 80), 255, 18)
		ui.Pop()
		for i = 0, 5 do
			local drip = x + (i / 5 - 0.5) * wide * 0.9 + S(20) * Random(i)
			ui.Line(drip, y + S(40), drip, y + S(48 + 24 * Random(i + 3)), S(6), Tint(130, 30, 190))
		end

		Write(ui.Subtitle(), "bold", 23, w / 2, S(166), color_white, center, top, w * 0.5)
		ui.Info(b, Tint(255, 232, 80), "impact")
		audience()
	end
end
--//

--\\ Half-Life 2 deathmatch: rusty Resistance, cold Combine and the beam of the Citadel between them
function zb.Boards.hl2dm(b)
	local orange, cyan = Tint(255, 150, 40), Tint(80, 226, 240)
	local rebels, combine, others = Split(b)
	local audience = ui.Audience(b, {list = others, title = cyan, ring = cyan, face = "mono", size = 18})
	local gapX = S(110)
	local half = b.w / 2 - b.x - gapX
	local listY, listH = b.y + S(80), b.tall - S(90)

	local free = {
		size = 21, part = 0.74, gap = 14, face = "bold",
		back = function(_, hover, x, y, size)
			Stamp("spray", x, y, size * 1.62, size * 1.62, orange, 150 + 90 * hover, y)
			Stamp("glow", x, y, size * 1.4, size * 1.4, color_black, 150)
		end,
		ring = orange,
	}
	local cold = {
		shape = "hex", size = 20, part = 0.8, gap = 12, face = "mono", color = Tint(206, 250, 255),
		back = function(_, hover, x, y, size)
			Stamp("glow", x, y, size * 1.9, size * 1.9, cyan, 90 + 130 * hover)
		end,
		front = function(target, hover, x, y, size)
			local line = ui.Now() * 0.6 % 1
			local color = (hover > 0.5 or target == LocalPlayer()) and color_white or cyan
			local half_ = size * 0.43 * math.min(1, 2 * math.min(line, 1 - line) + 0.1)
			ui.Trail(ui.Shape("hex", x - size / 2, y - size / 2, size, size), S(6), color, 255, true)
			ui.Trail(ui.Shape("hex", x - size * 0.57, y - size * 0.57, size * 1.14, size * 1.14), S(2), color, 130, true)
			ui.Line(x - half_, y + (line - 0.5) * size * 0.9, x + half_, y + (line - 0.5) * size * 0.9, S(3), cyan, 170)
		end,
	}

	ui.Cluster(b, b.x, listY, half, listH, rebels, {max = 190, min = 90, gap = 16, line = 14, loose = 0.8, tall = function(w) return ui.PersonTall(free, w) end}, function(parent, ply, x, y, w, h, index)
		local own = table.Copy(free)
		own.tilt = (Random(index) - 0.5) * 8
		ui.Person(b, parent, ply, x, y, w, h, own)
	end)
	ui.Cluster(b, b.w / 2 + gapX, listY, half, listH, combine, {max = 182, min = 90, gap = 16, line = 14, tall = function(w) return ui.PersonTall(cold, w) end}, function(parent, ply, x, y, w, h)
		ui.Person(b, parent, ply, x, y, w, h, cold)
	end)

	-- The Citadel, from the top down
	local middle = b.w / 2
	local tower = {
		ui.Shape("square", middle - S(34), b.h * 0.2, S(68), b.h),
		ui.Poly(middle - S(34), b.h * 0.36, middle + S(34), b.h * 0.36, middle + S(74), b.h, middle - S(74), b.h),
		ui.Poly(middle - S(60), b.h * 0.58, middle - S(20), b.h * 0.54, middle + S(110), b.h, middle - S(110), b.h),
	}

	b.Paint = function(w, h)
		local now = ui.Now()
		local power = 0.85 + 0.15 * math.sin(now * 11) * math.sin(now * 4.7)

		ui.Backdrop(b, Tint(10, 16, 20), 205)
		Stamp("glow", 0, h * 0.6, w * 1.1, h * 1.7, Tint(210, 96, 24), 150)
		Stamp("glow", w, h * 0.4, w * 1.1, h * 1.7, Tint(20, 130, 150), 160)
		Stamp("lambda", w * 0.24, h * 0.56, S(620), S(620), orange, 26, 8)

		-- Beam, tower, city
		Stamp("glow", middle, h * 0.18, S(900), h * 1.1, cyan, 130 * power)
		ui.Line(middle, -S(20), middle, h * 0.22, S(70), cyan, 70 * power)
		ui.Line(middle, -S(20), middle, h * 0.22, S(26), Tint(214, 252, 255), 220 * power)
		for _, part in ipairs(tower) do ui.Fill(part, Tint(12, 22, 30)) end
		for i = 0, 9 do
			local y = h * (0.26 + i * 0.07)
			ui.Line(middle - S(16) + (i % 3) * S(12), y, middle - S(16) + (i % 3) * S(12), y + S(26), S(4), cyan, 90 + 130 * Random(i + math.floor(now * 2)))
		end
		if not ui.Low() then
			for i = 1, 14 do
				local rise = (Random(i) + now * (0.2 + 0.2 * Random(i + 9))) % 1
				Stamp("glow", middle + math.sin(now * 2 + i * 2) * S(60), h * 0.24 * (1 - rise), S(26), S(26), cyan, 255 * (1 - rise))
			end
		end
		ui.Horizon(b, "city", 170, Tint(6, 10, 14), ui.Ground(b) * 0.5)

		Write(TeamName(0) .. "  " .. #rebels, "bold", 46, b.x + half / 2, b.y + S(34), orange, center, center, nil, Tint(70, 24, 0))
		Write(TeamName(1) .. "  " .. #combine, "mono", 44, w - b.x - half / 2, b.y + S(34), cyan, center, center, nil, Tint(0, 60, 74))

		ui.Title(b, w / 2, S(74), {face = "mono", size = 78, color = Tint(226, 252, 255), glow = Tint(0, 110, 130)})
		ui.Info(b, cyan, "mono")
		audience()
	end
end
--//

--\\ Crisis response: pins on the map of the operation, one dashed route connects them
function zb.Boards.criresp(b)
	local red, paper, line = Tint(226, 40, 42), Tint(226, 220, 200), Tint(150, 178, 160)
	local audience = ui.Audience(b, {face = "mono", size = 18, title = red, ring = red, color = paper})

	local function Tall(w) return math.floor(w * 208 / 160 * 0.86) + ui.CaptionTall("mono", 19) + S(4) end

	local places, tileW, scrolls = ui.Cluster(b, b.x + S(20), b.y + S(20), b.wide - S(40), b.tall - S(24), b.players, {
		max = 178, min = 92, gap = 34, line = 34, tall = Tall, snake = true, loose = 0.5,
		bend = function(t) return S(36) * (1 + math.sin(t * math.pi * 3)) end,
	}, function(parent, ply, x, y, w, h)
		local wide = w * 0.86
		local high = wide * 208 / 160
		local size = wide * 0.76

		ui.Token(b, parent, ply, x, y, w, h, {
			face = {"disc", (w - size) / 2, wide * 0.5 - size / 2, size, size},
			badge = {w / 2 + size * 0.42, wide * 0.5 + size * 0.42},
			pivot = high,
			grow = 0.14,
			back = function(_, hover, middle)
				Stamp("glow", middle / 2, high, wide * 0.9, wide * 0.34, color_black, 255)
				Stamp("pin", middle / 2 + S(3), high / 2 + S(4), wide, high, color_black, 150)
				Stamp("pin", middle / 2, high / 2, wide, high, (hover > 0.5 or ply == LocalPlayer()) and paper or red)
			end,
			front = function(target, _, middle)
				Stamp("ring", middle / 2, wide * 0.5, size * 1.1, size * 1.1, Tint(60, 8, 12))
				ui.Caption(target, "mono", 19, middle / 2, high + S(2), middle * 1.12, paper)
			end,
		})
	end)

	local route = {}
	if not scrolls then
		local tip = tileW * 0.86 * 208 / 160
		local lastX, lastY = 0, places[1] and places[1].y + tip or 0

		for _, place in ipairs(places) do
			local x, y = place.x + tileW / 2, place.y + tip
			for _, point in ipairs(ui.Curve(lastX, lastY, x, y, (lastX + x) / 2, (lastY + y) / 2 - S(110), 14)) do route[#route + 1] = point end
			lastX, lastY = x, y
		end
	end

	b.Paint = function(w, h)
		local now = ui.Now()

		ui.Backdrop(b, Tint(18, 28, 30), 236)
		ui.Repeat("topo", 0, 0, w, h, S(820), line, 70, now * 0.004, now * 0.002)
		for i = 1, 9 do
			ui.Rect(w * i / 10, 0, 1, h, line, 26)
			Write(string.char(64 + i), "mono", 18, w * i / 10 + S(6), h - S(24), line, nil, nil, nil, false)
		end
		for i = 1, 5 do ui.Rect(0, h * i / 6, w, 1, line, 26) end
		Stamp("stain", w * 0.87, h * 0.72, S(380), S(380), Tint(120, 74, 34), 190, 40)
		Stamp("glow", w / 2, h * 0.52, w * 0.8, h * 0.9, red, 34)

		-- Dashes of the route walk towards the goal.
		local step = math.floor(now * 6)
		for i = 1, #route - 1 do
			if (i - step) % 3 ~= 0 then ui.Line(route[i].x, route[i].y, route[i + 1].x, route[i + 1].y, S(6), paper, 190) end
		end

		ui.Title(b, w / 2, S(78), {face = "mono", size = 84, color = paper})
		ui.Info(b, red, "mono")

		-- Stamp
		local x, y = w - S(330), S(124)
		ui.Push(b.frame, x, y, 14, 1)
		Stamp("scratch", x, y, S(300), S(130), red, 220)
		Write(hg.L("mode-themes.secret"), "impact", 60, x, y, red, center, center, nil, false)
		ui.Pop()
		audience()
	end
end
--//
