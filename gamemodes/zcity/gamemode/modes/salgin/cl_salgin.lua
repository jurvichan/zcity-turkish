local MODE = MODE

MODE.name = "salgin"

local tape = hg.Tape
local S = tape.S
local sick, danger = Color(158, 176, 96), Color(226, 62, 48)
local white, bone = Color(240, 238, 230), Color(206, 203, 192)

local HEADLINE_TIME = 6

local headlineAt -- when the first dead player got up

local function Clock(seconds)
	seconds = math.max(math.ceil(seconds), 0)

	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

net.Receive("salgin_start", function()
	headlineAt = nil
	surface.PlaySound("snd_jack_hmcd_deathmatch.mp3")
	zb.RemoveFade()
end)

net.Receive("salgin_outbreak", function()
	headlineAt = CurTime()
	surface.PlaySound("ambient/creatures/town_moan1.wav")
	chat.AddText(danger, hg.L("salgin.outbreak"))
end)

net.Receive("salgin_end", function()
	local infectionWon, name = net.ReadBool(), net.ReadString()
	local winners = {}

	for _ = 1, net.ReadUInt(8) do
		winners[net.ReadEntity()] = true
	end

	for _, ply in player.Iterator() do
		ply.won = winners[ply] or false
	end

	chat.AddText(danger, hg.L("salgin.first_patient", name))
	zb.ModeUI.OpenEndMenu(function() return hg.L(infectionWon and "salgin.infection_won" or "salgin.humans_won") end, true)

	-- The menu has read it, other modes use it too.
	for _, ply in player.Iterator() do
		ply.won = nil
	end
end)

function MODE:RoundStart()
	zb.ModeUI.CloseEndMenu()
end

-- When the local player turns, false for everybody else
local function TurnsAt()
	return LocalPlayer():GetLocalVar("salgin_turns_at", false)
end

function MODE:radialOptions()
	local ply = LocalPlayer()
	if zb.ROUND_STATE ~= 1 or not ply:Alive() or not TurnsAt() then return end

	hg.radialOptions[#hg.radialOptions + 1] = {
		function()
			net.Start("salgin_turn")
			net.SendToServer()
		end,
		hg.L("salgin.turn"),
	}
end

--\\ HUD
function MODE:HUDPaintBackground()
	if zb.ROUND_START + 7.5 < CurTime() then return end

	zb.StartScreen.Paint("salgin", CurTime() - zb.ROUND_START, math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1))
end

local function DrawIntro(ply)
	local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)
	if fade <= 0 or not ply:Alive() then return end

	zb.RemoveFade()

	local side = TurnsAt() and "carrier" or "healthy"
	zb.StartScreen.Write("salgin", CurTime() - zb.ROUND_START, fade, hg.L("salgin.title"), hg.L("salgin.intro_" .. side), hg.L("salgin.objective_" .. side), zb.Boards.salgin.color)
end

local function Write(text, size, y, color)
	tape.Write(text, tape.Letter(size), ScrW() / 2, y, color, TEXT_ALIGN_CENTER, ScrW() * 0.9)

	return y + tape.Tall(tape.Letter(size))
end

function MODE:HUDPaint()
	local ply = LocalPlayer()
	DrawIntro(ply)

	if zb.ROUND_STATE ~= 1 or zb.ROUND_START + 8 > CurTime() then return end

	local now = CurTime()
	local y = Write(hg.L("salgin.status", #MODE.GetHumans(), Clock(zb.ROUND_START + zb.ROUND_TIME - now)), 34, S(28), white)
	local risesAt, turnsAt = ply:GetLocalVar("salgin_rises_at", false), TurnsAt()

	if ply:Alive() then
		if turnsAt then
			y = Write(hg.L("salgin.turns_in", Clock(turnsAt - now)), 36, y, sick)
			Write(hg.L("salgin.turn_hint"), 26, y, bone)
		elseif MODE.IsInfected(ply) then
			Write(hg.L("salgin.zombie_hint"), 26, y, sick)
		end
	elseif risesAt then
		Write(hg.L("salgin.rises_in", math.max(math.ceil(risesAt - now), 0)), 36, y, sick)
	end

	local age = headlineAt and now - headlineAt or HEADLINE_TIME

	if age < HEADLINE_TIME then
		danger.a = 255 * math.Clamp(HEADLINE_TIME - age, 0, 1)
		Write(hg.L("salgin.outbreak"), 48, S(250), danger)
		danger.a = 255
	end
end
--//
