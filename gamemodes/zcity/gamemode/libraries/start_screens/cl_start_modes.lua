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

-- White (or another colour) over everything that is gone after a moment
local function Flash(t, at, long, strength, alpha, r, g, b)
	if t < at or t >= at + long then return end

	surface.SetDrawColor(r or 255, g or 238, b or 214, 255 * strength * (1 - Ramp(t, at, at + long)) * alpha)
	surface.DrawRect(0, 0, ScrW(), ScrH())
end

-- Light of a gun that fires without a break, it jumps between nearly nothing and full
local function Burst(t)
	return Random(math.floor(t * 15)) > 0.42 and 1 or 0.10
end

-- Light that comes and goes. from: starts to come, up: is there, out: starts to go, down: is gone
local function Between(t, from, up, out, down)
	return Ramp(t, from, up) * (1 - Ramp(t, out, down))
end

-- The same sound again and again
local function Repeat(sounds, from, to, step, path, volume, pitch)
	for at = from, to, step do
		sounds[#sounds + 1] = {at, path, volume, pitch}
	end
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

--\\ Cinayet: OHAL: somebody runs through the searchlight, the soldiers shoot, then one of them comes to look
screens.hmcd_soe = {
	text = {90, 96, 780, 560},
	ends = 6,
	shots = {
		{at = 0.2, picture = "start_soe_1", zoom = {1, 1.04}, focus = {0.7, 0.4}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = 0.95, picture = "start_soe_2", zoom = {1.04, 1.08}, focus = {0.7, 0.4}},
		{at = 1.45, picture = "start_soe_3", zoom = {1.08, 1.12}, focus = {0.7, 0.4}, shake = 0.8, light = function(t) return 0.45 + 0.55 * Burst(t) end},
		{at = 2.05, picture = "start_soe_4", zoom = {1.12, 1.14}, focus = {0.7, 0.5}, light = function(t) return 1 - Ramp(t, 2.6, 2.85) end},
		{at = 3.0, picture = "start_soe_5", zoom = {1, 1.16}, focus = {0.8, 0.12}, light = function(t) return Ramp(t, 3.0, 3.5) end},
	},
	sounds = {{0.25, "ambient/alarms/klaxon1.wav", 0.25, 80}, {2.15, "physics/body/body_medium_impact_soft5.wav", 0.6}, {3.0, "npc/combine_soldier/gear2.wav", 0.5}, {3.4, "npc/combine_soldier/gear5.wav", 0.6}},
	over = function(t, alpha)
		Lens(t, 1.75, 0.93, 0.80, 700, 0.85 * alpha, 0.7 * (1 - Between(t, 2.6, 2.85, 3.0, 3.5)))
	end,
}

Repeat(screens.hmcd_soe.sounds, 1.45, 2.0, 0.11, "weapons/smg1/smg1_fire1.wav", 0.35, 88)
--//

--\\ Cinayet: İntihar Bombacısı: the thumb goes down, afterwards only the hand still moves
local PRESS = 1.65

screens.hmcd_suicidelunatic = {
	text = {90, 96, 780, 560},
	ends = 6,
	shots = {
		{at = 0.2, picture = "start_suicidelunatic_1", zoom = {1, 1.16}, focus = {0.76, 0.62}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = 1.35, picture = "start_suicidelunatic_2", zoom = {1.16, 1.20}, focus = {0.76, 0.62}},
		{at = PRESS, picture = "start_suicidelunatic_3", zoom = {1.10, 1.06}, focus = {0.6, 0.7}, long = 1.6, shake = 2, light = function(t) return 0.55 + 0.45 * Ramp(t, PRESS + 0.6, PRESS + 1.3) end},
		{at = 3.15, picture = "start_suicidelunatic_4", zoom = {1.06, 1.06}, focus = {0.6, 0.7}},
		{at = 3.32, picture = "start_suicidelunatic_5", zoom = {1.06, 1.08}, focus = {0.6, 0.7}},
		{at = 3.85, picture = "start_suicidelunatic_4", zoom = {1.08, 1.08}, focus = {0.6, 0.7}},
		{at = 3.98, picture = "start_suicidelunatic_3", zoom = {1.08, 1.12}, focus = {0.6, 0.7}},
	},
	sounds = {{1.35, "buttons/button16.wav", 0.5, 90}, {PRESS, "ambient/explosions/explode_3.wav", 0.75}, {PRESS + 0.5, "physics/flesh/flesh_bloody_break.wav", 0.4, 80}},
	over = function(t, alpha)
		if t < PRESS then return end

		Flash(t, PRESS, 1, 1, alpha)
		Smoke(t, 0.8 * (1 - Ramp(t, PRESS + 0.5, PRESS + 1.6)) * alpha + 0.12 * alpha, 0.04, 0.06, 1.1, 8, 8, 8)
		Embers(t, PRESS + 0.3, 70, -0.14, alpha)
		Lens(t, PRESS + 0.05, 0.94, 0.20, 820, 0.9 * alpha, 0.8 - 0.4 * Ramp(t, PRESS + 0.6, PRESS + 1.4))
	end,
}
--//

--\\ Cinayet: Silahsız Bölge: beaten in the cage, seen by the one who loses
screens.hmcd_gunfreezone = {
	text = {1130, 96, 700, 700, side = "right"},
	ends = 4.8,
	shots = {
		{at = 0.2, picture = "start_gunfreezone_1", zoom = {1, 1.05}, focus = {0.35, 0.4}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = 0.95, picture = "start_gunfreezone_2", zoom = {1.05, 1.08}, focus = {0.35, 0.4}},
		{at = 1.25, picture = "start_gunfreezone_3", zoom = {1.05, 1.35}, focus = {0.4, 0.4}, long = 0.2, shake = 1.6, light = function(t) return 1 - Ramp(t, 1.38, 1.5) end},
		{at = 1.7, picture = "start_gunfreezone_1", zoom = {1.12, 1.10}, focus = {0.3, 0.35}, shake = 0.8, light = function(t) return 0.8 * Ramp(t, 1.7, 1.95) end},
		{at = 2.2, picture = "start_gunfreezone_2", zoom = {1.10, 1.14}, focus = {0.35, 0.4}},
		{at = 2.45, picture = "start_gunfreezone_3", zoom = {1.10, 1.5}, focus = {0.4, 0.4}, long = 0.2, shake = 2, light = function(t) return 1 - Ramp(t, 2.57, 2.67) end},
		{at = 3.05, picture = "start_gunfreezone_4", zoom = {1.10, 1.04}, focus = {0.4, 0.2}, light = function(t) return Ramp(t, 3.05, 3.5) * (0.88 + 0.12 * math.sin(t * 5)) end},
		{at = 4.0, picture = "start_gunfreezone_5", zoom = {1.04, 1.10}, focus = {0.45, 0.5}, long = 0.35},
		{at = 4.3, picture = "start_gunfreezone_5", zoom = {1.10, 2.2}, focus = {0.45, 0.62}, long = 0.16, light = function(t) return 1 - Ramp(t, 4.39, 4.45) end},
	},
	sounds = {
		{1.12, "weapons/iceaxe/iceaxe_swing1.wav", 0.4}, {1.33, "physics/body/body_medium_impact_hard3.wav", 0.8},
		{2.32, "weapons/iceaxe/iceaxe_swing1.wav", 0.4, 90}, {2.55, "physics/body/body_medium_impact_hard5.wav", 0.9}, {2.85, "physics/body/body_medium_impact_soft5.wav", 0.7, 85},
		{4.41, "physics/flesh/flesh_squishy_impact_hard1.wav", 0.9, 85},
	},
	over = function(t, alpha)
		for _, at in ipairs({1.33, 2.55, 4.41}) do
			Flash(t, at, 0.35, 0.55, alpha, 120, 6, 4)
		end

		Lens(t, 1.36, 0.10, 0.76, 620, 0.85 * alpha, t < 4.41 and 0.75 or 0)
		Lens(t, 2.57, 0.30, 0.16, 900, 0.85 * alpha, t < 4.41 and 0.75 or 0)
	end,
}
--//

--\\ Cinayet: Super Mario: run, jump, and down on somebody's head, three times
local stomps = {1.30, 1.92, 2.54}

screens.hmcd_supermario = {
	text = {1130, 96, 700, 700, side = "right"},
	ends = 6,
	shots = {
		{at = 0.2, picture = "start_supermario_1", zoom = {1, 1.02}, focus = {0.35, 0.6}, light = function(t) return Ramp(t, 0.2, 0.45) end},
		{at = 0.7, picture = "start_supermario_2", zoom = {1.02, 1.03}, focus = {0.35, 0.6}},
		{at = 0.92, picture = "start_supermario_3", zoom = {1.03, 1.04}, focus = {0.35, 0.6}},
		{at = 1.12, picture = "start_supermario_4", zoom = {1.04, 1.04}, focus = {0.35, 0.6}},
	},
	sounds = {{0.7, "weapons/iceaxe/iceaxe_swing1.wav", 0.4, 80}},
	over = function(t, alpha)
		for i, at in ipairs(stomps) do
			Flash(t, at, 0.12, 0.35, alpha, 170, 10, 6)
			Lens(t, at + 0.03, 0.05 + 0.02 * i, 0.98 - 0.30 * i, 300 + 60 * i, 0.85 * alpha, 0.75)
		end
	end,
}

for i, at in ipairs(stomps) do
	local shots, sounds = screens.hmcd_supermario.shots, screens.hmcd_supermario.sounds
	local size = 1.02 + 0.05 * i
	shots[#shots + 1] = {at = at, picture = "start_supermario_6", zoom = {size, i == 3 and 1.34 or size}, focus = {0.40, 0.62}, shake = 0.8 + 0.3 * i}
	if stomps[i + 1] then shots[#shots + 1] = {at = at + 0.24, picture = "start_supermario_5", zoom = {size, size}, focus = {0.40, 0.62}} end
	sounds[#sounds + 1] = {at, "physics/flesh/flesh_squishy_impact_hard" .. i .. ".wav", 0.8}
	sounds[#sounds + 1] = {at, "physics/body/body_medium_break3.wav", 0.4 + 0.1 * i}
end
--//

-- "fear" sends these names for the two types it hides behind.
screens.hmcd_standard2, screens.hmcd_soe2 = screens.hmcd_standard, screens.hmcd_soe

--\\ Takımlı Ölüm Maçı: the light goes out, only the guns light the room, then it comes back
local fights = {{1.75, 2.35}, {2.75, 3.3}, {3.6, 4.25}}

screens.tdm = {
	text = {90, 96, 780, 420},
	ends = 6.8,
	shots = {
		{at = 0.2, picture = "start_tdm_1", zoom = {1, 1.05}, light = function(t)
			if t > 1.25 then return 0 end
			if t > 1.0 then return Random(math.floor(t * 30)) > 0.5 and 0.8 or 0.1 end

			return Ramp(t, 0.2, 0.6)
		end},
	},
	sounds = {{1.0, "ambient/energy/spark5.wav", 0.35}, {1.25, "ambient/energy/zap9.wav", 0.15, 70}, {4.7, "ambient/energy/zap9.wav", 0.12, 80}},
	over = function(t, alpha)
		Smoke(t, 0.10 * Ramp(t, 1.8, 4) * alpha, 0.03, 0.02, 1.2, 60, 58, 54)
		Lens(t, 4.1, 0.95, 0.80, 640, 0.85 * alpha, 0.3 + 0.5 * Ramp(t, 4.8, 5.2))
	end,
}

for i, fight in ipairs(fights) do
	screens.tdm.shots[i + 1] = {at = fight[1], picture = "start_tdm_" .. i + 1, zoom = {1.03 + 0.03 * i, 1.06 + 0.03 * i}, shake = 0.9, light = function(t) return t < fight[2] and Burst(t) or 0 end}
	Repeat(screens.tdm.sounds, fight[1], fight[2], i == 2 and 0.17 or 0.10, i == 2 and "weapons/pistol/pistol_fire2.wav" or "weapons/smg1/smg1_fire1.wav", 0.4, 90 + 4 * i)
end

table.insert(screens.tdm.sounds, {3.35, "physics/body/body_medium_impact_soft5.wav", 0.5})
table.insert(screens.tdm.sounds, {4.4, "physics/body/body_medium_impact_soft6.wav", 0.5})
table.insert(screens.tdm.shots, {at = 4.7, picture = "start_tdm_5", zoom = {1.16, 1.04}, light = function(t)
	if t < 5.05 then return Random(math.floor(t * 26)) > 0.55 and 0.9 or 0.1 end

	return 0.9 + 0.1 * Random(math.floor(t * 12))
end})
--//

--\\ Counter-Strike: the lamp of the bomb in the dark, then the door comes in
local ticks = {0.45, 1.05, 1.55, 1.95, 2.25}
local DOOR = 2.45

local function Tick(t)
	for i = #ticks, 1, -1 do
		if t >= ticks[i] then return 1 - Ramp(t - ticks[i], 0.08, 0.34) end
	end

	return 0
end

screens.cstrike = {
	text = {1130, 96, 700, 420, side = "right"},
	ends = 6.8,
	shots = {
		{at = 0.2, picture = "start_cstrike_1", zoom = {1.05, 1.16}, focus = {0.22, 0.45}, light = function(t) return Ramp(t, 0.2, 0.4) * (0.30 + 0.70 * Tick(t)) end},
		{at = DOOR, picture = "start_cstrike_2", zoom = {1.10, 1.05}, focus = {0.55, 0.3}, shake = 1.8},
		{at = DOOR + 0.6, picture = "start_cstrike_3", zoom = {1.04, 1.08}, shake = 1, light = function(t)
			if t > 4.35 then return 0 end

			return Ramp(t, DOOR + 0.6, DOOR + 1.1) * (0.35 + 0.65 * Burst(t))
		end},
		{at = 4.7, picture = "start_cstrike_4", zoom = {1.10, 1.02}, focus = {0.4, 0.8}, light = function(t) return 0.55 * Ramp(t, 4.7, 5.3) + 0.45 * Tick(2.25 + (t - 4.9) % 0.9) end},
	},
	sounds = {
		{DOOR, "ambient/explosions/explode_4.wav", 0.5, 115}, {DOOR + 0.05, "physics/wood/wood_crate_break2.wav", 0.6, 80}, {DOOR + 0.5, "ambient/explosions/explode_3.wav", 0.35, 150},
		{4.45, "physics/body/body_medium_impact_soft5.wav", 0.5}, {4.9, "buttons/blip1.wav", 0.35, 96}, {5.8, "buttons/blip1.wav", 0.3, 96},
	},
	over = function(t, alpha)
		if t < DOOR then return end

		Flash(t, DOOR, 0.15, 0.6, alpha)
		if t >= DOOR + 0.5 then Flash(t, DOOR + 0.5, 1.1, 1, alpha, 255, 255, 250) end
		Smoke(t, (0.35 * Ramp(t, DOOR, DOOR + 0.3) * (1 - Ramp(t, 4, 5)) + 0.08) * alpha, 0.05, 0.02, 1.2, 44, 43, 40)
		Lens(t, 3.7, 0.95, 0.80, 640, 0.85 * alpha, 0.75 - 0.45 * Ramp(t, 4.3, 4.35))
	end,
}

for _, at in ipairs(ticks) do
	table.insert(screens.cstrike.sounds, {at, "buttons/blip1.wav", 0.4, 100})
end

Repeat(screens.cstrike.sounds, DOOR + 0.75, 4.3, 0.09, "weapons/smg1/smg1_fire1.wav", 0.35, 95)
--//

--\\ İsyan: the bottle flies and bursts on the shields
local BOTTLE = 1.95

screens.riot = {
	text = {90, 96, 780, 420},
	ends = 6.5,
	shots = {
		{at = 0.2, picture = "start_riot_1", zoom = {1, 1.05}, light = function(t) return Ramp(t, 0.2, 0.5) * (0.88 + 0.12 * Random(math.floor(t * 14))) end},
		{at = 1.5, picture = "start_riot_2", zoom = {1.05, 1.08}, focus = {0.5, 0.3}},
		{at = BOTTLE, picture = "start_riot_3", zoom = {1.06, 1.12}, shake = 1.3, light = function(t) return 0.86 + 0.14 * Random(math.floor(t * 18)) end},
		{at = 3.7, picture = "start_riot_4", zoom = {1.02, 1.12}, blend = 0.25, light = function(t) return 0.80 + 0.20 * Random(math.floor(t * 18)) end},
	},
	sounds = {
		{1.45, "weapons/iceaxe/iceaxe_swing1.wav", 0.5, 75}, {BOTTLE, "physics/glass/glass_bottle_break1.wav", 0.8}, {BOTTLE + 0.04, "ambient/fire/gascan_ignite1.wav", 0.7},
		{2.5, "ambient/fire/ignite.wav", 0.4}, {3.7, "ambient/fire/ignite.wav", 0.5, 85},
	},
	over = function(t, alpha)
		if t < BOTTLE then return end

		Flash(t, BOTTLE, 0.35, 0.8, alpha, 255, 176, 96)
		Smoke(t, (0.10 + 0.22 * Ramp(t, BOTTLE, 4)) * alpha, 0.03, 0.10, 1.1, 4, 4, 4)
		Embers(t, BOTTLE, 80, 0.20, alpha)
	end,
}
--//

--\\ Çete Savaşı: a car comes round the corner, when it is gone nobody stands
screens.gwars = {
	text = {90, 96, 780, 420},
	ends = 6.6,
	shots = {
		{at = 0.2, picture = "start_gwars_1", zoom = {1, 1.04}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = 1.7, picture = "start_gwars_2", zoom = {1.04, 1.06}, shake = 0.8, light = function(t) return 0.4 + 0.6 * Burst(t) end},
		{at = 2.45, picture = "start_gwars_3", zoom = {1.06, 1.08}, shake = 0.8, light = function(t) return t > 3.2 and 0 or 0.4 + 0.6 * Burst(t) end},
		{at = 3.55, picture = "start_gwars_4", zoom = {1.10, 1.02}, focus = {0.5, 0.7}, light = function(t) return Ramp(t, 3.55, 4.1) end},
	},
	sounds = {
		{0.75, "vehicles/v8/skid_normalfriction.wav", 0.35}, {3.3, "vehicles/v8/skid_highfriction.wav", 0.3, 90},
		{2.6, "physics/glass/glass_sheet_break1.wav", 0.5}, {2.8, "physics/body/body_medium_impact_soft5.wav", 0.6}, {3.3, "physics/body/body_medium_impact_soft6.wav", 0.6},
	},
	over = function(t, alpha)
		-- The headlights swing over the street before the car is there.
		local turn = Between(t, 0.9, 1.5, 1.6, 1.75)
		start.Glow((Ramp(t, 0.7, 1.7) * 0.7 - 0.2) * ScrW(), ScrH() * 0.5, S(1500), 255, 244, 214, 60 * turn * alpha)
		Smoke(t, 0.12 * Ramp(t, 2, 3.6) * alpha, 0.04, 0.03, 1.2, 50, 49, 46)
		Lens(t, 2.75, 0.95, 0.80, 660, 0.85 * alpha, 0.75 * (1 - Between(t, 3.15, 3.2, 3.55, 4.1)))
	end,
}

Repeat(screens.gwars.sounds, 1.7, 3.15, 0.10, "weapons/smg1/smg1_fire1.wav", 0.4, 84)
--//

--\\ Half-Life 2: the crowbar and the bullet arrive at the same time, then something bigger comes
local HIT = 2.35

screens.hl2dm = {
	text = {1060, 640, 770, 360, side = "right", low = true},
	ends = 6.6,
	shots = {
		{at = 0.2, picture = "start_hl2dm_1", zoom = {1, 1.06}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = 1.35, picture = "start_hl2dm_2", zoom = {1.06, 1.08}},
		{at = 1.95, picture = "start_hl2dm_3", zoom = {1.08, 1.12}},
		{at = HIT, picture = "start_hl2dm_4", zoom = {1.10, 1.16}, shake = 1.4, light = function(t) return 1 - Ramp(t, 3.2, 3.45) end},
		{at = 3.75, picture = "start_hl2dm_5", zoom = {1, 1.08}, focus = {0.6, 0.2}, light = function(t) return Ramp(t, 3.75, 4.4) end},
	},
	sounds = {
		{1.95, "weapons/iceaxe/iceaxe_swing1.wav", 0.5}, {HIT, "weapons/shotgun/shotgun_fire6.wav", 0.6}, {HIT, "weapons/crowbar/crowbar_impact1.wav", 0.6}, {HIT + 0.05, "physics/flesh/flesh_squishy_impact_hard2.wav", 0.7},
		{3.4, "physics/body/body_medium_impact_soft5.wav", 0.6}, {4.4, "npc/strider/strider_step1.wav", 0.7}, {5.5, "npc/strider/strider_step3.wav", 0.9},
	},
	over = function(t, alpha)
		Flash(t, HIT, 0.12, 0.8, alpha)
		Embers(t, 3.75, 40, 0.10, alpha)
	end,
}

-- The ground shakes when it walks.
for i, at in ipairs({4.4, 5.5}) do
	screens.hl2dm.shots[5 + i] = {at = at, picture = "start_hl2dm_5", zoom = {1.03 + 0.03 * i, 1.06 + 0.03 * i}, focus = {0.6, 0.2}, shake = 0.35 + 0.15 * i}
end
--//

--\\ Kriz Müdahalesi: a shadow behind the glass, a shot, then the door
local SHADOW, BREACH = 2.0, 3.45

screens.criresp = {
	text = {1130, 96, 700, 560, side = "right"},
	ends = 8.5,
	shots = {
		{at = 0.2, picture = "start_criresp_1", zoom = {1, 1.05}, focus = {0.4, 0.4}, light = function(t) return Ramp(t, 0.2, 0.6) end},
		{at = 1.25, picture = "start_criresp_2", zoom = {1.05, 1.08}, focus = {0.4, 0.4}},
		{at = SHADOW, picture = "start_criresp_3", zoom = {1.08, 1.10}, focus = {0.4, 0.4}, shake = 0.5, light = function(t) return 1 - Ramp(t, 2.95, 3.15) end},
		{at = BREACH, picture = "start_criresp_4", zoom = {1.10, 1.06}, focus = {0.4, 0.4}, shake = 1.8},
		{at = BREACH + 0.95, picture = "start_criresp_5", zoom = {1.02, 1.12}, focus = {0.4, 0.4}, light = function(t) return 0.4 + 0.6 * Ramp(t, BREACH + 0.95, BREACH + 1.6) end},
	},
	sounds = {
		{SHADOW, "weapons/357/357_fire2.wav", 0.45, 85}, {SHADOW + 0.45, "physics/body/body_medium_impact_soft5.wav", 0.5}, {3.05, "npc/metropolice/gear1.wav", 0.6},
		{BREACH, "ambient/explosions/explode_4.wav", 0.55, 110}, {BREACH + 0.03, "physics/wood/wood_crate_break2.wav", 0.7, 85}, {BREACH + 0.95, "npc/metropolice/gear4.wav", 0.5},
	},
	over = function(t, alpha)
		Flash(t, SHADOW, 0.10, 0.5, alpha)
		if t < BREACH then return end

		Flash(t, BREACH, 0.7, 1, alpha)
		Smoke(t, (0.45 * (1 - Ramp(t, BREACH + 0.6, BREACH + 2)) + 0.10) * alpha, 0.05, 0.03, 1.2, 40, 39, 37)
		Lens(t, BREACH + 0.1, 0.05, 0.80, 680, 0.85 * alpha, 0.7)
	end,
}

Repeat(screens.criresp.sounds, BREACH + 0.25, BREACH + 0.8, 0.10, "weapons/smg1/smg1_fire1.wav", 0.35, 100)
--//

--\\ Silahlı Saldırgan: somebody stands in the door who was not there before, then only the gun lights the corridor. In the end the
-- light of the police cars comes through the door
local FOUND, FIRE = 2.0, 3.3
local muzzleX, muzzleY = 0.494, 0.417 -- the gun in "start_saldirgan_3"
local doorX, doorY = 0.44, 0.50 -- the door in "start_saldirgan_4"

screens.saldirgan = {
	text = {90, 96, 640, 520},
	ends = 8,
	shots = {
		{at = 0.2, picture = "start_saldirgan_1", zoom = {1, 1.06}, focus = {0.49, 0.45}, light = function(t) return Ramp(t, 0.2, 0.7) * (1 - Ramp(t, 1.7, 1.78)) end},
		{at = FOUND, picture = "start_saldirgan_2", zoom = {1.06, 1.12}, focus = {0.49, 0.45}, light = function(t) return t < FOUND + 0.1 and 0.3 or t < FOUND + 0.16 and 0 or 1 - Ramp(t, FIRE - 0.12, FIRE - 0.06) end},
		{at = FIRE, picture = "start_saldirgan_3", zoom = {1.12, 1.15}, focus = {0.49, 0.45}, shake = 0.9, light = function(t) return t > FIRE + 0.95 and 0 or 0.12 + 0.88 * Burst(t) end},
		{at = FIRE + 1.5, picture = "start_saldirgan_4", zoom = {1, 1.10}, focus = {0.5, 0.45}, light = function(t) return Ramp(t, FIRE + 1.5, FIRE + 2.3) end},
	},
	sounds = {
		{1.72, "ambient/energy/spark5.wav", 0.35}, {FOUND, "npc/metropolice/gear1.wav", 0.5, 85}, {FIRE + 0.25, "vo/npc/female01/help01.wav", 0.35}, {FIRE + 0.8, "physics/body/body_medium_impact_soft5.wav", 0.6},
		{FIRE + 1.9, "npc/metropolice/gear4.wav", 0.4, 85}, {FIRE + 2.6, "npc/metropolice/gear1.wav", 0.4, 85},
	},
	over = function(t, alpha, place)
		if t >= FIRE and t < FIRE + 0.95 then
			local x, y = place(muzzleX, muzzleY)
			local fire = Burst(t)

			start.Glow(x, y, S(620), 255, 150, 60, 170 * fire * alpha)
			start.Glow(x, y, S(170), 255, 226, 180, 255 * fire * alpha)
		elseif t >= FIRE + 1.5 then
			local x, y = place(doorX, doorY)
			local come = Ramp(t, FIRE + 2.2, FIRE + 3.4) * alpha
			local red = hg.ConVars.potatopc:GetBool() and 0.5 or 0.5 + 0.5 * math.sin(t * 9)

			start.Glow(x, y, S(1500), 255, 30, 24, 120 * red * come)
			start.Glow(x, y, S(1500), 50, 90, 255, 150 * (1 - red) * come)
			Smoke(t, 0.10 * alpha, 0.03, 0.02, 1.3, 50, 50, 48)
			Lens(t, FIRE + 0.75, 0.94, 0.80, 700, 0.8 * alpha, 0.45 * Ramp(t, FIRE + 1.5, FIRE + 2.3))
		end
	end,
}

Repeat(screens.saldirgan.sounds, FIRE, FIRE + 0.9, 0.11, "weapons/smg1/smg1_fire1.wav", 0.4, 82)
--//

--\\ Ölüm Maçı: seen from above, everybody shoots until one is left
screens.dm = {
	text = {1130, 96, 700, 420, side = "right"},
	ends = 6.8,
	shots = {
		{at = 0.2, picture = "start_dm_1", zoom = {1, 1.05}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = 1.25, picture = "start_dm_2", zoom = {1.05, 1.08}, shake = 0.7, light = function(t) return 0.5 + 0.5 * Burst(t) end},
		{at = 2.05, picture = "start_dm_3", zoom = {1.08, 1.11}, shake = 0.7, light = function(t) return 0.5 + 0.5 * Burst(t) end},
		{at = 2.85, picture = "start_dm_4", zoom = {1.11, 1.13}, shake = 0.7, light = function(t) return t > 3.45 and 0 or 0.5 + 0.5 * Burst(t) end},
		{at = 3.85, picture = "start_dm_5", zoom = {1, 1.30}, focus = {0.45, 0.45}, light = function(t) return Ramp(t, 3.85, 4.4) end},
	},
	sounds = {{3.5, "physics/body/body_medium_impact_soft5.wav", 0.6}, {4.9, "weapons/shotgun/shotgun_cock.wav", 0.5}},
	over = function(t, alpha)
		Smoke(t, 0.14 * Ramp(t, 1.5, 3.4) * alpha, 0.02, 0.02, 1.3, 50, 49, 46)
		Lens(t, 2.95, 0.06, 0.24, 720, 0.85 * alpha, 0.75 * (1 - Between(t, 3.4, 3.45, 3.85, 4.4)))
	end,
}

Repeat(screens.dm.sounds, 1.25, 3.4, 0.12, "weapons/smg1/smg1_fire1.wav", 0.35, 92)
Repeat(screens.dm.sounds, 1.4, 3.4, 0.41, "weapons/pistol/pistol_fire2.wav", 0.45, 96)
--//

--\\ Superfighters: the punch lands, time stands still while the camera goes round, then it goes on
local PUNCH = 1.15

screens.superfighters = {
	text = {90, 96, 640, 420},
	ends = 6.5,
	shots = {
		{at = 0.2, picture = "start_superfighters_1", zoom = {1, 1.04}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = PUNCH, picture = "start_superfighters_2", zoom = {1.04, 1.06}, shake = 1.2},
	},
	sounds = {
		{0.95, "weapons/iceaxe/iceaxe_swing1.wav", 0.5, 80}, {PUNCH, "physics/body/body_medium_impact_hard3.wav", 0.9, 80}, {PUNCH + 0.1, "ambient/materials/metal_stress2.wav", 0.25, 60},
		{4.3, "physics/wood/wood_crate_break2.wav", 0.8}, {4.32, "physics/glass/glass_sheet_break2.wav", 0.7}, {4.35, "physics/body/body_medium_break3.wav", 0.6},
	},
	over = function(t, alpha)
		Flash(t, PUNCH, 0.14, 0.7, alpha)
		if t >= 4.3 then Flash(t, 4.3, 0.14, 0.5, alpha) end
		Lens(t, 4.36, 0.95, 0.24, 700, 0.85 * alpha, 0.75)
	end,
}

-- Five views of the same moment, the camera goes there and back.
for i, view in ipairs({3, 4, 5, 6, 5, 4, 3}) do
	screens.superfighters.shots[2 + i] = {at = PUNCH + 0.55 + (i - 1) * 0.36, picture = "start_superfighters_" .. view, zoom = {1.06, 1.08}, blend = 0.30}
end

table.insert(screens.superfighters.shots, {at = 4.3, picture = "start_superfighters_7", zoom = {1.08, 1.02}, shake = 1.6})
--//

--\\ Etkinlik: the hands play with the puppets, then they let go
local CUT = 3.55

screens.event = {
	text = {1130, 96, 700, 560, side = "right"},
	ends = 6.6,
	shots = {},
	sounds = {{CUT, "physics/wood/wood_plank_break1.wav", 0.4, 130}, {CUT + 0.3, "physics/body/body_medium_impact_soft5.wav", 0.7}, {CUT + 0.45, "physics/body/body_medium_impact_soft6.wav", 0.6}},
	over = function(t, alpha)
		Lens(t, CUT + 0.35, 0.05, 0.84, 640, 0.85 * alpha, 0.7)
	end,
}

for i, pose in ipairs({1, 2, 1, 3, 2, 3, 1, 2}) do
	screens.event.shots[i] = {at = 0.2 + (i - 1) * 0.40, picture = "start_event_" .. pose, zoom = {1 + 0.008 * i, 1.008 + 0.008 * i}, focus = {0.35, 0.4}, blend = i > 1 and 0.12, light = function(t) return Ramp(t, 0.2, 0.6) end}
	if i > 1 then table.insert(screens.event.sounds, {0.2 + (i - 1) * 0.40, "physics/wood/wood_box_impact_soft" .. 1 + i % 3 .. ".wav", 0.35, 120}) end
end

table.insert(screens.event.shots, {at = CUT, picture = "start_event_4", zoom = {1.04, 1.30}, focus = {0.42, 0.92}, shake = 1})
--//

--\\ Sümüklü Arena: the spear flies, then the rain takes them all
local SPEAR = 1.55

screens.scugarena = {
	text = {90, 96, 640, 420},
	ends = 6.7,
	shots = {
		{at = 0.2, picture = "start_scugarena_1", zoom = {1, 1.05}, light = function(t) return Ramp(t, 0.2, 0.5) end},
		{at = 1.2, picture = "start_scugarena_2", zoom = {1.05, 1.07}},
		{at = SPEAR, picture = "start_scugarena_3", zoom = {1.08, 1.12}, shake = 1.1},
		{at = 2.7, picture = "start_scugarena_4", zoom = {1.02, 1.05}, light = function(t) return 1 - Ramp(t, 3.4, 3.7) end},
		{at = 3.95, picture = "start_scugarena_5", zoom = {1.02, 1.10}, light = function(t) return 0.42 * Ramp(t, 3.95, 4.3) + 0.5 * (1 - Ramp(t, 4.3, 4.9)) * Ramp(t, 4.28, 4.3) + 0.4 * Ramp(t, 5.4, 5.42) * (1 - Ramp(t, 5.45, 6)) end},
	},
	sounds = {
		{1.2, "weapons/iceaxe/iceaxe_swing1.wav", 0.6, 70}, {SPEAR, "weapons/crossbow/bolt_skewer1.wav", 0.8}, {SPEAR + 0.05, "physics/flesh/flesh_squishy_impact_hard1.wav", 0.7}, {2.4, "physics/body/body_medium_impact_soft5.wav", 0.5},
		{3.0, "ambient/atmosphere/thunder1.wav", 0.5}, {4.3, "ambient/atmosphere/thunder2.wav", 0.6}, {5.4, "ambient/atmosphere/thunder3.wav", 0.5},
	},
	over = function(t, alpha)
		Lens(t, SPEAR + 0.05, 0.94, 0.20, 640, 0.85 * alpha * (1 - Ramp(t, 3.4, 3.7)), 0.75)
		local rain = Ramp(t, 3.3, 4.3)
		if rain <= 0 then return end

		-- Rain, always slanted the same way
		local drops = hg.ConVars.potatopc:GetBool() and 40 or 130
		surface.SetDrawColor(26, 30, 30, 90 * rain * alpha)

		for i = 1, drops do
			local fall = (t * (2.2 + Random(i)) + Random(i + 0.4)) % 1.2 - 0.1
			local x, y, long = (Random(i + math.floor(t * (2.2 + Random(i)) + Random(i + 0.4)) * 0.13) * 1.1 - 0.05 + fall * 0.05) * ScrW(), fall * ScrH(), S(50 + 60 * Random(i + 0.8))
			surface.DrawLine(x, y, x + long * 0.09, y + long)
		end
	end,
}
--//

--\\ CO-OP: they walk on, something behind them gets up
local SHELL = 3.45

screens.coop = {
	text = {90, 96, 640, 420},
	ends = 6.6,
	shots = {
		{at = 0.2, picture = "start_coop_1", zoom = {1, 1.05}, focus = {0.6, 0.4}, light = function(t) return Ramp(t, 0.2, 0.6) end},
		{at = 1.45, picture = "start_coop_2", zoom = {1.05, 1.09}, focus = {0.7, 0.4}, light = function(t) return 0.75 + 0.25 * Random(math.floor(t * 10)) end},
		{at = 2.35, picture = "start_coop_3", zoom = {1.09, 1.24}, focus = {0.8, 0.35}},
		{at = SHELL, picture = "start_coop_4", zoom = {1.14, 1.08}, focus = {0.7, 0.35}, shake = 1.5, light = function(t) return 1 - Ramp(t, 4.15, 4.35) end},
		{at = 4.6, picture = "start_coop_5", zoom = {1.02, 1.08}, focus = {0.6, 0.4}, light = function(t) return Ramp(t, 4.6, 5.2) end},
	},
	sounds = {
		{1.3, "npc/zombie/zombie_voice_idle1.wav", 0.4}, {2.35, "npc/zombie/zombie_alert1.wav", 0.55}, {SHELL, "weapons/shotgun/shotgun_fire6.wav", 0.7}, {SHELL + 0.03, "physics/flesh/flesh_bloody_break.wav", 0.7},
		{4.05, "physics/body/body_medium_impact_soft5.wav", 0.6}, {4.7, "weapons/shotgun/shotgun_cock.wav", 0.6},
	},
	over = function(t, alpha)
		Flash(t, SHELL, 0.12, 0.8, alpha)
		Lens(t, SHELL + 0.04, 0.93, 0.76, 900, 0.9 * alpha, 0.8 * (1 - Between(t, 4.15, 4.35, 4.6, 5.2)))
	end,
}
--//

--\\ NPC Savunması: with every flash they are closer
local waves = {0.2, 1.35, 2.5, 3.75}

screens.defense = {
	text = {90, 96, 640, 420},
	ends = 6.6,
	shots = {},
	sounds = {
		{1.3, "npc/zombie/zombie_voice_idle2.wav", 0.4}, {2.4, "npc/zombie/zombie_voice_idle5.wav", 0.55}, {3.75, "npc/zombie/zombie_alert2.wav", 0.7}, {4.2, "npc/zombie/zombie_alert1.wav", 0.5, 85},
		{4.5, "physics/flesh/flesh_bloody_break.wav", 0.6, 85},
	},
	over = function(t, alpha)
		Smoke(t, 0.12 * Ramp(t, 2.5, 3.8) * alpha, 0.03, 0.03, 1.2, 46, 45, 42)
		Lens(t, 4.0, 0.94, 0.22, 800, 0.88 * alpha, 0.75)
	end,
}

for i, at in ipairs(waves) do
	local out = waves[i + 1]
	screens.defense.shots[i] = {at = at, picture = "start_defense_" .. i, zoom = {0.98 + 0.03 * i, 1.01 + 0.04 * i}, focus = {0.65, 0.4}, shake = i > 2 and 0.9 or 0.2, light = function(t)
		local light = i == 1 and Ramp(t, at, at + 0.4) or 1
		if i == 3 then light = 0.35 + 0.65 * Burst(t) end
		if out then light = light * (1 - Ramp(t, out - 0.45, out - 0.15)) end

		return light * (0.90 + 0.10 * Random(math.floor(t * 14)))
	end}
end

Repeat(screens.defense.sounds, 2.5, 3.45, 0.09, "weapons/ar2/fire1.wav", 0.3, 95)
--//

--\\ Pathowogen: a shadow comes up to the sheet. It stays behind the briefing for 15 seconds.
screens.pathowogen = {
	text = {1130, 96, 700, 300, side = "right"},
	ends = 18,
	shots = {
		{at = 0.2, picture = "start_pathowogen_1", zoom = {1, 1.05}, light = function(t) return Ramp(t, 0.2, 1.2) * (0.92 + 0.08 * Random(math.floor(t * 9))) end},
		{at = 3.4, picture = "start_pathowogen_2", zoom = {1.05, 1.09}, blend = 0.5, light = function(t) return t > 5.9 and t < 6.05 and 0.2 or 0.92 + 0.08 * Random(math.floor(t * 9)) end},
		{at = 6.6, picture = "start_pathowogen_3", zoom = {1.09, 1.14}, blend = 0.3, light = function(t) return t > 8.7 and 0 or 0.92 + 0.08 * Random(math.floor(t * 9)) end},
		{at = 9.2, picture = "start_pathowogen_4", zoom = {1.14, 1.20}, shake = 1.2, light = function(t) return t > 11.2 and 0 or 0.9 + 0.1 * Random(math.floor(t * 9)) end},
		{at = 11.9, picture = "start_pathowogen_5", zoom = {1.10, 1.02}, light = function(t) return Ramp(t, 11.9, 12.6) end},
	},
	sounds = {{9.2, "physics/body/body_medium_impact_hard5.wav", 0.6, 70}, {11.25, "physics/flesh/flesh_bloody_break.wav", 0.5, 80}},
	over = function(t, alpha)
		if t >= 11.2 then Lens(t, 11.25, 0.94, 0.78, 760, 0.85 * alpha, 0.75) end
	end,
}
--//
