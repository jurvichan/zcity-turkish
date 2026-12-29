local function ML(k, fb, ...)
    if hg and hg.L then
        local r = hg.L(k, ...)
        if r and r ~= k then return r end
    end
    if select("#", ...) > 0 then return string.format(fb, ...) end
    return fb
end

MODE.name = "coop"

local MODE = MODE

net.Receive("coop_start",function()
    surface.PlaySound("hl2mode1.wav")
	zb.RemoveFade()
	hg.DynaMusic:Start("hl_coop")
end)

local roleLabels = {
    Medic = "ui-modes.defense_medic",
    Refugee = "ui-modes.defense_refugee",
    Rebel = "ui-modes.coop_rebel",
    Grenadier = "ui-modes.coop_grenadier",
    Metrocop = "ui-modes.coop_metrocop",
    Zombie = "modes-a.zombie",
}

local teams = {
	[0] = {
		objective = "Go to the end of the map!",
		name = "rebel",
		color1 = Color(155,55,0),
		color2 = Color(129,129,129)
	}
}

function MODE:RenderScreenspaceEffects()
    if zb.ROUND_START + 7.5 < CurTime() then return end
    local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(),0,1)

    surface.SetDrawColor(0,0,0,255 * fade)
    surface.DrawRect(-1,-1,ScrW() + 1,ScrH() + 1)
end

function MODE:HUDPaint()

	local startTimer = GetGlobalVar("coop_first_round_timer", 0)

	if startTimer > CurTime() then
		local time = string.FormattedTime(startTimer - CurTime(), "%02i:%02i")
		local text = ML("modes-b.coop_awaiting", "Awaiting players: ") .. time
		draw.SimpleText(text, "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.1, zb.ModeUI.TitleColor(1), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

    if zb.ROUND_START + 8.5 < CurTime() then return end

	if not lply:Alive() then return end
	zb.RemoveFade()
    local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(),0,1)
	local team_ = lply:Team()
    draw.SimpleText(ML("modes-b.coop_title", "Homicide | CO-OP"), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.1, zb.ModeUI.TitleColor(fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    local Rolename = (lply.role and lply.role.name) or hg.L("modes-a.unknown_type")
    if roleLabels[Rolename] then Rolename = hg.L(roleLabels[Rolename]) end
    local ColorRole = teams[0].color1
    ColorRole.a = 255 * fade
    draw.SimpleText(ML("modes-b.coop_you_are", "You are %s", Rolename) , "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.5, ColorRole, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    local Objective = lply.PlayerClassName == "Gordon" and ML("modes-b.coop_obj_gordon", "Lead the resistance to victory!") or ML("modes-b.coop_obj_follow", "Follow the Gordon!")
    local ColorObj = teams[0].color2
    ColorObj.a = 255 * fade
    zb.ModeUI.DrawObjective(Objective, ColorObj)
end

local CreateEndMenu

net.Receive("coop_roundend",function()
    CreateEndMenu()
end)

CreateEndMenu = function()
	zb.ModeUI.OpenEndMenu(function() return hg.L("modes-a.players") end)
end

function MODE:RoundStart()
    if IsValid(hmcdEndMenu) then
        hmcdEndMenu:Remove()
        hmcdEndMenu = nil
    end
end
