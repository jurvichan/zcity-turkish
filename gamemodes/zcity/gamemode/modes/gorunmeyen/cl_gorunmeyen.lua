local MODE = MODE

MODE.name = "gorunmeyen"

local tape = hg.Tape
local S = tape.S
local pale, danger = Color(150, 172, 186), Color(226, 62, 48)
local white, bone = Color(240, 238, 230), Color(206, 203, 192)

-- How much of him the others see: 0 nothing, 1 everything
local STANDING, RUNNING, REVEALED = 0.012, 0.11, 0.6
local RUN_SPEED = 300
local FADE = 0.7 -- seconds in which he disappears again

--\\ The unseen player
local function RevealLeft(ply)
	return math.max(ply:GetNWFloat("gorunmeyen_reveal", 0) - CurTime(), 0)
end

local function GetBlend(ply, body)
	local wanted = Lerp(math.Clamp(body:GetVelocity():Length() / RUN_SPEED, 0, 1), STANDING, RUNNING)
	wanted = math.max(wanted, REVEALED * math.min(RevealLeft(ply) / FADE, 1))

	-- Seen at once, gone slowly
	ply.unseenBlend = math.max(wanted, math.Approach(ply.unseenBlend or wanted, wanted, RealFrameTime() * 0.4))

	return ply.unseenBlend
end

-- Whose body this is, if the local player must not see it
local function GetHidden(ent)
	if zb.CROUND ~= MODE.name or zb.ROUND_STATE == 3 then return end

	local ply = ent:IsPlayer() and ent or ent:GetNWEntity("ply")
	local viewer = LocalPlayer()

	if not IsValid(ply) or not ply:IsPlayer() or ply == viewer or not MODE.IsUnseen(ply) or not ply:Alive() then return end

	return viewer:Alive() and ply or nil
end

-- Everything of a player is painted by this function: body, clothes, armor and weapon. Of him only the body is left.
local original

local function Paint(self, ent, flags)
	local hidden = GetHidden(self)
	if not hidden then return original(self, ent, flags) end

	if bit.band(flags, STUDIO_RENDER) ~= STUDIO_RENDER or not self.shouldTransmit then return end

	ent = IsValid(ent) and ent or self
	render.SetBlend(GetBlend(hidden, ent))
	ent:DrawModel()
	render.SetBlend(1)
end

local function Install()
	if hg.renderOverride == Paint then return end

	original = hg.renderOverride
	hg.renderOverride = Paint
end

local function SetShadow(ply, show)
	local weapon = ply:GetActiveWeapon()

	ply:DrawShadow(show)
	if IsValid(ply.FakeRagdoll) then ply.FakeRagdoll:DrawShadow(show) end
	if IsValid(weapon) then weapon:DrawShadow(show) end
end

local nextShadow = 0

function MODE:Think()
	Install()

	-- The game turns the shadow on again when he gets up.
	if nextShadow > CurTime() then return end
	nextShadow = CurTime() + 0.2

	for _, ply in player.Iterator() do
		if GetHidden(ply) then SetShadow(ply, false) end
	end
end

local function ShowEverybody()
	for _, ply in player.Iterator() do
		ply.unseenBlend = nil
		if MODE.IsUnseen(ply) then SetShadow(ply, true) end
	end
end
--//

net.Receive("gorunmeyen_start", function()
	surface.PlaySound("snd_jack_hmcd_deathmatch.mp3")
	zb.RemoveFade()
end)

net.Receive("gorunmeyen_end", function()
	local hunterWon, result, name = net.ReadBool(), net.ReadString(), net.ReadString()

	ShowEverybody()

	for _, ply in player.Iterator() do
		ply.won = ply:Alive() and ply:Team() ~= TEAM_SPECTATOR and MODE.IsUnseen(ply) == hunterWon
	end

	chat.AddText(pale, hg.L("gorunmeyen.was", name))
	zb.ModeUI.OpenEndMenu(function() return hg.L("gorunmeyen.end_" .. result) end, true)

	-- The menu has read it, other modes use it too.
	for _, ply in player.Iterator() do
		ply.won = nil
	end
end)

function MODE:RoundStart()
	zb.ModeUI.CloseEndMenu()
end

--\\ HUD
-- He sees the world cold and pale.
local look = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0.01,
	["$pp_colour_brightness"] = 0.02,
	["$pp_colour_contrast"] = 1.15,
	["$pp_colour_colour"] = 0.35,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0,
}

function MODE:RenderScreenspaceEffects()
	local ply = LocalPlayer()

	if zb.ROUND_STATE == 1 and ply:Alive() and MODE.IsUnseen(ply) then DrawColorModify(look) end
end

function MODE:HUDPaintBackground()
	if zb.ROUND_START + 7.5 < CurTime() then return end

	zb.StartScreen.Paint("gorunmeyen", CurTime() - zb.ROUND_START, math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1))
end

local function DrawIntro(ply)
	local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)
	if fade <= 0 or not ply:Alive() then return end

	zb.RemoveFade()

	local side = MODE.IsUnseen(ply) and "hunter" or "squad"
	zb.StartScreen.Write("gorunmeyen", CurTime() - zb.ROUND_START, fade, hg.L("gorunmeyen.title"), hg.L("gorunmeyen.intro_" .. side), hg.L("gorunmeyen.objective_" .. side), zb.Boards.gorunmeyen.color)
end

local function Write(text, size, y, color)
	tape.Write(text, tape.Letter(size), ScrW() / 2, y, color, TEXT_ALIGN_CENTER, ScrW() * 0.9)

	return y + tape.Tall(tape.Letter(size))
end

function MODE:HUDPaint()
	local ply = LocalPlayer()
	DrawIntro(ply)

	if zb.ROUND_STATE ~= 1 or zb.ROUND_START + 8 > CurTime() then return end

	local left = math.max(math.ceil(zb.ROUND_START + zb.ROUND_TIME - CurTime()), 0)
	local y = Write(hg.L("gorunmeyen.status", #MODE.GetSquad(), math.floor(left / 60), left % 60), 34, S(28), white)

	if not ply:Alive() or not MODE.IsUnseen(ply) then return end

	y = Write(hg.L("gorunmeyen.endurance", ply:GetLocalVar("gorunmeyen_endurance", 100)), 30, y, pale)

	local leap = math.ceil(ply:GetLocalVar("gorunmeyen_leap_at", 0) - CurTime())
	y = Write(leap > 0 and hg.L("gorunmeyen.leap_wait", leap) or hg.L("gorunmeyen.leap_ready"), 26, y, bone)

	if RevealLeft(ply) > 0 then Write(hg.L("gorunmeyen.seen"), 36, y, danger) end
end
--//
