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

local colGray = Color(85,85,85,255)
local colRed = Color(130,10,10)
local colRedUp = Color(160,30,30)

local colBlue = Color(10,10,160)
local colBlueUp = Color(40,40,160)
local col = Color(255,255,255,255)

local colSpect1 = Color(75,75,75,255)
local colSpect2 = Color(255,255,255)

local colorBG = Color(55,55,55,255)
local colorBGBlacky = Color(40,40,40,255)

local blurMat = Material("pp/blurscreen")
local Dynamic = 0

BlurBackground = BlurBackground or hg.DrawBlur

if IsValid(hmcdEndMenu) then
    hmcdEndMenu:Remove()
    hmcdEndMenu = nil
end

CreateEndMenu = function()
	if IsValid(hmcdEndMenu) then
		hmcdEndMenu:Remove()
		hmcdEndMenu = nil
	end
	Dynamic = 0
	hmcdEndMenu = vgui.Create("ZFrame")

    surface.PlaySound("ambient/alarms/warningbell1.wav")

	local sizeX,sizeY = ScrW() / 2.5 ,ScrH() / 1.2
	local posX,posY = ScrW() / 1.3 - sizeX / 2,ScrH() / 2 - sizeY / 2

	hmcdEndMenu:SetPos(posX,posY)
	hmcdEndMenu:SetSize(sizeX,sizeY)
	--hmcdEndMenu:SetBackgroundColor(colGray)
	hmcdEndMenu:MakePopup()
	hmcdEndMenu:SetKeyboardInputEnabled(false)
	hmcdEndMenu:ShowCloseButton(false)

	local closebutton = vgui.Create("DButton",hmcdEndMenu)
	closebutton:SetPos(5,5)
	zb.ModeUI.SetupClose(closebutton)
	
	closebutton.DoClick = function()
		if IsValid(hmcdEndMenu) then
			hmcdEndMenu:Close()
			hmcdEndMenu = nil
		end
	end


    hmcdEndMenu.PaintOver = function(self,w,h)

		surface.SetFont( "ZB_InterfaceMediumLarge" )
		surface.SetTextColor(col.r,col.g,col.b,col.a)
		local lengthX, lengthY = surface.GetTextSize(ML("modes-b.end_players", "Players:"))
		surface.SetTextPos(w / 2 - lengthX/2,20)
		surface.DrawText(ML("modes-b.end_players", "Players:"))

	end
	-- PLAYERS
	local DScrollPanel = vgui.Create("DScrollPanel", hmcdEndMenu)
	DScrollPanel:SetPos(10, 80)
	DScrollPanel:SetSize(sizeX - 20, sizeY - 90)
	function DScrollPanel:Paint( w, h )

		surface.SetDrawColor( 255, 0, 0, 128)
        surface.DrawOutlinedRect( 0, 0, w, h, 2.5 )
	end

	for i, ply in player.Iterator() do
		if ply:Team() == TEAM_SPECTATOR then continue end
		local but = vgui.Create("DButton",DScrollPanel)
		but:SetTall(math.max(32, ScreenScale(17)))
		but:Dock(TOP)
		but:DockMargin( 8, 6, 8, -1 )
		but:SetText("")
		but.Paint = function(self,w,h)
			if !IsValid(ply) then return end
            local col1 = (ply:Alive() and colRed) or colGray
            local col2 = (ply:Alive() and colRedUp) or colSpect1
			surface.SetDrawColor(col1.r,col1.g,col1.b,col1.a)
			surface.DrawRect(0,0,w,h)
			surface.SetDrawColor(col2.r,col2.g,col2.b,col2.a)
			surface.DrawRect(0,h/2,w,h/2)

            zb.ModeUI.DrawPlayerResult(self, w, h, ply)
		end

		function but:DoClick()
			if ply:IsBot() then chat.AddText(Color(255,0,0), ML("modes-b.end_cant", "no, you can't")) return end
			gui.OpenURL("https://steamcommunity.com/profiles/"..ply:SteamID64())
		end

		DScrollPanel:AddItem(but)
	end

	return true
end

function MODE:RoundStart()
    if IsValid(hmcdEndMenu) then
        hmcdEndMenu:Remove()
        hmcdEndMenu = nil
    end
end
