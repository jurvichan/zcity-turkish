-- Look of the radial menu (Q, weapon menu, walkie-talkie and the others): words around an open middle in dirty black, wiped blood
-- behind the chosen one. cl_hud.lua opens the menu and handles the mouse. The words stand in the direction that chooses them.
-- All sizes are pixels on a 1920x1080 screen until S() makes them fit.

hg.RadialMenu = hg.RadialMenu or {}
local radial = hg.RadialMenu

local blood = Color(128, 10, 8, 235)
local wordX, wordY = 330, 320 -- where the words begin, from the middle of the screen
local widest, highest = 470, 500 -- longest word, last line above and below the middle

-- 0 is the middle of the screen, further than 1 is beside the menu
function radial.Far(x, y)
	local S = hg.Tape.S

	return math.sqrt((x / S(wordX + widest)) ^ 2 + (y / S(486)) ^ 2)
end

--\\ Places of the words
-- Breaks a text into lines with about this many letters
local function Wrap(text, letters)
	local lines, line = {}, ""

	for word in utf8.force(text):gmatch("%S+") do
		if line ~= "" and utf8.len(line) + 1 + utf8.len(word) > letters then
			lines[#lines + 1] = line
			line = word
		else
			line = line == "" and word or line .. " " .. word
		end
	end

	lines[#lines + 1] = line

	return lines
end

local function Step(letter)
	return letter * 2.1
end

-- The first line of a text is its name, the others say what else it can do.
local function NewWord(option, num, count, letter)
	local angle = -math.rad(360 / count * (num - 0.5)) + math.pi
	local x, y = math.sin(angle), math.cos(angle)
	local name, hint = tostring(option[2] or ""):match("^([^\n]*)\n?(.*)$")
	local word = {num = num, hint = hint:gsub("\n", " ")}

	-- A single text, like what the player thinks in great pain, has the whole width.
	word.wide = hg.Tape.S(count == 1 and 1100 or widest)
	word.lines = Wrap(name, count == 1 and 44 or 24)
	word.tall = #word.lines * Step(letter)
	word.align = math.abs(x) < 0.01 and TEXT_ALIGN_CENTER or x > 0 and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT
	word.x, word.y = x * hg.Tape.S(wordX), y * hg.Tape.S(wordY)

	return word
end

-- Pushes the words of one side apart, away from the middle of the screen
local function Spread(side)
	local middle = 1
	for i, word in ipairs(side) do
		if math.abs(word.y) < math.abs(side[middle].y) then middle = i end
	end

	for i = middle + 1, #side do side[i].y = math.max(side[i].y, side[i - 1].y + (side[i - 1].tall + side[i].tall) / 2) end
	for i = middle - 1, 1, -1 do side[i].y = math.min(side[i].y, side[i + 1].y - (side[i + 1].tall + side[i].tall) / 2) end
end

local function Place(options, letter)
	local words, right, left, bottom = {letter = letter}, {}, {}, nil

	for num, option in ipairs(options) do
		local word = NewWord(option, num, #options, letter)
		words[num] = word

		if word.align == TEXT_ALIGN_CENTER then bottom = word
		elseif word.align == TEXT_ALIGN_LEFT then right[#right + 1] = word
		else table.insert(left, 1, word) end
	end

	Spread(right)
	Spread(left)

	for _, side in ipairs({right, left}) do
		local last = side[#side]
		if bottom and last then bottom.y = math.max(bottom.y, last.y + (last.tall + bottom.tall) / 2) end
	end

	for _, side in ipairs({right, left}) do
		if bottom then side[#side + 1] = bottom end

		for i, word in ipairs(side) do
			local above, below = side[i - 1], side[i + 1]
			-- Free space around the middle of the word, the chosen one grows into it.
			word.above = math.min(word.above or math.huge, above and word.y - above.y - above.tall / 2 or word.y + hg.Tape.S(highest + 30))
			word.below = math.min(word.below or math.huge, below and below.y - below.tall / 2 - word.y or hg.Tape.S(highest + 30) - word.y)
			words.reach = math.max(words.reach or 0, math.abs(word.y) + word.tall / 2)
		end
	end

	return words
end

-- The words keep their places until the menu changes.
local placed, placedKey
local parts = {}
local function GetWords(options)
	parts[1], parts[2] = ScrW(), ScrH()
	for num, option in ipairs(options) do parts[num + 2] = tostring(option[2] or "") end

	local key = table.concat(parts, "\1", 1, #options + 2)
	if key == placedKey then return placed end

	local letter = hg.Tape.Letter(48)
	repeat -- a full menu gets smaller letters
		placed = Place(options, letter)
		letter = letter - 1
	until (placed.reach or 0) <= hg.Tape.S(highest) or letter < 6

	placedKey = key

	return placed
end
--//

--\\ Drawing
local function Soft(value, from, to)
	local t = math.Clamp((value - from) / (to - from), 0, 1)

	return t * t * (3 - 2 * t)
end

local function Dark(middleX, middleY)
	local S, art = hg.Tape.S, zb and zb.BoardArt
	local wide, high = S(980), S(620)
	local hole = art and art.Get("hole")

	if not hole then
		draw.NoTexture()
		surface.SetDrawColor(0, 0, 0, 240)
		draw.CirclePart(middleX, middleY, high, 60, 1, 0)

		return
	end

	surface.SetMaterial(hole)
	surface.SetDrawColor(255, 255, 255)
	surface.DrawTexturedRect(middleX - wide, middleY - high, wide * 2, high * 2)

	local noise = art.Get("noise")
	if not noise or hg.ConVars.potatopc:GetBool() then return end

	-- The dirt jumps 24 times per second. The picture is 256x128. It is hardly visible and only lies where the screen is black
	-- already. The colour has to be dark itself: the game mixes in linear light, there a pale one is bright even with little alpha.
	local step = math.floor(RealTime() * 24) % 4096
	local moveX, moveY = math.sin(step * 127.1) * 43758.5453 % 1, math.sin(step * 311.7) * 43758.5453 % 1
	local tileX, tileY = S(98), S(48)
	local scale = 1 / math.max(1.5, S(24) / 10)

	surface.SetMaterial(noise)

	for y = -high, high - 1, tileY do
		for x = -wide, wide - 1, tileX do
			local far = math.sqrt(((x + tileX / 2) / wide) ^ 2 + ((y + tileY / 2) / high) ^ 2)
			local strength = Soft(far, 0.34, 0.5) * (1 - Soft(far, 0.56, 0.8))

			if strength > 0.05 then
				local u, v = moveX + x * scale / 256, moveY + y * scale / 128
				surface.SetDrawColor(18, 18, 16, 200 * strength)
				surface.DrawTexturedRectUV(middleX + x, middleY + y, tileX, tileY, u, v, u + tileX * scale / 256, v + tileY * scale / 128)
			end
		end
	end
end

-- x: where the word begins, y: its middle. It gets dry in the reading direction, on the left side the other way round.
local function Smear(wide, tall, x, y, align, color)
	local S = hg.Tape.S
	local over = S(50)
	local long = wide + S(130)
	local left = align == TEXT_ALIGN_LEFT and x - over or align == TEXT_ALIGN_RIGHT and x + over - long or x - long / 2
	local material = zb and zb.BoardArt and zb.BoardArt.Get("smear")

	surface.SetDrawColor(color)

	if material then
		surface.SetMaterial(material)
		surface.DrawTexturedRectRotated(left + long / 2, y, long, tall, align == TEXT_ALIGN_RIGHT and 180 or 0)
	else
		surface.DrawRect(left, y - tall / 3, long, tall / 1.5)
	end
end

local function Widest(lines, letter)
	local wide = 0
	for _, line in ipairs(lines) do wide = math.max(wide, hg.Tape.Wide(line, letter)) end

	return wide
end

-- y: middle of all lines
local function Lines(word, letter, x, y, color)
	local top = y - #word.lines * Step(letter) / 2 + (Step(letter) - hg.Tape.Tall(letter)) / 2

	for i, line in ipairs(word.lines) do
		hg.Tape.Write(line, letter, x, top + (i - 1) * Step(letter), color, word.align, word.wide)
	end
end

local function Chosen(word, base, x, y, color)
	local tape = hg.Tape
	local small = tape.Letter(32)
	local hint = word.hint ~= "" and Step(small) or 0
	local letter = tape.Letter(86)

	while letter > base do
		local half = #word.lines * Step(letter) / 2
		if Widest(word.lines, letter) <= word.wide and half <= word.above and half + hint <= word.below then break end
		letter = letter - 1
	end

	local tall = #word.lines * Step(letter)
	if word.lines[1] ~= "" then Smear(Widest(word.lines, letter), tall * 1.45, x, y, word.align, color) end

	Lines(word, letter, x, y, tape.white)
	if hint > 0 then tape.Write(word.hint, small, x, y + tall / 2, tape.grey, word.align, word.wide) end
end

-- An option with several values, for example the kinds of ammo. The first value is the one next to the middle of the screen.
-- Returns the upper and lower end.
local function Values(word, values, part, x, y, color)
	local tape = hg.Tape
	local S = tape.S
	local step = math.min(S(48), S(highest * 2 - 60) / #values)
	local letter = math.min(tape.Letter(48), math.floor(step / 2.1))
	local big = math.max(letter, math.min(tape.Letter(60), math.floor(step / 1.7)))
	local small = tape.Letter(32)
	local head = Step(small) * 1.2
	local tall = head + #values * step
	local top = math.Clamp(y - tall / 2, -S(highest), S(highest) - tall)
	local middle = ScrH() / 2

	tape.Write(table.concat(word.lines, " "), small, x, middle + top, tape.grey, word.align, S(widest))

	for i, value in ipairs(values) do
		local row = word.y < 0 and #values - i or i - 1
		local at = middle + top + head + (row + 0.5) * step
		local one = i == part and big or letter
		value = tostring(value)

		if i == part then Smear(tape.Wide(value, one, S(widest)), step * 1.35, x, at, word.align, color) end
		tape.Write(value, one, x, at - tape.Tall(one) / 2, i == part and tape.white or tape.bone, word.align, S(widest))
	end

	return top, top + tall
end

-- Dark colours of roles would disappear in front of a dark wall.
local function Readable(color)
	local light = color.r * 0.3 + color.g * 0.59 + color.b * 0.11

	local mix = light < 110 and (110 - light) / (255 - light) or 0

	return Color(Lerp(mix, color.r, 255), Lerp(mix, color.g, 255), Lerp(mix, color.b, 255))
end

-- options: like hg.radialOptions, {function, text, has values, values, icon, not used, colour of the smear}
-- chosen: number of the option the mouse points at, part: number of its value. open: 0 to 1 while the menu opens
function radial.Draw(options, chosen, part, open)
	local S = hg.Tape.S
	local middleX, middleY = ScrW() / 2, ScrH() / 2
	local words = GetWords(options)
	local out = 0.7 + 0.3 * open

	Dark(middleX, middleY)

	local option, word = options[chosen], words[chosen]
	local top, bottom = 0, 0

	if option then
		local x, y = middleX + word.x * out, word.y * out
		local color = IsColor(option[7]) and option[7] or blood

		if option[5] then -- picture of a weapon, in the middle
			surface.SetMaterial(option[5])
			surface.SetDrawColor(255, 255, 255)
			surface.DrawTexturedRect(middleX - S(200), middleY - S(100), S(400), S(200))
		end

		if option[3] and option[4] and #option[4] > 0 then
			top, bottom = Values(word, option[4], part, x, y, color)
		else
			Chosen(word, words.letter, x, middleY + y, color)
		end
	end

	for num, other in ipairs(words) do
		local y = other.y * out
		local covered = top < bottom and y + other.tall / 2 > top and y - other.tall / 2 < bottom
			and (other.align == word.align or other.align == TEXT_ALIGN_CENTER or word.align == TEXT_ALIGN_CENTER)

		if num ~= chosen and not covered then
			Lines(other, words.letter, middleX + other.x * out, middleY + y, hg.Tape.bone)
		end
	end
end

-- Name and role of the player in the upper left corner
function radial.DrawPlayer(ply, open)
	local tape = hg.Tape
	local x = tape.S(64) * open

	tape.Write(ply:GetPlayerName(), tape.Letter(72), x, tape.S(40), tape.white, TEXT_ALIGN_LEFT, tape.S(800))
	if ply.role then tape.Write(zb.RoleDisplayName(ply.role.name), tape.Letter(48), x, tape.S(108), Readable(ply.role.color or color_white), TEXT_ALIGN_LEFT, tape.S(800)) end
end
--//
