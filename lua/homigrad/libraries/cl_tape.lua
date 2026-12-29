-- Look of the HUD parts that open while playing (weapon selector, chat): camera lettering on dirty black that comes in from
-- the edge of the screen, like on the scoreboard.
-- The letters and the dirt belong to the gamemode (zb.BoardUI, zb.BoardArt). Other gamemodes get a normal font and clean black.

hg.Tape = hg.Tape or {}
local tape = hg.Tape

tape.white, tape.bone, tape.grey, tape.blood = Color(240, 238, 230), Color(206, 203, 192), Color(168, 165, 156), Color(206, 26, 20)

-- Pixels on a 1920x1080 screen
function tape.S(size)
	return math.Round(size * math.min(ScrW() / 1920, ScrH() / 1080))
end

local S = tape.S

--\\ Letters. Their size is the width of one letter in pixels, all are equally wide.
function tape.Letter(size)
	return math.max(5, math.Round(S(size) * 0.4))
end

function tape.Tall(letter)
	return letter * 2.5
end

-- A font of the game with letters of the same width
local fonts = {}
function tape.Font(letter)
	if not fonts[letter] then
		fonts[letter] = "HG_Tape_" .. letter
		surface.CreateFont(fonts[letter], {font = "Lucida Console", extended = true, size = math.Round(letter / 0.6), weight = 700, antialias = true})
	end

	return fonts[letter]
end

function tape.Wide(text, letter)
	if zb and zb.BoardUI then return zb.BoardUI.Wide(text, letter) end

	surface.SetFont(tape.Font(letter))

	return (surface.GetTextSize(text))
end

-- x, y: upper corner of the text or its middle (alignX). limit: longest width. plain: cheaper, for long texts
local shadow = Color(0, 0, 0)
function tape.Write(text, letter, x, y, color, alignX, limit, plain)
	local shift = math.max(1, math.Round(letter * 0.12))
	shadow.a = color.a * 0.8

	if zb and zb.BoardUI then
		zb.BoardUI.Still()
		zb.BoardUI.Write(text, letter, x + shift, y + shift, shadow, alignX, limit, true)
		zb.BoardUI.Write(text, letter, x, y, color, alignX, limit, plain)

		return
	end

	local font, middle = tape.Font(letter), y + tape.Tall(letter) / 2
	draw.SimpleText(text, font, x + shift, middle + shift, shadow, alignX, TEXT_ALIGN_CENTER)
	draw.SimpleText(text, font, x, middle, color, alignX, TEXT_ALIGN_CENTER)
end
--//

local gradientLeft, gradientRight = Material("vgui/gradient-l"), Material("vgui/gradient-r")

-- Black that comes in from the left or right edge of the screen.
-- shape(y) returns how far it reaches on this line and how black it is at the edge (0 to 1).
function tape.Dark(fromRight, top, bottom, shape)
	local w = ScrW()
	local low = hg.ConVars.potatopc:GetBool()
	local part = math.max(1, S(low and 6 or 3))
	local row = part * 4

	surface.SetMaterial(fromRight and gradientRight or gradientLeft)

	-- Every line is covered by four gradients, each a bit lower than the last one. So the dark has no steps, ends softer than
	-- with one and is dark enough for the text on a bright map (the game mixes in linear light, that takes more black).
	for y = top - row + part, bottom - 1, part do
		local reach, black = shape(y + row / 2)

		if reach >= 1 and black > 0 then
			surface.SetDrawColor(0, 0, 0, 255 * (1 - math.sqrt(1 - black)))
			surface.DrawTexturedRect(fromRight and w - reach or 0, y, reach, row)
		end
	end

	local noise = zb and zb.BoardArt and zb.BoardArt.Get("noise")
	if not noise or low then return end

	-- The dirt jumps 24 times per second. The picture is 256x128. It is hardly visible and only lies where the screen is black
	-- already. The colour has to be dark itself, in linear light a pale one is bright even with little alpha.
	local step = math.floor(RealTime() * 24) % 4096
	local moveX, moveY = math.sin(step * 127.1) * 43758.5453 % 1, math.sin(step * 311.7) * 43758.5453 % 1
	local wide, tall = S(96), S(48)
	local scale = 1 / math.max(1.5, S(24) / 10)

	surface.SetMaterial(noise)

	for y = top, bottom - 1, tall do
		local reach, black = shape(y + tall / 2)

		for far = 0, reach - wide / 2, wide do
			local one = (1 - math.sqrt(1 - black)) * (1 - (far + wide / 2) / reach)
			local strength = 1 - 3 * (1 - one) ^ 2 -- 0 where the scene is still visible
			if strength <= 0 then break end

			local x = fromRight and w - far - wide or far
			local u, v = moveX + x * scale / 256, moveY + y * scale / 128

			surface.SetDrawColor(18, 18, 16, 200 * strength)
			surface.DrawTexturedRectUV(x, y, wide, tall, u, v, u + wide * scale / 256, v + tall * scale / 128)
		end
	end
end
