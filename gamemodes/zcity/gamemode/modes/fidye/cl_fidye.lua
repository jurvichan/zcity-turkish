local MODE = MODE

MODE.name = "fidye"

local tape = hg.Tape
local S = tape.S
local gold, danger = Color(214, 178, 92), Color(226, 62, 48)
local white, bone, grey = Color(240, 238, 230), Color(206, 203, 192), Color(168, 165, 156)

local HEADLINE_TIME = 6
local TRACE_TIME = 12

local headline, headlineAt -- the last thing that happened, in the middle of the screen
local trace, traceAt -- where SWAT saw the VIP last

-- 2500000 -> "2.500.000 $", every language has its own way
local function Money(amount)
	return hg.L("fidye.money", string.Comma(amount, hg.L("fidye.money_separator")))
end

local function PersonName()
	local person = MODE.GetPerson()

	return person and hg.L("fidye.person_" .. person.key) or ""
end

local function Clock(seconds)
	return string.FormattedTime(math.max(math.ceil(seconds), 0), "%d:%02d")
end

local function Meters(pos)
	return math.Round(pos:Distance(EyePos()) * 0.0254)
end

--\\ Messages
local function ShowHeadline(text)
	headline, headlineAt = text, CurTime()
	chat.AddText(gold, text)
end

net.Receive("fidye_start", function()
	headline, trace = nil, nil
	zb.RemoveFade()
end)

net.Receive("fidye_event", function()
	local name, amount = net.ReadString(), net.ReadUInt(32)
	local team = LocalPlayer():Team()

	-- The kidnappers read what they get, everybody else only that they asked for something.
	if name:StartWith("supply_") and team ~= MODE.KIDNAPPER then name = "supply" end

	ShowHeadline(hg.L("fidye.event_" .. name, Money(amount)))
	surface.PlaySound(name == "refused" and "buttons/button10.wav" or "buttons/blip1.wav")
end)

net.Receive("fidye_trace", function()
	trace, traceAt = net.ReadVector(), CurTime()
	surface.PlaySound("buttons/button17.wav")
end)

-- This file loads before sh_fidye.lua, so values of MODE from there only exist inside of functions.
local function WinnerName(team)
	if team == MODE.KIDNAPPER then return hg.L("fidye.kidnappers_won") end
	if team == MODE.SWAT then return hg.L("fidye.swat_won") end

	return hg.L("fidye.nobody_won")
end

net.Receive("fidye_end", function()
	local result, winner, amount = net.ReadString(), net.ReadUInt(2), net.ReadUInt(32)
	trace = nil

	ShowHeadline(hg.L("fidye.end_" .. result, Money(amount)))
	zb.ModeUI.OpenEndMenu(function() return WinnerName(winner) end)
end)

function MODE:RoundStart()
	zb.ModeUI.CloseEndMenu()
end
--//

--\\ Demands in the Q menu
local function Ask(supply, index)
	net.Start("fidye_demand")
		net.WriteBool(supply)
		net.WriteUInt(index, 2)
	net.SendToServer()
end

local function OpenDemands()
	local options = {}

	if GetGlobalInt("fidye_demand", 0) == 0 then
		for i, demand in ipairs(MODE.Demands) do
			local amount = MODE.GetAmount(demand)

			if amount > 0 and not (demand.risk and GetGlobalBool("fidye_refused", false)) then
				local text = Money(amount) .. "\n" .. hg.L("fidye.demand_" .. demand.key, Clock(MODE.GetWait(demand)))

				options[#options + 1] = {function() Ask(false, i) end, text}
			end
		end
	end

	for i, supply in ipairs(MODE.Supplies) do
		if not MODE.IsBought(i) and GetGlobalInt("fidye_money", 0) >= supply.price then
			local text = hg.L("fidye.supply_" .. supply.key) .. "\n" .. hg.L("fidye.supply_price", Money(supply.price))

			options[#options + 1] = {function() Ask(true, i) end, text}
		end
	end

	return options
end

function MODE:radialOptions()
	local ply = LocalPlayer()

	if zb.ROUND_STATE ~= 1 or not ply:Alive() or ply:Team() ~= MODE.KIDNAPPER or ply:GetNetVar("handcuffed", false) then return end
	if ply.organism and ply.organism.otrub then return end
	if #OpenDemands() == 0 then return end

	hg.radialOptions[#hg.radialOptions + 1] = {
		function()
			hg.CreateRadialMenu(OpenDemands())

			return -1
		end,
		hg.L("fidye.menu"),
	}
end
--//

--\\ HUD
function MODE:HUDPaintBackground()
	if zb.ROUND_START + 7.5 < CurTime() then return end

	zb.StartScreen.Paint("fidye", CurTime() - zb.ROUND_START, math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1))
end

local function DrawIntro(ply)
	local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)
	if fade <= 0 or not ply:Alive() then return end

	zb.RemoveFade()

	local person = MODE.GetPerson()
	if not person then return end

	local team, name, value = ply:Team(), PersonName(), Money(person.value)
	local role, objective

	if team == MODE.VIP then
		role = hg.L("fidye.vip_role", name)
		objective = hg.L("fidye.vip_objective", value) .. " " .. hg.L("fidye.perk_" .. person.key)
	elseif team == MODE.SWAT then
		role = hg.L("fidye.swat_role")
		objective = hg.L(GetGlobalBool("fidye_has_exit", false) and "fidye.swat_objective" or "fidye.swat_objective_no_exit", name)
	else
		role = hg.L("fidye.kidnapper_role")
		objective = hg.L("fidye.kidnapper_objective", name, value)
	end

	local color = team == MODE.VIP and gold or zb.StartScreen.TeamColor("fidye", team)
	zb.StartScreen.Write("fidye", CurTime() - zb.ROUND_START, fade, hg.L("fidye.title"), role, objective, color)
end

local function Write(text, size, y, color)
	tape.Write(text, tape.Letter(size), ScrW() / 2, y, color, TEXT_ALIGN_CENTER, ScrW() * 0.9)

	return y + tape.Tall(tape.Letter(size))
end

-- Who the VIP is and how far the payment is, at the top of the screen
local function DrawStatus(ply)
	local person = MODE.GetPerson()
	if not person then return end

	local now = CurTime()
	local team = ply:Team()
	local y = Write(hg.L("fidye.vip_value", PersonName(), Money(person.value)), 34, S(28), gold)
	local demand = GetGlobalInt("fidye_demand", 0)
	local entry = zb.ROUND_BEGIN + MODE.SwatDelay - now

	if demand > 0 then
		local left = GetGlobalFloat("fidye_left", 0)
		local stopped = left > 0

		y = Write(hg.L("fidye.paying", Money(demand), Clock(stopped and left or GetGlobalFloat("fidye_paid_at", 0) - now)), 40, y, stopped and grey or white)

		if stopped then
			Write(hg.L(team == MODE.KIDNAPPER and "fidye.paying_stopped" or "fidye.paying_stopped_other"), 28, y, danger)
		end
	elseif entry > 0 then
		y = Write(hg.L(team == MODE.SWAT and "fidye.wait_swat" or "fidye.wait_other", Clock(entry)), 32, y, white)

		if team == MODE.KIDNAPPER then Write(hg.L("fidye.ask_now"), 28, y, bone) end
	else
		y = Write(hg.L("fidye.time_left", Clock(zb.ROUND_START + zb.ROUND_TIME - now)), 32, y, white)

		if team == MODE.KIDNAPPER then Write(hg.L("fidye.ask_now"), 28, y, bone) end
	end
end

local function DrawHeadline()
	if not headline then return end

	local age = CurTime() - headlineAt
	if age > HEADLINE_TIME then return end

	white.a = 255 * math.Clamp((HEADLINE_TIME - age) / 1, 0, 1)
	Write(headline, 44, S(250), white)
	white.a = 255
end

local function DrawMarker(pos, key, color)
	local screen = pos:ToScreen()
	if not screen.visible then return end

	local letter = tape.Letter(28)
	tape.Write(hg.L(key, Meters(pos)), letter, screen.x, screen.y - tape.Tall(letter) / 2, color, TEXT_ALIGN_CENTER)
end

local up = Vector(0, 0, 60)

local function DrawMarkers(ply)
	local team = ply:Team()
	local vip = MODE.GetVIP()

	if team == MODE.KIDNAPPER then
		if vip and vip:Alive() and not vip:IsDormant() then
			local pos = hg.GetCurrentCharacter(vip):WorldSpaceCenter() + up

			if Meters(pos) > 3 then DrawMarker(pos, "fidye.marker_vip", gold) end
		end

		return
	end

	if GetGlobalBool("fidye_has_exit", false) then
		DrawMarker(GetGlobalVector("fidye_exit", vector_origin) + up, "fidye.marker_exit", bone)
	end

	if team == MODE.SWAT and trace then
		local age = CurTime() - traceAt

		if age < TRACE_TIME then
			danger.a = 255 * math.Clamp((TRACE_TIME - age) / 2, 0, 1)
			DrawMarker(trace, "fidye.marker_trace", danger)
			danger.a = 255
		end
	end
end

function MODE:HUDPaint()
	local ply = LocalPlayer()
	DrawIntro(ply)

	if zb.ROUND_STATE == 1 and zb.ROUND_START + 8 < CurTime() then
		DrawStatus(ply)
		if ply:Alive() then DrawMarkers(ply) end
	end

	DrawHeadline()
end
--//
