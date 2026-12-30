local MODE = MODE

MODE.name = "homelander"

local colorHomelander, colorSurvivor = Color(210, 60, 50), Color(120, 190, 120)
local colorIntro, colorObjective = Color(240, 238, 230), Color(206, 203, 192)

net.Receive("homelander_start", function()
	local own = zb.StartScreens and zb.StartScreens.homelander

	-- A start screen with its own music already plays it
	if not (own and own.music) then
		surface.PlaySound("snd_jack_hmcd_deathmatch.mp3")
	end

	zb.RemoveFade()
end)

function MODE:HUDPaintBackground()
	if zb.ROUND_START + 7.5 < CurTime() then return end

	zb.StartScreen.Paint("homelander", CurTime() - zb.ROUND_START, math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1))
end

local function DrawIntro()
	local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)

	if fade <= 0 or not lply:Alive() then return end

	zb.RemoveFade()

	local side = MODE.IsHomelander(lply) and "homelander" or "survivor"
	local start = zb.StartScreen
	start.Begin()
	start.Line(hg.L("homelander.title"), 116, zb.Boards.homelander.color)
	start.Line(hg.L("homelander.intro_" .. side), 62, colorIntro, 6)
	start.Line(hg.L("homelander.objective_" .. side), 42, colorObjective, 14)
	start.End("homelander", CurTime() - zb.ROUND_START, fade)
end

local function DrawLine(text, y, color, font)
	draw.SimpleTextOutlined(text, font or "ZB_InterfaceMedium", sw * 0.5, sh * y, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
end

function MODE:HUDPaint()
	DrawIntro()

	if zb.ROUND_STATE ~= 1 then return end

	local left = math.max(0, math.ceil(zb.ROUND_START + zb.ROUND_TIME - CurTime()))
	local wait = math.ceil(zb.ROUND_BEGIN + MODE.HeadStart - CurTime())
	local isHomelander = lply:Alive() and MODE.IsHomelander(lply)

	DrawLine(hg.L("homelander.status", #MODE.GetSurvivors(), math.floor(left / 60), left % 60), 0.04, color_white)

	if wait > 0 then
		DrawLine(hg.L(isHomelander and "homelander.wait_homelander" or "homelander.wait_survivor", wait), 0.76, isHomelander and colorHomelander or colorSurvivor, "ZB_HomicideMediumLarge")
	end

	if isHomelander then DrawLine(hg.L("homelander.endurance", lply:GetLocalVar("homelander_endurance", 100)), 0.075, colorHomelander) end
end

net.Receive("homelander_end", function()
	local hunterWon = net.ReadBool()
	local result = net.ReadString()

	for _, ply in player.Iterator() do
		ply.won = ply:Alive() and MODE.IsHomelander(ply) == hunterWon
	end

	zb.ModeUI.OpenEndMenu(function() return hg.L(result) end, true)

	-- The menu has read it, other modes use it too.
	for _, ply in player.Iterator() do
		ply.won = nil
	end
end)

function MODE:RoundStart()
	zb.ModeUI.CloseEndMenu()
end
