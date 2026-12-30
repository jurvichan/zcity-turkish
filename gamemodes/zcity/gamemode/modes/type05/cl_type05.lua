local MODE = MODE

MODE.name = "type05"

local colorIntro, colorObjective = Color(240, 238, 230), Color(206, 203, 192)
local colorBlood = Color(206, 26, 20)

-- Result of the last round
local failed, robotWon, survivorCount = false, false, 0
local pilotName = ""

net.Receive("type05_start", function()
	for _, ply in player.Iterator() do
		ply.won = nil
	end

	surface.PlaySound("snd_jack_hmcd_deathmatch.mp3")
	zb.RemoveFade()
end)

net.Receive("type05_awake", function()
	surface.PlaySound("ambient/alarms/klaxon1.wav")
end)

-- Seconds until the robot wakes up, nil once it is awake
local function GetWait()
	local at = MODE.GetHuntTime()

	if zb.ROUND_STATE == 1 and at > CurTime() then return math.ceil(at - CurTime()) end
end

function MODE:HUDPaintBackground()
	-- The one in the robot must not see where the others hide.
	if lply:Alive() and MODE.IsPilot(lply) and (zb.ROUND_STATE == 0 or GetWait()) then
		surface.SetDrawColor(0, 0, 0, 255)
		surface.DrawRect(-1, -1, ScrW() + 2, ScrH() + 2)
	end

	if zb.ROUND_START + 7.5 < CurTime() then return end

	zb.StartScreen.Paint("type05", CurTime() - zb.ROUND_START, math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1))
end

local function DrawIntro(t)
	local fade = math.Clamp(8 - t, 0, 1)
	local pilot = MODE.IsPilot(lply)

	zb.RemoveFade()
	zb.StartScreen.Write("type05", t, fade, hg.L("type05.title"),
		hg.L(pilot and "type05.intro_robot" or "type05.intro_survivor"),
		hg.L(pilot and "type05.objective_robot" or "type05.objective_survivor"))
end

-- What the one in the robot reads while the others hide
local function DrawWaiting(t, wait)
	local start = zb.StartScreen

	start.Begin()
	start.Line(hg.L("type05.waiting", wait), 80, colorBlood)
	start.Line(hg.L("type05.controls_1"), 40, colorIntro, 20)
	start.Line(hg.L("type05.controls_2"), 40, colorObjective, 10)
	start.Line(hg.L("type05.controls_3"), 40, colorObjective, 10)
	start.Line(hg.L("type05.controls_4"), 40, colorObjective, 10)
	start.End("type05", t, 1)
end

local function DrawStatus(wait)
	local tape = hg.Tape
	local big, small = tape.Letter(52), tape.Letter(34)
	local x, y = ScrW() / 2, tape.S(28)
	local alive = 0

	for _, ply in player.Iterator() do
		if ply:Alive() and ply:Team() ~= TEAM_SPECTATOR and not MODE.IsPilot(ply) then alive = alive + 1 end
	end

	local left = math.max(0, wait or zb.ROUND_START + zb.ROUND_TIME - CurTime())
	local time = string.FormattedTime(left, "%02i:%02i")

	tape.Write(time, big, x, y, (wait or left < 60) and colorBlood or tape.bone, TEXT_ALIGN_CENTER, nil, true)
	tape.Write(hg.L(wait and "type05.hide" or "type05.alive", alive), small, x, y + tape.Tall(big), tape.grey, TEXT_ALIGN_CENTER, nil, true)
end

-- Held by the robot, but the addon plays no scene for it. Without this one would look through the eyes of the robot.
function MODE:CalcView(ply, origin, angles, fov)
	if not IsValid(ply:GetNW2Entity("RoutineT5Captor")) or GetViewEntity() == ply or not ply:Alive() then return end

	local scenes = ROUTINE_T5 and ROUTINE_T5.Scenes
	if scenes and scenes[ply] then return end

	return {origin = ply:EyePos(), angles = ply:EyeAngles(), fov = fov}
end

function MODE:Think()
	-- The wheel opens the weapon menu, and that one swallows the next click of the pilot.
	if IsValid(lply) and MODE.IsPilot(lply) then hg.WeaponSelector.Show = 0 end
end

function MODE:HUDPaint()
	local t = CurTime() - zb.ROUND_START

	if t < 8 then
		if lply:Alive() then DrawIntro(t) end
		return
	end

	if zb.ROUND_STATE ~= 1 then return end

	local wait = GetWait()

	if wait and lply:Alive() and MODE.IsPilot(lply) then
		DrawWaiting(t, wait)
	else
		DrawStatus(wait)
	end
end

local function GetHeading()
	if failed then return hg.L("type05.end_failed") end
	if robotWon then return hg.L("type05.end_robot", pilotName) end

	return hg.L("type05.end_survivors", survivorCount)
end

net.Receive("type05_end", function()
	failed, robotWon = net.ReadBool(), net.ReadBool()

	local pilot = net.ReadEntity()
	pilotName = IsValid(pilot) and pilot:Name() or hg.L("modes-a.left")

	local count = net.ReadUInt(8)
	survivorCount = count

	for _ = 1, count do
		local ply = net.ReadEntity()
		if IsValid(ply) then ply.won = true end
	end

	zb.ModeUI.OpenEndMenu(GetHeading, true)
end)

function MODE:RoundStart()
	zb.ModeUI.CloseEndMenu()
end
