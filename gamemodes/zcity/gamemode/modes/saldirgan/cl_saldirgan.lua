local MODE = MODE

MODE.name = "saldirgan"

local colorShooter, colorCivilian, colorSwat = Color(206, 26, 20), Color(226, 222, 210), Color(122, 158, 196)
local colorSeen = Color(255, 90, 60)

local INTRO = 7.5
local SEEN_TIME = 10 -- how long SWAT sees where the shooter was

-- The client files are loaded before the shared one, so MODE.ROLE_* only exists inside of functions.
-- Returns who you are, what you have to do and the colour of it.
local function GetOrders(role)
	if role == MODE.ROLE_SHOOTER then return "saldirgan.you_shooter", "saldirgan.goal_shooter", colorShooter end
	if role == MODE.ROLE_CIVILIAN then return "saldirgan.you_civilian", "saldirgan.goal_civilian", colorCivilian end
	if role == MODE.ROLE_SWAT then return "saldirgan.you_swat", "saldirgan.goal_swat", colorSwat end
end

local seenAt, seenPos = 0, Vector()

net.Receive("saldirgan_start", function()
	seenAt = 0
	surface.PlaySound("snd_jack_hmcd_deathmatch.mp3")
	zb.RemoveFade()
end)

net.Receive("saldirgan_intel", function()
	seenPos = net.ReadVector()
	seenAt = CurTime()
	surface.PlaySound("npc/metropolice/vo/on1.wav")
end)

--\\ HUD
function MODE:HUDPaintBackground()
	if zb.ROUND_START + INTRO < CurTime() then return end

	zb.StartScreen.Paint("saldirgan", CurTime() - zb.ROUND_START, math.Clamp(zb.ROUND_START + INTRO - CurTime(), 0, 1))
end

local function DrawIntro()
	local fade = math.Clamp(zb.ROUND_START + INTRO + 0.5 - CurTime(), 0, 1)
	local who, goal, color = GetOrders(MODE.GetRole(lply))

	if fade <= 0 or not who or not lply:Alive() then return end

	zb.RemoveFade()
	zb.StartScreen.Write("saldirgan", CurTime() - zb.ROUND_START, fade, hg.L("saldirgan.title"), hg.L(who), hg.L(goal, MODE.SurviveTime / 60), color)
end

local ink, outline = Color(255, 255, 255), Color(0, 0, 0)

-- fade: 1 without it
local function DrawText(text, font, x, y, color, fade)
	ink.r, ink.g, ink.b, ink.a = color.r, color.g, color.b, 255 * (fade or 1)
	outline.a = ink.a
	draw.SimpleTextOutlined(text, font, x, y, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, outline)
end

local function DrawCentered(text, font, y, color, fade)
	DrawText(text, font, sw * 0.5, sh * y, color, fade)
end

local function Clock(seconds)
	return string.FormattedTime(math.max(math.ceil(seconds), 0), "%i:%02i")
end

-- The dead come back as SWAT, they need to know what to do.
local function DrawSwatOrders(arrived)
	local fade = math.Clamp(arrived + 7 - CurTime(), 0, 1)
	if fade <= 0 then return end

	local who, goal, color = GetOrders(MODE.ROLE_SWAT)

	DrawCentered(hg.L(who), "ZB_HomicideMediumLarge", 0.68, color, fade)
	DrawCentered(hg.L(goal), "ZB_InterfaceMedium", 0.74, color_white, fade)
end

local function DrawLastSeen()
	local fade = math.Clamp(seenAt + SEEN_TIME - CurTime(), 0, 1)
	if seenAt == 0 or fade <= 0 then return end

	local screen = seenPos:ToScreen()
	if not screen.visible then return end

	local meters = math.Round(seenPos:Distance(EyePos()) * 0.0254)

	DrawText(hg.L("saldirgan.hud_seen", meters), "ZB_InterfaceMedium", screen.x, screen.y, colorSeen, fade)
end

function MODE:HUDPaint()
	DrawIntro()

	if zb.ROUND_STATE ~= 1 then return end

	local now = CurTime()
	local release, finish = GetGlobalFloat("saldirgan_release", 0), GetGlobalFloat("saldirgan_finish", 0)
	local role = lply:Alive() and MODE.GetRole(lply) or MODE.ROLE_NONE

	if finish > 0 then
		DrawCentered(hg.L("saldirgan.hud_finish", Clock(finish - now)), "ZB_InterfaceMedium", 0.04, color_white)

		if role == MODE.ROLE_SWAT then
			DrawSwatOrders(finish - MODE.SwatTime)
			DrawLastSeen()
		end
	elseif now < release then
		local shooter = role == MODE.ROLE_SHOOTER

		DrawCentered(hg.L(shooter and "saldirgan.hud_wait" or "saldirgan.hud_hide", math.ceil(release - now)), "ZB_HomicideMediumLarge", 0.76, shooter and colorShooter or color_white)
	else
		DrawCentered(hg.L("saldirgan.hud_swat", Clock(GetGlobalFloat("saldirgan_swat", 0) - now)), "ZB_InterfaceMedium", 0.04, color_white)
	end

	DrawCentered(hg.L("saldirgan.hud_left", GetGlobalInt("saldirgan_left", 0)), "ZB_InterfaceMedium", 0.075, color_white)
end
--//

--\\ Results
local function ForgetWinners()
	for _, ply in player.Iterator() do
		ply.won = nil
		ply.most_violent_player = nil
	end
end

net.Receive("saldirgan_end", function()
	local heading = MODE.Headings[net.ReadUInt(3)]
	local name = net.ReadString()

	ForgetWinners()

	for _ = 1, net.ReadUInt(8) do
		local ply = net.ReadEntity()
		if IsValid(ply) then ply.won = true end
	end

	zb.ModeUI.OpenEndMenu(function() return hg.L(heading, name) end, true)
end)

function MODE:RoundStart()
	ForgetWinners()
	zb.ModeUI.CloseEndMenu()
end
--//
