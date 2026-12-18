local function GL(key, fallback, ...)
	if hg and hg.L then return hg.L(key, ...) end
	return select("#", ...) > 0 and string.format(fallback, ...) or fallback
end

--[[    TO-DO
    -- Добавить менюшку с прощением! |
    -- Добавить нетворкинг |
    -- Ну и все | 
--]]

hook.Add("OnNetVarSet", "Guilt",function(index, key, var)
    if key == "Karma" then
        Entity(index).Karma = var
    end
end)

hook.Add("Player Spawn", "GuiltKnown",function(ply)
    --if (ply == LocalPlayer()) and ply.Karma then
    --    ply:ChatPrint("Your current karma is "..tostring(math.Round(ply.Karma)).."")
    --end
end)

concommand.Add("hg_getkarma",function(ply)
    if not ply:IsAdmin() then return end

    net.Start("get_karma")
    net.SendToServer()
end)

net.Receive("get_karma",function(len)
    local tbl = net.ReadTable()
    local printTbl = "\nPlayers karma: \n"

    for id,karma in pairs(tbl) do
        printTbl = printTbl.."\t"..(Player(id):Name().."'s karma is "..math.Round(karma,2)).."\n"
    end

    LocalPlayer():PrintMessage(HUD_PRINTCONSOLE,printTbl)
end)

concommand.Add("hg_guilt_menu",function(ply, cmd, args)
    net.Start("open_guilt_menu")
    net.SendToServer()
end)

local OpenMenu

net.Receive("open_guilt_menu", function()
    local tbl = net.ReadTable()
    
    OpenMenu(tbl)
end)

local colGray = Color(122,122,122,255)

local function harmdone(harm)
    if harm >= 9 then
        return GL("gm-core.harm_killed", "killed you.")
    elseif harm >= 5 then
        return GL("gm-core.harm_basically_killed", "basically killed you.")
    elseif harm >= 2 then
        return GL("gm-core.harm_seriously", "seriously injured you.")
    elseif harm >= 1 then
        return GL("gm-core.harm_mildly", "mildly injured you.")
    else
        return GL("gm-core.harm_bit", "damaged you a bit.")
    end
end

local showstuff = CurTime() + 5
hook.Add("Player_Death","karmacheck",function(ply)
    if ply != LocalPlayer() then return end
    
    showstuff = CurTime() + 5
end)

local pressed
hook.Add("HUDPaint","shownotification",function()
    if LocalPlayer():Alive() then return end

    if showstuff > CurTime() then
        local w, h = ScrW(), ScrH()
        local x, y = w / 2, h / 25 * 24
        local txt = GL("gm-core.guilt_press_f", "Press F to open forgiveness menu.")
        surface.SetFont( "HomigradFontBig" )
        surface.SetTextColor(255,255,255,255)
        local w, h = surface.GetTextSize(txt)
        surface.SetTextPos(x - w / 2, y - h / 2)
        surface.DrawText(txt)
    end

    if input.IsKeyDown(KEY_F) and not gui.IsGameUIVisible() and not IsValid(vgui.GetKeyboardFocus()) then
        if not pressed then
            showstuff = 0
            RunConsoleCommand("hg_guilt_menu")
            pressed = true
        end
    else
        pressed = nil
    end
end)

OpenMenu = function(tbl)
    if IsValid(guiltMenu) then
		guiltMenu:Remove()
		guiltMenu = nil
	end
    
	local sizeX,sizeY = ScrW() / 2 ,ScrH() / 3
	local posX,posY = ScrW() / 2 - sizeX / 2,ScrH() / 2 - sizeY / 2

	guiltMenu = vgui.Create("DScrollPanel")
	guiltMenu:SetPos(posX, posY)
	guiltMenu:SetSize(sizeX, sizeY)
    guiltMenu:MakePopup()
    guiltMenu:SetKeyboardInputEnabled(false)

    local mg = ScreenScale(5)
    local button = vgui.Create("DButton", guiltMenu)
    button:SetFont("ZB_InterfaceMedium")
    button:SetTextColor(color_white)
    zb.BindMenuLanguage(button, function(self)
        self:SetText(GL("gm-core.guilt_exit", "Exit"))
        self:SizeToContentsX(mg)
        self:SizeToContentsY(mg / 2)
        self:SetPos(sizeX - self:GetWide() - 2 * mg, mg)
    end)

    function button:Paint(w,h)
        hg.DrawBlur(self)
        surface.SetDrawColor(255, 0, 0, 128)
        surface.DrawOutlinedRect(0, 0, w, h, 2.5)
    end

    function button:DoClick()
        if IsValid(guiltMenu) then
            guiltMenu:Remove()
        end
    end

	function guiltMenu:Paint( w, h )
		hg.DrawBlur(self)

		surface.SetDrawColor( 255, 0, 0, 128)
        surface.DrawOutlinedRect( 0, 0, w, h, 2.5 )
	end

    local first = true
    for ply, harm in pairs(tbl) do
        if not IsValid(ply) then continue end
        if harm <= 0.01 then continue end

        local but = vgui.Create("DButton", guiltMenu)
        but:Dock(TOP)
        but:DockMargin(mg, first and (button:GetTall() + 2 * mg) or mg / 2, mg, mg / 2)
        first = false
        but:SetText("")
        local name = ply:Name()
        local karma = math.Round(harm, 1)
        local label = vgui.Create("DLabel", but)
        label:Dock(TOP)
        label:DockMargin(mg, mg / 2, mg, mg / 2)
        label:SetMouseInputEnabled(false)
        label:SetFont("ZB_InterfaceMedium")
        label:SetWrap(true)
        label:SetAutoStretchVertical(true)
        function label:OnSizeChanged(w, h)
            but:SetTall(math.max(ScreenScaleH(22), h + mg))
        end
        zb.BindMenuLanguage(label, function(self)
            self:SetText(GL("gm-core.guilt_forgive", "Forgive %s? You will forgive him %s karma.", name, karma))
        end)

        local tint = Color(255, 255, 255)
        but.Paint = function(self,w,h)
            hg.DrawBlur(self)
            tint.r = LerpFT(0.1, tint.r, self:IsHovered() and 0 or 255)
            tint.b = tint.r
            label:SetTextColor(tint)
            surface.SetDrawColor(255, 0, 0, 128)
            surface.DrawOutlinedRect(0, 0, w, h, 2.5)
        end

		function but:DoClick()
            net.Start("forgive_player")
            net.WriteEntity(ply)
            net.SendToServer()
            --self:Remove()
            tbl[ply] = nil
            OpenMenu(tbl)
        end

		guiltMenu:AddItem(but)
	end
end