-- What happens at the start of a round, per theme. The keys are explained in cl_start.lua, the pictures come from
-- tools/make_start_art.py.
local screens = zb.StartScreens
local start = zb.StartScreen
local Random, Ramp = start.Random, start.Ramp

local function S(size)
	return zb.BoardUI.S(size)
end

-- Clouds of smoke that move over the whole screen. u, v: how fast. strength 0 to 1
local function Smoke(t, strength, u, v, size, r, g, b)
	local cloud = zb.BoardArt.Get("start_smoke")
	if not cloud or strength <= 0 then return end

	surface.SetMaterial(cloud)

	for layer = 1, 2 do
		local x, y, wide = t * u * layer, t * v * layer + layer * 0.4, size / layer
		surface.SetDrawColor(r, g, b, 255 * strength)
		surface.DrawTexturedRectUV(0, 0, ScrW(), ScrH(), x, y, x + wide, y + wide * ScrH() / ScrW())
	end
end

-- Glowing bits that fall or rise. from: when they start. up: how fast they rise, negative falls
local function Embers(t, from, amount, up, alpha)
	if hg.ConVars.potatopc:GetBool() then amount = math.floor(amount / 3) end

	for i = 1, amount do
		local age = t - from - Random(i) * 1.2
		local life = 1.2 + 2.2 * Random(i + 0.3)

		if age > 0 and age < life then
			local x = Random(i + 0.1) + math.sin(age * (1 + 2 * Random(i + 0.7)) + i) * 0.02 + (Random(i + 0.6) - 0.5) * 0.12 * age
			local y = Random(i + 0.2) * 1.1 - age * up * (0.5 + Random(i + 0.4))
			local light = math.sin(age / life * math.pi) * (0.55 + 0.45 * Random(i + math.floor(t * 20)))

			start.Glow(x * ScrW(), y * ScrH(), S(16 + 34 * Random(i + 0.5) ^ 3), 255, 92, 26, 255 * light * alpha)
		end
	end
end

-- Blood that hits the lens at a moment and slowly slides down. light: how bright it is, 0 to 1
local function Lens(t, from, x, y, size, alpha, light)
	local splash = zb.BoardArt.Get("start_splash")
	local age = t - from
	if not splash or age < 0 then return end

	local wide = S(size) * (0.8 + 0.2 * Ramp(age, 0, 0.08))
	surface.SetMaterial(splash)
	surface.SetDrawColor(96 * light, 6 * light, 4 * light, 255 * alpha * math.Clamp(age / 0.05, 0, 1))
	surface.DrawTexturedRect(x * ScrW() - wide / 2, y * ScrH() - wide / 2 + S(10) * age, wide, wide * (1 + 0.03 * age))
end

--\\ Fünye: the lamp on the bomb blinks faster and faster, then it goes off
local beeps = {0.55, 1.05, 1.45, 1.78, 2.05, 2.27, 2.45, 2.60, 2.72, 2.82, 2.90}
local BOOM = 3.05
local lampX, lampY = 0.482, 0.355 -- the lamp in "start_funye_1"
local nearX, nearY = 0.475, 0.549 -- and in "start_funye_2"

local function Lamp(t)
	if t >= beeps[#beeps] then return 1 end

	for i = #beeps, 1, -1 do
		if t >= beeps[i] then return 1 - Ramp(t - beeps[i], 0.05, 0.16) end
	end

	return 0
end

screens.funye = {
	text = {1130, 600, 700, 400, side = "right", low = true},
	shots = {
		{at = 0.2, picture = "start_funye_1", zoom = {1, 1.32}, focus = {0.49, 0.36}},
		{at = 1.7, picture = "start_funye_2", zoom = {1, 1.18}, focus = {0.47, 0.5}, tear = true, light = function(t) return 0.42 + 0.58 * Lamp(t) end},
		{at = BOOM, picture = "start_funye_3", shake = 1.4},
		{at = BOOM + 0.05, picture = "start_funye_4", shake = 1.6},
		{at = BOOM + 0.13, picture = "start_funye_5", shake = 1.7, zoom = {1, 1.06}},
		{at = BOOM + 0.21, picture = "start_fire_1", shake = 1.7, zoom = {1, 1.05}, blend = 0.05},
		{at = BOOM + 0.31, picture = "start_fire_2", shake = 1.5, zoom = {1, 1.04}, blend = 0.10},
		{at = BOOM + 0.43, picture = "start_fire_3", shake = 1.3, zoom = {1, 1.04}, blend = 0.12},
		{at = BOOM + 0.57, picture = "start_fire_4", shake = 1.1, zoom = {1, 1.04}, blend = 0.14},
		{at = BOOM + 0.73, picture = "start_fire_5", shake = 0.9, zoom = {1, 1.04}, blend = 0.16},
		{at = BOOM + 0.91, picture = "start_fire_6", shake = 0.7, zoom = {1, 1.04}, blend = 0.18},
		{at = BOOM + 1.08, picture = "start_fire_7", shake = 0.5, zoom = {1, 1.05}, blend = 0.18, light = function(t) return 1 - Ramp(t, BOOM + 1.12, BOOM + 1.32) end},
		{at = BOOM + 1.3, picture = "start_funye_6", zoom = {1.12, 1}, focus = {0.45, 0.5}, long = 3.5, light = function(t) return Ramp(t, BOOM + 1.32, BOOM + 2.1) * (0.86 + 0.14 * Random(math.floor(t * 14))) end},
	},
	sounds = {{BOOM, "ambient/explosions/explode_4.wav", 0.7}},
	over = function(t, alpha, place)
		if t < BOOM then
			local near = t >= 1.7
			local x, y = place(near and nearX or lampX, near and nearY or lampY)
			local lit = Lamp(t)

			start.Glow(x, y, S(near and 900 or 260), 255, 16, 8, 210 * lit * alpha)
			start.Glow(x, y, S(near and 260 or 60), 255, 70, 50, 255 * lit * alpha)
		else
			local flash = 1 - Ramp(t, BOOM, BOOM + 0.16)
			surface.SetDrawColor(255, 236, 214, 235 * flash * alpha)
			surface.DrawRect(0, 0, ScrW(), ScrH())

			Smoke(t, Ramp(t, BOOM + 0.7, BOOM + 1.3) * (1 - 0.75 * Ramp(t, BOOM + 1.3, BOOM + 2.6)) * alpha, 0.05, 0.09, 1.1, 3, 3, 3)
			Embers(t, BOOM + 0.6, 90, -0.16, alpha)
			Lens(t, BOOM + 0.10, 0.05, 0.26, 860, 0.9 * alpha, 1 - 0.8 * Ramp(t, BOOM + 0.5, BOOM + 1.1) + 0.45 * Ramp(t, BOOM + 1.4, BOOM + 2.2))
		end
	end,
}

for i, at in ipairs(beeps) do
	table.insert(screens.funye.sounds, i, {at, "buttons/blip1.wav", 0.35, 118})
end
--//

--\\ Cinayet: Standart: the lamp goes out again and again, every time there is somebody less in the room
local cuts = {0.2, 1.30, 2.00, 2.65, 3.25, 3.90}

-- The lamp fails before every cut and comes back after it.
local function Bulb(t)
	for i = #cuts, 1, -1 do
		if t >= cuts[i] then
			local on = i == 1 and Ramp(t, cuts[1], cuts[1] + 0.25) or t < cuts[i] + 0.05 and 1 or t < cuts[i] + 0.11 and 0.25 or 1
			local off = cuts[i + 1]

			if off and t > off - 0.13 then return 0 end
			if off and t > off - 0.27 then return Random(math.floor(t * 30)) > 0.4 and 0.8 or 0.15 end

			return on * (0.93 + 0.07 * Random(math.floor(t * 12)))
		end
	end

	return 0
end

screens.hmcd_standard = {
	text = {90, 96, 780, 560},
	ends = 6,
	shots = {},
	sounds = {},
}

for i, at in ipairs(cuts) do
	screens.hmcd_standard.shots[i] = {at = at, picture = "start_standard_" .. i, zoom = {0.98 + 0.03 * i, 1.01 + 0.03 * i}, focus = {0.68, 0.12}, light = Bulb}
	if i > 1 then
		table.insert(screens.hmcd_standard.sounds, {at - 0.27, "ambient/energy/spark" .. (i % 2 == 0 and 5 or 6) .. ".wav", 0.35})
		table.insert(screens.hmcd_standard.sounds, {at, "ambient/energy/zap9.wav", 0.12, 80})
	end
end
--//

--\\ Vahşi Batı: a duel, seen from behind the one who loses
local SHOT = 2.35

screens.hmcd_wildwest = {
	film = true,
	text = {1130, 96, 700, 700, side = "right"},
	ends = 6,
	shots = {
		{at = 0.2, picture = "start_wildwest_1", zoom = {1, 1.10}, focus = {0.49, 0.45}},
		{at = 1.7, picture = "start_wildwest_2", zoom = {1.10, 1.14}, focus = {0.49, 0.45}},
		{at = SHOT, picture = "start_wildwest_3", zoom = {1.14, 1.10}, focus = {0.49, 0.45}, shake = 0.7},
		{at = SHOT + 0.13, picture = "start_wildwest_4", zoom = {1.10, 1.08}, focus = {0.49, 0.45}, shake = 0.6},
		{at = SHOT + 0.40, picture = "start_wildwest_5", zoom = {1.08, 1.06}, focus = {0.49, 0.45}, blend = 0.08, shake = 0.3},
		{at = SHOT + 0.75, picture = "start_wildwest_6", zoom = {1.03, 1.06}, focus = {0.49, 0.45}, shake = 0.8},
		{at = SHOT + 1.55, picture = "start_wildwest_7", zoom = {1.03, 1.06}, focus = {0.49, 0.45}},
		{at = SHOT + 2.15, picture = "start_wildwest_8", zoom = {1, 1.06}, focus = {0.49, 0}},
	},
	sounds = {{SHOT, "weapons/357/357_fire2.wav", 0.6}, {SHOT + 0.75, "physics/body/body_medium_impact_soft5.wav", 0.6}},
	over = function(t, alpha)
		surface.SetDrawColor(255, 240, 214, 200 * (1 - Ramp(t, SHOT, SHOT + 0.10)) * (t >= SHOT and 1 or 0) * alpha)
		surface.DrawRect(0, 0, ScrW(), ScrH())
		Lens(t, SHOT + 0.06, 0.05, 0.30, 780, 0.9 * alpha, 0.8)
	end,
}
--//
