-- The moving pictures and the lettering at the start of a round.
--
-- zb.StartScreens.<theme name> says what happens (cl_start_modes.lua), theme names are the ones in cl_mode_themes.lua:
--   shots       list of pictures, each one stays until the next one starts:
--                 at        second when it starts, counted from the start of the round
--                 picture   name of a picture (zb.BoardArt)
--                 zoom      {from, to} or function(time), 1 is the whole picture
--                 focus     {x, y}, the point of the picture it moves towards (0 to 1)
--                 long      seconds the zoom takes, without it until the next shot
--                 blend     seconds in which it covers the shot before it
--                 tear      true: the tape loses the signal for a moment at the cut
--                 shake     how much the picture shakes at the start of the shot
--                 light     number or function(time) -> 0 (black) to 1
--                 count     the shot is a moving picture: <picture>_001 to <picture>_<count>, speed of them per second. The last one stays.
--   text        {x, y, wide, tall}, the box for the lettering on a 1920x1080 screen. side = "right" puts it at the right edge of the
--               box, low = true at its lower edge. Keep away from the lower left corner, the chat is there.
--   sounds      list of {second, path, volume, pitch}
--   music       name of an .ogg file (zb.BoardArt), it plays from the first second on
--   over        function(time, alpha, place), paints things on the picture. place(x, y) returns where a point of it is now.
--   film        old film with scratches instead of a video tape
-- Modes without an entry get the lettering on black.
--
-- Everybody sees the same pictures. Never show who has which role.

zb.StartScreens = {}

local start = {}
zb.StartScreen = start

local board = zb.BoardUI
local S = board.S
local edges = {up = Material("vgui/gradient-u"), down = Material("vgui/gradient-d"), left = Material("vgui/gradient-l"), right = Material("vgui/gradient-r")}
local glow = Material("sprites/light_glow02_add")

local plain = {text = {90, 96, 760, 560}}

local function Low()
	return hg.ConVars.potatopc:GetBool()
end

local function Random(seed)
	return (math.sin(seed * 127.1 + 311.7) * 43758.5453) % 1
end

-- The box for the lettering in pixels of this screen. It keeps its distance to the edge it stands at.
function start.Box(text)
	local wide, tall = S(text[3]), S(text[4])
	local x = text.side == "right" and ScrW() - S(1920 - text[1]) or S(text[1])
	local y = text.low and ScrH() - S(1080 - text[2]) or S(text[2])

	return x, y, wide, tall
end

local function Get(name)
	return zb.StartScreens[name] or plain
end

-- 0 at from, 1 at to, soft in between
local function Ramp(value, from, to)
	value = math.Clamp((value - from) / (to - from), 0, 1)

	return value * value * (3 - 2 * value)
end

start.Random, start.Ramp = Random, Ramp

local block = 0 -- height of the lettering in the last frame

--\\ Pictures
local lastTime, lastName = -1, nil
local loaded = 0

-- Names of all pictures of a screen in the order in which they are needed
local function Names(screen)
	if screen.names then return screen.names end

	local names = {}

	for _, shot in ipairs(screen.shots) do
		if shot.count then
			shot.names = {}

			for i = 1, shot.count do
				shot.names[i] = ("%s_%03d"):format(shot.picture, i)
				names[#names + 1] = shot.names[i]
			end
		else
			names[#names + 1] = shot.picture
		end
	end

	screen.names = names

	return names
end

-- One picture per frame, so the game does not stop for all of them at once. It starts while the screen is still black.
local function Load(screen)
	local name = Names(screen)[loaded + 1]
	if not name then return end

	zb.BoardArt.Get(name)
	loaded = loaded + 1
end

-- The music of the running screen. It is loaded first and then set to the right second, so it always fits the pictures.
local music

local function Music(screen, name)
	if IsValid(music) then music:Stop() end
	music = nil

	local path = screen.music and zb.BoardArt.Path(screen.music)
	if not path then return end

	sound.PlayFile("data/" .. path, "noplay noblock", function(channel)
		if not IsValid(channel) then return end

		-- lastTime: how far the pictures are by now
		if lastName ~= name or lastTime > channel:GetLength() then channel:Stop() return end

		music = channel
		channel:SetVolume((screen.loud or 1) * GetConVar("snd_musicvolume"):GetFloat())
		channel:SetTime(math.max(lastTime, 0))
		channel:Play()
	end)
end

local function Sounds(screen, from, to)
	for _, one in ipairs(screen.sounds or {}) do
		-- Somebody who joins later does not hear everything at once.
		if one[1] > from and one[1] <= to and to - one[1] < 0.3 then LocalPlayer():EmitSound(one[2], 0, one[4] or 100, one[3] or 1, CHAN_STATIC) end
	end
end

local placeU, placeV, placeWide, placeTall = 0, 0, 1, 1

-- Where a point of the picture (0 to 1) is on the screen
local function Place(x, y)
	return (x - placeU) / placeWide * ScrW(), (y - placeV) / placeTall * ScrH()
end

local function Shot(shot, ends, t, alpha, film)
	local material = zb.BoardArt.Get(shot.names and shot.names[1] or shot.picture)
	if not material or alpha <= 0 then return end

	local w, h = ScrW(), ScrH()
	local low = Low()
	local age = t - shot.at

	-- A moving picture: the next one already shines through, that makes it smooth no matter how many frames the game has.
	local following, part

	if shot.count then
		local at = math.Clamp(age * shot.speed, 0, shot.count - 1)
		local index = math.floor(at)

		part = at - index
		material = zb.BoardArt.Get(shot.names[index + 1]) or material
		following = part > 0 and zb.BoardArt.Get(shot.names[index + 2])
	end

	-- The part of the picture that fits the screen, then the zoom
	local wide, tall = 1, 1
	if w / h > 16 / 9 then tall = 16 / 9 / (w / h) else wide = w / h / (16 / 9) end

	local zoom = 1
	if isfunction(shot.zoom) then zoom = shot.zoom(t) elseif shot.zoom then zoom = Lerp(math.Clamp(age / (shot.long or ends - shot.at), 0, 1), shot.zoom[1], shot.zoom[2]) end

	-- A hand holds the camera, that needs a bit of space at the edges.
	local moveX, moveY = 0, 0
	if not low then
		local shake = (shot.shake or 0) * math.exp(-age * 2.2)
		local hand = film and 0.3 or 1

		zoom = zoom * (1.015 + shake * 0.05)
		moveX = math.sin(t * 1.7) * 0.003 * hand + (math.sin(t * 61) + math.sin(t * 43 + 1)) * 0.012 * shake
		moveY = math.sin(t * 2.3 + 1) * 0.003 * hand + (math.sin(t * 53 + 2) + math.sin(t * 71)) * 0.014 * shake
		if film then moveY = moveY + (Random(math.floor(t * 18)) - 0.5) * 0.004 end -- the film does not run straight
	end

	wide, tall = wide / zoom, tall / zoom

	local focus = shot.focus
	local u = math.Clamp((focus and focus[1] or 0.5) * (1 - wide) + moveX, 0, 1 - wide)
	local v = math.Clamp((focus and focus[2] or 0.5) * (1 - tall) + moveY, 0, 1 - tall)
	placeU, placeV, placeWide, placeTall = u, v, wide, tall

	local light = shot.light or 1
	if isfunction(light) then light = light(t) end
	light = 255 * math.Clamp(light, 0, 1)

	surface.SetMaterial(material)
	surface.SetDrawColor(light, light, light, 255 * alpha)

	if not shot.tear or low or age > 0.14 then
		surface.DrawTexturedRectUV(0, 0, w, h, u, v, u + wide, v + tall)

		if following then
			surface.SetMaterial(following)
			surface.SetDrawColor(light, light, light, 255 * alpha * part)
			surface.DrawTexturedRectUV(0, 0, w, h, u, v, u + wide, v + tall)
		end

		return
	end

	-- Torn into strips that jump sideways
	local step, count = math.floor(t * 30), 18

	for i = 0, count - 1 do
		local shift = (Random(step + i * 1.7) - 0.5) * (1 - age / 0.14) * 0.35 * wide
		local from, to = math.floor(i / count * h), math.floor((i + 1) / count * h)

		surface.DrawTexturedRectUV(0, from, w, to - from, u + shift, v + from / h * tall, u + shift + wide, v + to / h * tall)
	end
end

-- Paints the picture over the whole screen. t: seconds since the start of the round. fade: 1 covers the game, 0 shows it.
-- Call it in HUDPaintBackground. In RenderScreenspaceEffects the black of the round system (zb.fade and ScreenFade) covers it.
-- calm: only the first picture, for a screen that waits.
function start.Paint(name, t, fade, calm)
	local w, h = ScrW(), ScrH()
	surface.SetDrawColor(0, 0, 0, 255 * fade)
	surface.DrawRect(-1, -1, w + 2, h + 2)

	local screen = Get(name)
	if not screen.shots or fade <= 0 then return end

	local new = lastName ~= name or t < lastTime
	if new then lastName, lastTime, loaded = name, t < 0.5 and -1 or t, 0 end
	if not calm then Sounds(screen, lastTime, t) end
	lastTime = t
	if new and not calm then Music(screen, name) end
	Load(screen)

	local now, before
	local index = 0

	for i, shot in ipairs(screen.shots) do
		if shot.at > t or calm and i > 1 then break end
		before, now, index = now, shot, i
	end

	if not now then return end

	local film, low = screen.film, Low()
	local following = not calm and screen.shots[index + 1]
	local ends = calm and now.at + 9 or following and following.at or screen.ends or now.at + 3
	local covered = now.blend and math.min((t - now.at) / now.blend, 1) or 1

	if covered < 1 and before then Shot(before, now.at, t, fade, film) end
	Shot(now, ends, t, fade * covered, film)

	if screen.over and not calm then screen.over(t, fade, Place) end

	if not low then
		if film then
			-- Scratches
			for i = 1, 3 do
				local one = math.floor(t * 3) + i * 5.3
				surface.SetDrawColor(206, 194, 166, (4 + 22 * Random(one + math.floor(t * 18))) * fade)
				surface.DrawRect(Random(one) * w, 0, math.max(1, S(1 + Random(one + 0.3))), h)
			end

			surface.SetDrawColor(0, 0, 0, 50 * Random(math.floor(t * 18) + 0.7) * fade)
			surface.DrawRect(0, 0, w, h)
		end

		local lines = zb.BoardArt.Get("lines")

		if lines and not film then
			surface.SetMaterial(lines)
			surface.SetDrawColor(255, 255, 255, 58 * fade)
			surface.DrawTexturedRectUV(0, 0, w, h, 0, 0, w / 4, h / math.max(2, math.Round(h / 360)))
		end
	end

	-- Dark edges and dark behind the lettering
	start.Shade("up", 0, 0, w, S(180), 170 * fade)
	start.Shade("down", 0, h - S(220), w, S(220), 200 * fade)
	start.Shade("left", 0, 0, S(200), h, 150 * fade)
	start.Shade("right", w - S(200), 0, S(200), h, 150 * fade)

	local soft = zb.BoardArt.Get("start_shade")

	if soft then
		-- It reaches over the edges of the screen, so it looks like a dark side of the picture and not like a box.
		local x, y, wide, tall = start.Box(screen.text)
		local used = math.Clamp(block, tall * 0.35, tall)
		if screen.text.low then y = y + tall - used end
		tall = used

		local from, to = -wide * 0.7, x + wide * 1.6
		if screen.text.side == "right" then from, to = x - wide * 0.6, w + wide * 0.7 end
		local above, below = -tall * 0.7, y + tall * 1.6
		if screen.text.low then above, below = y - tall * 0.6, h + tall * 0.7 end

		surface.SetMaterial(soft)
		surface.SetDrawColor(0, 0, 0, 255 * fade)
		for _ = 1, low and 1 or 2 do surface.DrawTexturedRect(from, above, to - from, below - above) end

		-- The chat stands in the lower left corner.
		surface.SetDrawColor(0, 0, 0, 170 * fade)
		surface.DrawTexturedRect(-S(620), h - S(560), S(1560), S(860))
	end
end

-- Black that fades out. from: the dark side
function start.Shade(from, x, y, w, h, alpha)
	surface.SetMaterial(edges[from])
	surface.SetDrawColor(0, 0, 0, alpha)
	surface.DrawTexturedRect(x, y, w, h)
end

-- Light around a point. tall: height, if it is not as high as wide
function start.Glow(x, y, size, r, g, b, alpha, tall)
	tall = tall or size
	surface.SetMaterial(glow)
	surface.SetDrawColor(r, g, b, alpha)
	surface.DrawTexturedRect(x - size / 2, y - tall / 2, size, tall)
end
--//

--\\ Lettering
local ink, shadow = Color(0, 0, 0), Color(0, 0, 0)
local lines, amount = {}, 0
local broken = {}

-- Breaks a text into lines. All letters are equally wide, so the result only depends on the length.
local function Wrap(text, letter, wide)
	local key = letter .. " " .. wide .. " " .. text
	if broken[key] then return broken[key] end

	local result, line = {}, ""

	for paragraph in (text .. "\n"):gmatch("(.-)\n") do
		for word in paragraph:gmatch("%S+") do
			local longer = line == "" and word or line .. " " .. word

			if line ~= "" and board.Wide(longer, letter) > wide then
				result[#result + 1] = line
				line = word
			else
				line = longer
			end
		end

		if line ~= "" then result[#result + 1] = line end
		line = ""
	end

	broken[key] = result

	return result
end

-- Call Begin, then Line for every line and End. size: height of the letters on a 1920x1080 screen. gap: space above it
function start.Begin()
	amount = 0
end

function start.Line(text, size, color, gap)
	if not text or text == "" then return end

	amount = amount + 1
	lines[amount] = lines[amount] or {}

	local line = lines[amount]
	line.text, line.size, line.color, line.gap = text, size, color, gap or 0
end

-- Height of the block if everything is scaled by k
local function Measure(wide, k)
	local tall = 0

	for i = 1, amount do
		local line = lines[i]
		line.letter = math.max(5, math.Round(S(line.size) * 0.4 * k))

		-- A headline rather gets smaller than two lines long.
		if line.size > 48 then
			local long = board.Wide(line.text, line.letter)
			if long > wide then line.letter = math.max(math.floor(line.letter * wide / long), math.ceil(line.letter * 0.6)) end
		end

		line.rows = Wrap(line.text, line.letter, wide)
		tall = tall + #line.rows * board.Tall(line.letter) * 0.92 + S(line.gap) * k
	end

	return tall
end

-- t: seconds since the start of the round, every line jumps in a moment after the one above it.
function start.End(name, t, alpha)
	if alpha <= 0 or amount == 0 then return end

	local screen = Get(name)
	local onRight = screen.text.side == "right"
	local x, y, wide, space = start.Box(screen.text)
	local align = onRight and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT
	local k, tall = 1.08, 0

	repeat -- smaller until everything fits
		k = k - 0.08
		tall = Measure(wide, k)
	until tall <= space or k < 0.4

	block = tall
	if onRight then x = x + wide end
	if screen.text.low then y = y + space - tall end

	local first = screen.shots and screen.shots[1].at + 0.15 or 0.15
	local step = math.floor(t * 24)
	board.Still()

	for i = 1, amount do
		local line = lines[i]
		local age = t - first - (i - 1) * 0.09
		y = y + S(line.gap) * k

		if age > 0 then
			local color = line.color
			local coming = Low() and 0 or math.max(0, 1 - age / 0.22)
			local shift = coming * (Random(step + i * 2.1) - 0.5) * S(130)
			local one = alpha * (color.a or 255)

			if coming > 0 and Random(step + i) < 0.35 then one = one * 0.25 end

			for _, text in ipairs(line.rows) do
				local off = math.max(1, math.Round(line.letter * 0.1))
				shadow.a = one * 0.85
				ink.r, ink.g, ink.b, ink.a = color.r, color.g, color.b, one
				board.Write(text, line.letter, x + shift + off, y + off, shadow, align, nil, true)
				board.Write(text, line.letter, x + shift, y, ink, align, nil, coming <= 0)
				y = y + board.Tall(line.letter) * 0.92
			end
		else
			y = y + #line.rows * board.Tall(line.letter) * 0.92
		end
	end
end

-- What most modes show: their name, who the player is and what to do. color: colour of the second line
local bone, grey = Color(240, 238, 230), Color(206, 203, 192)

function start.Write(name, t, alpha, title, role, objective, color)
	local tape = zb.Boards[name]

	start.Begin()
	start.Line(title, 96, tape and tape.color or bone)
	start.Line(role, 62, color or bone, 8)
	start.Line(objective, 42, grey, 14)
	start.End(name, t, alpha)
end

-- For a mode that explains the rest itself: only the pictures and its name
function start.Briefing(name, t, alpha)
	local tape = zb.Boards[name]

	start.Paint(name, t, alpha)
	start.Begin()
	start.Line(zb.GetModeTitle(), 96, tape and tape.color or bone)
	start.End(name, t, alpha)
end

-- Colour of a team, the same as on the TAB screen
function start.TeamColor(name, team)
	local tape = zb.Boards[name]

	return tape and tape.teams and tape.teams[team + 1]
end

hook.Add("HG_LanguageChanged", "zb_start_screen", function() broken = {} end)
--//
