-- The start screens of the modes that were added later, see cl_start_modes.lua. Their pictures come from tools/make_start_packs.py.
local screens = zb.StartScreens
local start = zb.StartScreen
local Random, Ramp = start.Random, start.Ramp
local Smoke, Lens, Flash, Burst, Between, Repeat = start.Tools.Smoke, start.Tools.Lens, start.Tools.Flash, start.Tools.Burst, start.Tools.Between, start.Tools.Repeat

local function S(size)
	return zb.BoardUI.S(size)
end

-- A lamp that does not get enough current
local function Weak(t)
	return 0.90 + 0.10 * Random(math.floor(t * 11))
end

--\\ Fidye: the tape for the ones who pay, the money and a phone that rings, then the door
local GUN, TABLE, DOOR = 1.75, 2.95, 4.45

screens.fidye = {
	text = {1130, 96, 700, 560, side = "right"},
	ends = 8.5,
	shots = {
		{at = 0.2, picture = "start_fidye_1", zoom = {1, 1.05}, focus = {0.25, 0.4}, light = function(t) return Ramp(t, 0.2, 0.7) * Weak(t) end},
		{at = GUN, picture = "start_fidye_2", zoom = {1.10, 1.16}, focus = {0.25, 0.3}, tear = true, light = Weak},
		{at = TABLE, picture = "start_fidye_3", zoom = {1.02, 1.04}, focus = {0.3, 0.8}, tear = true},
		{at = TABLE + 0.30, picture = "start_fidye_4", zoom = {1.04, 1.06}, focus = {0.3, 0.8}},
		{at = TABLE + 0.62, picture = "start_fidye_3", zoom = {1.06, 1.08}, focus = {0.3, 0.8}},
		{at = TABLE + 0.90, picture = "start_fidye_4", zoom = {1.08, 1.12}, focus = {0.3, 0.8}, light = function(t) return t > DOOR - 0.12 and 0 or 1 end},
		{at = DOOR, picture = "start_fidye_5", zoom = {1.12, 1.03}, long = 1.1, focus = {0.1, 0.4}, shake = 1.8},
	},
	sounds = {
		{GUN + 0.12, "weapons/357/357_spin1.wav", 0.6, 90}, {TABLE + 0.30, "buttons/blip1.wav", 0.45, 80}, {TABLE + 0.42, "buttons/blip1.wav", 0.45, 80},
		{TABLE + 0.90, "buttons/blip1.wav", 0.45, 80}, {TABLE + 1.02, "buttons/blip1.wav", 0.45, 80},
		{DOOR, "ambient/explosions/explode_4.wav", 0.55, 115}, {DOOR + 0.03, "physics/wood/wood_crate_break2.wav", 0.7, 85}, {DOOR + 0.8, "npc/metropolice/gear4.wav", 0.5},
	},
	over = function(t, alpha)
		if t < DOOR then return end

		Flash(t, DOOR, 0.8, 1, alpha)
		Smoke(t, (0.40 * (1 - Ramp(t, DOOR + 0.6, DOOR + 2.4)) + 0.10) * alpha, 0.04, 0.02, 1.2, 60, 59, 56)
	end,
}
--//

--\\ Salgın: somebody coughs, lies there, is not there any more. Every time the lamp goes out something has changed.
local COUGH, DOWN, GONE, UP = 1.5, 2.95, 4.15, 5.25

local function Tube(t)
	for _, at in ipairs({DOWN, GONE, UP}) do
		if t > at - 0.42 and t < at then return Random(math.floor(t * 24)) > 0.75 and t < at - 0.18 and 0.5 or 0 end
		if t >= at and t < at + 0.22 then return Random(math.floor(t * 30)) > 0.4 and 1 or 0.15 end
	end

	return Weak(t)
end

screens.salgin = {
	text = {1130, 96, 700, 560, side = "right"},
	ends = 8.5,
	shots = {
		{at = 0.2, picture = "start_salgin_1", zoom = {1, 1.04}, focus = {0.35, 0.4}, light = function(t) return Ramp(t, 0.2, 0.7) * Weak(t) end},
		{at = COUGH, picture = "start_salgin_2", zoom = {1.04, 1.08}, focus = {0.35, 0.4}, shake = 0.8, light = Tube},
		{at = DOWN - 0.1, picture = "start_salgin_3", zoom = {1.08, 1.10}, focus = {0.35, 0.6}, light = Tube},
		{at = GONE - 0.1, picture = "start_salgin_4", zoom = {1.10, 1.12}, focus = {0.35, 0.6}, light = Tube},
		{at = UP - 0.1, picture = "start_salgin_5", zoom = {1.10, 1.16}, focus = {0.40, 0.3}, shake = 1.4, light = Tube},
	},
	sounds = {
		{0.75, "ambient/voices/cough1.wav", 0.8}, {COUGH, "ambient/voices/cough3.wav", 1, 92}, {COUGH + 0.05, "physics/flesh/flesh_squishy_impact_hard2.wav", 0.4},
		{DOWN - 0.35, "physics/body/body_medium_impact_soft5.wav", 0.7, 90}, {GONE - 0.3, "ambient/energy/spark2.wav", 0.35}, {UP - 0.3, "ambient/energy/spark4.wav", 0.35},
		{UP, "npc/zombie/zombie_alert2.wav", 0.8, 88},
	},
	over = function(t, alpha)
		if t >= UP then Lens(t, UP + 0.15, 0.08, 0.76, 700, 0.85 * alpha, 0.7) end
	end,
}
--//

--\\ Görünmeyen: the last one of the patrol is lifted off the ground, the others shoot at nothing. In the end there is a knife.
local TAKEN, FIRE, QUIET = 2.0, 3.0, 4.35

screens.gorunmeyen = {
	text = {90, 96, 700, 560},
	ends = 8.5,
	shots = {
		{at = 0.2, picture = "start_gorunmeyen_1", zoom = {1, 1.06}, focus = {0.6, 0.45}, light = function(t) return Ramp(t, 0.2, 0.8) end},
		{at = TAKEN, picture = "start_gorunmeyen_2", zoom = {1.06, 1.12}, focus = {0.7, 0.3}, shake = 1.2},
		{at = FIRE, picture = "start_gorunmeyen_3", zoom = {1.04, 1.08}, focus = {0.5, 0.5}, shake = 1.5, light = function(t) return t > QUIET - 0.25 and 0 or 0.25 + 0.75 * Burst(t) end},
		{at = QUIET, picture = "start_gorunmeyen_4", zoom = {1.02, 1.05}, focus = {0.6, 0.5}, light = function(t) return Ramp(t, QUIET, QUIET + 0.5) end},
		{at = QUIET + 0.95, picture = "start_gorunmeyen_5", zoom = {1.05, 1.14}, focus = {0.75, 0.3}, blend = 1.3},
	},
	sounds = {
		{0.6, "buttons/blip1.wav", 0.30, 120}, {1.2, "buttons/blip1.wav", 0.35, 125}, {1.6, "buttons/blip1.wav", 0.40, 130}, {1.85, "buttons/blip1.wav", 0.45, 135},
		{TAKEN, "physics/flesh/flesh_bloody_break.wav", 0.8, 90}, {TAKEN + 0.08, "vo/npc/male01/pain07.wav", 0.6, 92}, {QUIET - 0.2, "physics/body/body_medium_impact_soft5.wav", 0.6, 85},
		{QUIET + 1.3, "weapons/iceaxe/iceaxe_swing1.wav", 0.35, 70},
	},
	over = function(t, alpha)
		if t >= FIRE and t < QUIET then
			Flash(t, FIRE, 0.12, 0.5, alpha)
			Smoke(t, 0.10 * alpha, 0.05, 0.02, 1.4, 90, 88, 82)
		end
	end,
}

Repeat(screens.gorunmeyen.sounds, FIRE, QUIET - 0.35, 0.11, "weapons/smg1/smg1_fire1.wav", 0.35, 88)
--//

--\\ Av Protokolü: the machine in the workshop gets current, then its hooks are empty
local WAKE, LOOSE, SEEK, SEEN = 1.45, 2.95, 3.95, 5.45
local lampX, lampY = 0.355, 0.41 -- its lamp in the last picture

screens.type05 = {
	text = {1130, 96, 700, 560, side = "right"},
	ends = 8.5,
	shots = {
		{at = 0.2, picture = "start_type05_1", zoom = {1, 1.05}, focus = {0.35, 0.4}, light = function(t) return Ramp(t, 0.2, 0.9) * Weak(t) end},
		{at = WAKE, picture = "start_type05_2", zoom = {1.05, 1.14}, focus = {0.35, 0.35}, blend = 0.35, light = function(t) return t > LOOSE - 0.2 and 0 or t < WAKE + 0.5 and Random(math.floor(t * 20)) < 0.3 and 0.35 or 1 end},
		{at = LOOSE, picture = "start_type05_3", zoom = {1.05, 1.07}, focus = {0.35, 0.4}, shake = 0.5, light = function(t) return 0.35 + 0.65 * Burst(t) end},
		{at = SEEK, picture = "start_type05_4", zoom = {1.10, 1.15}, focus = {1, 0.7}, light = function(t) return t > SEEN - 0.15 and 0 or Ramp(t, SEEK, SEEK + 0.25) end},
		{at = SEEN, picture = "start_type05_5", zoom = {1.03, 1.12}, focus = {0.35, 0.35}, shake = 1.8, light = Weak},
	},
	sounds = {
		{WAKE, "ambient/energy/spark2.wav", 0.4}, {WAKE + 0.05, "ambient/machines/thumper_startup1.wav", 0.55, 80}, {LOOSE, "physics/metal/metal_barrel_impact_hard2.wav", 0.6, 75},
		{LOOSE + 0.05, "ambient/energy/spark5.wav", 0.5}, {SEEK + 0.15, "npc/dog/dog_footstep_run1.wav", 0.7, 70}, {SEEK + 0.75, "npc/dog/dog_footstep_run4.wav", 0.85, 70},
		{SEEN, "physics/metal/metal_box_break1.wav", 0.6, 70}, {SEEN + 0.05, "ambient/machines/thumper_hit.wav", 0.7, 90},
	},
	over = function(t, alpha, place)
		-- The lamp of the machine
		if t >= SEEN then
			local x, y = place(lampX, lampY)
			start.Glow(x, y, S(900), 255, 24, 14, (120 + 90 * math.sin(t * 7)) * Ramp(t, SEEN, SEEN + 0.3) * alpha)
		end
	end,
}
--//

--\\ The mode homelander: somebody comes apart in the middle, two red eyes open in the dark between the halves. Whatever is there is never shown.
-- The movement is made of 72 pictures, the music comes from tools/make_start_music.py and fits these times.
local TEAR, OPEN, LIT = 1.70, 3.40, 4.95
local eyesX, eyesY, eyesFar = 0.402, 0.275, 0.0215 -- in the picture: the point between the eyes and how far each one is from it

local function Nearer(t)
	return 1 + 0.10 * Ramp(t, 0, 4.4) + 0.42 * Ramp(t, 3.6, 9.4)
end

screens.homelander = {
	text = {1130, 96, 700, 560, side = "right"},
	ends = 8.5,
	music = "start_yarik_music",
	loud = 0.9,
	shots = {
		{at = 0.2, picture = "start_yarik_001", zoom = Nearer, focus = {eyesX, eyesY}, light = function(t) return Ramp(t, 0.25, 1.1) * (t < 0.9 and Random(math.floor(t * 18)) < 0.35 and 0.3 or 1) end},
		{at = TEAR, picture = "start_yarik", count = 72, speed = 24, zoom = Nearer, focus = {eyesX, eyesY}},
		{at = TEAR + 71 / 24, picture = "start_yarik_end", zoom = Nearer, focus = {eyesX, eyesY}, blend = 0.45},
	},
	sounds = {{TEAR + 0.5, "physics/flesh/flesh_bloody_break.wav", 0.55, 85}, {TEAR + 2.8, "physics/body/body_medium_impact_soft5.wav", 0.5, 80}},
	over = function(t, alpha, place)
		if t < OPEN then return end

		local strong = Ramp(t, OPEN, LIT)
		local beat = strong * (0.80 + 0.12 * math.sin(t * 3.1) + 0.08 * math.sin(t * 23)) * alpha
		local burst = Between(t, LIT - 0.06, LIT, LIT + 0.05, LIT + 0.9) * alpha

		Smoke(t, 0.10 * beat, 0.012, -0.02, 1.1, 120, 8, 5)

		for side = -1, 1, 2 do
			local x, y = place(eyesX + eyesFar * side, eyesY)
			local zoom = Nearer(t)

			start.Glow(x, y, S(240) * zoom, 255, 26, 14, 210 * beat)
			start.Glow(x, y, S(70) * zoom, 255, 120, 90, 200 * beat)
			start.Glow(x, y, S(900 + 700 * burst) * zoom, 255, 20, 10, 70 * beat + 150 * burst, S(26 + 40 * burst) * zoom)
		end

		local x, y = place(eyesX, eyesY)
		start.Glow(x, y, S(1500), 255, 14, 8, 60 * beat + 120 * burst)
	end,
}
--//
