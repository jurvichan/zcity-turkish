local function ML(k, fb, ...)
    if hg and hg.L then
        local r = hg.L(k, ...)
        if r and r ~= k then return r end
    end
    if select("#", ...) > 0 then return string.format(fb, ...) end
    return fb
end

MODE.name = "event"

local MODE = MODE

local radius = nil
local mapsize = 7500

local EventersList = {}

ZonePos = ZonePos or Vector(0,0,0)

local roundend = false

net.Receive("event_start",function()
    roundend = false
    zb.RemoveFade()
end)


net.Receive("event_eventers_update", function()
    EventersList = {}
    local data = net.ReadTable()
    for _, id in ipairs(data) do
        EventersList[id] = true
    end
end)

local fighter = {
    color1 = Color(0,120,190)
}

local eventer = {
    color1 = Color(50,200,50)
}

local mat = Material("hmcd_dmzone")

local mapsize = 7500

function MODE:RenderScreenspaceEffects()
	
    if zb.ROUND_START + 7.5 < CurTime() then return end
	
    local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(),0,1)

    surface.SetDrawColor(0,0,0,255 * fade)
    surface.DrawRect(-1,-1,ScrW() + 1,ScrH() + 1)
end

function MODE:HUDPaint()
	 
	if not lply:Alive() then return end
    if zb.ROUND_START + 8.5 < CurTime() then return end
	zb.RemoveFade()
    local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(),0,1)

    local eventname = GetGlobalString("ZB_EventName", hg.L("ui-modes.event_title"))
    draw.SimpleText("ZCity | "..eventname, "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.1, zb.ModeUI.TitleColor(fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    

    local isEventer = EventersList[LocalPlayer():SteamID()]
    local Rolename = isEventer and ML("modes-b.event_role_eventer", "Eventer") or GetGlobalString("ZB_EventRole", hg.L("ui-modes.event_player"))
    local ColorRole = isEventer and eventer.color1 or fighter.color1
    ColorRole.a = 255 * fade
    draw.SimpleText(ML("modes-b.event_you_are", "You are a %s", Rolename) , "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.5, ColorRole, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    local Objective = GetGlobalString("ZB_EventObjective","")
    local ColorObj = isEventer and eventer.color1 or fighter.color1
    ColorObj.a = 255 * fade
    zb.ModeUI.DrawObjective(Objective, ColorObj)
end

local CreateEndMenu = nil
local wonply = nil

net.Receive("event_end",function()
	local ent = net.ReadEntity()
	wonply = nil
	if IsValid(ent) then
		ent.won = true
		wonply = ent
	end
	
	roundend = CurTime()
	
    CreateEndMenu()
end)

local colGray = Color(85,85,85,255)
local colRed = Color(217,201,99)
local colRedUp = Color(207,181,59)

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

		local txt = IsValid(wonply) and hg.L("modes-a.dm_won", wonply:GetPlayerName()) or hg.L("modes-a.dm_none")
		surface.SetFont( "ZB_InterfaceMediumLarge" )
		surface.SetTextColor(col.r,col.g,col.b,col.a)
		txt = zb.ModeUI.Fit(txt, "ZB_InterfaceMediumLarge", w - 2 * (closebutton:GetWide() + 12))
		local lengthX, lengthY = surface.GetTextSize(txt)
		surface.SetTextPos((w - lengthX) / 2, ScreenScale(7))
		surface.DrawText(txt)
	end
	
	local DScrollPanel = vgui.Create("DScrollPanel", hmcdEndMenu)
	DScrollPanel:SetPos(10, 80)
	DScrollPanel:SetSize(sizeX - 20, sizeY - 90)

	for i, ply in player.Iterator() do
		if ply:Team() == TEAM_SPECTATOR then continue end
		local but = vgui.Create("DButton",DScrollPanel)
		but:SetTall(math.max(32, ScreenScale(17)))
		but:Dock(TOP)
		but:DockMargin( 8, 6, 8, -1 )
		but:SetText("")
		but.Paint = function(self,w,h)
			local col1 = (ply.won and colRed) or (ply:Alive() and colBlue) or colGray
            local col2 = (ply.won and colRedUp) or (ply:Alive() and colBlueUp) or colSpect1
			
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
    for i, ply in player.Iterator() do
		ply.won = nil
    end

    if IsValid(hmcdEndMenu) then
        hmcdEndMenu:Remove()
        hmcdEndMenu = nil
    end
end


local eventLootTable = {}



local function CreateLootPollingMenu(weight, class, selected)
    if IsValid(LootPollingMenu) then
        LootPollingMenu:Remove()
    end
    
    local serverName = GetHostName()
    local themeColor = Color(10, 10, 160)
    local accentColor = Color(40, 40, 160)
    local textColor = Color(255, 255, 255)
    
    Dynamic = 0
    LootPollingMenu = vgui.Create("ZFrame")
    LootPollingMenu:SetTitle(ML("modes-b.event_loot_manager", "Event Loot Manager"))
    local width = math.min(700, ScrW() - 10)
    local height = math.min(560, ScrH() - 10)
    local listHeight = height - 260
    LootPollingMenu:SetSize(width, height)
    LootPollingMenu:Center()
    LootPollingMenu:MakePopup()
    LootPollingMenu:SetKeyboardInputEnabled(true)
    LootPollingMenu:ShowCloseButton(true)
    
    local heading = zb.ModeUI.Fit(hg.L("ui-modes.event_settings", serverName), "ZB_InterfaceMedium", LootPollingMenu:GetWide() - 90)
    LootPollingMenu.Paint = function(self, w, h)
        
        surface.SetDrawColor(0, 0, 0, 200)
        surface.DrawRect(0, 0, w, h)
        
        surface.SetDrawColor(accentColor.r, accentColor.g, accentColor.b, 128)
        surface.DrawOutlinedRect(0, 0, w, h, 2)
        
        surface.SetFont("ZB_InterfaceMedium")
        surface.SetTextColor(textColor.r, textColor.g, textColor.b, textColor.a)
        local text = heading
        local textW, textH = surface.GetTextSize(text)
        surface.SetTextPos(w/2 - textW/2, 10)
        surface.DrawText(text)
    end
    
    local itemList = vgui.Create("DListView", LootPollingMenu)
    itemList:SetPos(20, 50)
    itemList:SetSize(width - 40, listHeight)
    itemList:SetMultiSelect(false)
    itemList:AddColumn(hg.L("ui-modes.event_weight")).Width = 80
    itemList:AddColumn(hg.L("ui-modes.event_class")).Width = 580
    
    itemList.Paint = function(self, w, h)
        surface.SetDrawColor(30, 30, 40, 200)
        surface.DrawRect(0, 0, w, h)
        
        surface.SetDrawColor(accentColor.r, accentColor.g, accentColor.b, 100)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end
    
    function LootPollingMenu:RefreshItems()
        itemList:Clear()
        
        for i, item in ipairs(eventLootTable) do
            local weight = item[1]
            local class = item[2]
            
            local line = itemList:AddLine(weight, class)
            line.ItemIndex = i
            
            line.Paint = function(self, w, h)
                if self:IsSelected() then
                    surface.SetDrawColor(themeColor.r, themeColor.g, themeColor.b, 150)
                    surface.DrawRect(0, 0, w, h)
                elseif self:IsHovered() then
                    surface.SetDrawColor(themeColor.r, themeColor.g, themeColor.b, 50)
                    surface.DrawRect(0, 0, w, h)
                else
                    if i % 2 == 0 then
                        surface.SetDrawColor(30, 30, 40, 100)
                    else
                        surface.SetDrawColor(40, 40, 50, 100)
                    end
                    surface.DrawRect(0, 0, w, h)
                end
            end
        end
    end
    
    local controlPanel = vgui.Create("DPanel", LootPollingMenu)
    controlPanel:SetPos(20, listHeight + 70)
    controlPanel:SetSize(width - 40, 70)
    controlPanel.Paint = function(self, w, h)
        surface.SetDrawColor(30, 30, 40, 200)
        surface.DrawRect(0, 0, w, h)
        
        surface.SetDrawColor(accentColor.r, accentColor.g, accentColor.b, 100)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end
    
    local weightLabel = vgui.Create("DLabel", controlPanel)
    weightLabel:SetPos(15, 10)
    weightLabel:SetText(ML("modes-b.event_loot_weight", "Weight (Chance):"))
    weightLabel:SetTextColor(textColor)
    weightLabel:SizeToContents()
    
    local weightEntry = vgui.Create("DNumberWang", controlPanel)
    weightEntry:SetPos(15, 35)
    weightEntry:SetSize(60, 25)
    weightEntry:SetMinMax(1, 100)
    weightEntry:SetValue(weight or 5)
    
    local classLabel = vgui.Create("DLabel", controlPanel)
    local classX = math.max(90, weightLabel:GetWide() + 30)
    classLabel:SetPos(classX, 10)
    classLabel:SetText(ML("modes-b.event_loot_class", "Item Class:"))
    classLabel:SetTextColor(textColor)
    classLabel:SizeToContents()
    
    local classEntry = vgui.Create("DTextEntry", controlPanel)
    classEntry:SetPos(classX, 35)
    classEntry:SetSize(470 - classX, 25)
    if class then classEntry:SetValue(class) end
    classEntry:SetPlaceholderText(hg.L("ui-modes.event_placeholder"))
    
    local addButton = vgui.Create("DButton", controlPanel)
    addButton:SetPos(480, 35)
    addButton:SetSize(100, 25)
    addButton:SetText(ML("modes-b.event_loot_add", "Add Item"))
    addButton:SetTextColor(textColor)
    addButton.Paint = function(self, w, h)
        if self:IsHovered() then
            surface.SetDrawColor(themeColor.r, themeColor.g, themeColor.b, 200)
        else
            surface.SetDrawColor(themeColor.r, themeColor.g, themeColor.b, 150)
        end
        surface.DrawRect(0, 0, w, h)
        
        surface.SetDrawColor(accentColor.r, accentColor.g, accentColor.b, 200)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end
    
    addButton.DoClick = function()
        local weight = weightEntry:GetValue()
        local class = classEntry:GetValue()
        
        if weight <= 0 or class == "" then
            notification.AddLegacy(hg.L("ui-modes.event_missing"), NOTIFY_ERROR, 3)
            return
        end
        
        net.Start("event_loot_add")
        net.WriteTable({
            weight = weight,
            class = class
        })
        net.SendToServer()
        
        surface.PlaySound("buttons/button14.wav")
    end
    
    local buttonPanel = vgui.Create("DPanel", LootPollingMenu)
    buttonPanel:SetPos(20, listHeight + 160)
    buttonPanel:SetSize(width - 40, 70)
    buttonPanel.Paint = function(self, w, h)
        surface.SetDrawColor(30, 30, 40, 200)
        surface.DrawRect(0, 0, w, h)
        
        surface.SetDrawColor(accentColor.r, accentColor.g, accentColor.b, 100)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end
    
    local createButton = function(parent, x, y, w, h, text, color, hoverColor, clickFunc)
        local btn = vgui.Create("DButton", parent)
        btn:SetPos(x, y)
        btn:SetSize(w, h)
        btn:SetText(text)
        btn:SetTextColor(textColor)
        btn.Paint = function(self, width, height)
            if self:IsHovered() then
                surface.SetDrawColor(hoverColor.r, hoverColor.g, hoverColor.b, 200)
            else
                surface.SetDrawColor(color.r, color.g, color.b, 150)
            end
            surface.DrawRect(0, 0, width, height)
            
            surface.SetDrawColor(hoverColor.r, hoverColor.g, hoverColor.b, 200)
            surface.DrawOutlinedRect(0, 0, width, height, 1)
        end
        btn.DoClick = function()
            clickFunc()
            surface.PlaySound("buttons/button14.wav")
        end
        return btn
    end
    
    local removeButton = createButton(buttonPanel, 15, 20, 140, 30, hg.L("ui-modes.event_remove"),
        Color(180, 10, 10), Color(220, 30, 30),
        function()
            local selected = itemList:GetSelectedLine()
            if not selected then return end
            
            local line = itemList:GetLine(selected)
            if not line or not line.ItemIndex then return end
            
            net.Start("event_loot_remove")
            net.WriteUInt(line.ItemIndex, 16)
            net.SendToServer()
        end
    )
    
    local resetButton = createButton(buttonPanel, 505, 20, 140, 30, hg.L("ui-modes.event_reset"),
        Color(180, 10, 10), Color(220, 30, 30),
        function()
            if not LocalPlayer():IsAdmin() and not EventersList[LocalPlayer():SteamID()] then return end
            
            Derma_Query(
                hg.L("ui-modes.event_query"),
                hg.L("ui-modes.event_confirmation"),
                hg.L("ui-modes.event_yes"), function()
                    RunConsoleCommand("zb_event_loot_reset")
                end,
                hg.L("ui-modes.event_no"), function() end
            )
        end
    )
    
    local specialButton = createButton(buttonPanel, 165, 20, 160, 30, hg.L("ui-modes.event_choose"),
        Color(80, 80, 160), Color(100, 100, 190),
        function()
            local menu = DermaMenu()
            menu:SetSkin("Default")
            
            local weaponSubMenu = menu:AddSubMenu(hg.L("ui-modes.supply_category_1"))
            weaponSubMenu:AddOption(hg.L("ui-modes.event_pistol"), function() classEntry:SetValue("weapon_hk_usp") end)
            weaponSubMenu:AddOption(hg.L("ui-modes.event_revolver"), function() classEntry:SetValue("weapon_revolver357") end)
            weaponSubMenu:AddOption("Desert Eagle", function() classEntry:SetValue("weapon_deagle") end)
            weaponSubMenu:AddOption(hg.L("ui-modes.event_shotgun"), function() classEntry:SetValue("weapon_remington870") end)
            weaponSubMenu:AddOption("MP5", function() classEntry:SetValue("weapon_mp5") end)
            weaponSubMenu:AddOption("AKM", function() classEntry:SetValue("weapon_akm") end)
            weaponSubMenu:AddOption(hg.L("ui-modes.event_sniper"), function() classEntry:SetValue("weapon_m98b") end)
            
            local meleeSubMenu = menu:AddSubMenu(hg.L("modes-a.shop_melee"))
            meleeSubMenu:AddOption(hg.L("ui-modes.event_pipe"), function() classEntry:SetValue("weapon_leadpipe") end)
            meleeSubMenu:AddOption(hg.L("ui-modes.event_crowbar"), function() classEntry:SetValue("weapon_hg_crowbar") end)
            meleeSubMenu:AddOption(hg.L("ui-modes.event_axe"), function() classEntry:SetValue("weapon_hg_axe") end)
            meleeSubMenu:AddOption(hg.L("modes-a.shop_machete"), function() classEntry:SetValue("weapon_hatchet") end)
            
            local explosiveSubMenu = menu:AddSubMenu(hg.L("ui-modes.supply_category_4"))
            explosiveSubMenu:AddOption(hg.L("ui-modes.event_molotov"), function() classEntry:SetValue("weapon_hg_molotov_tpik") end)
            explosiveSubMenu:AddOption(hg.L("ui-modes.event_grenade"), function() classEntry:SetValue("weapon_hg_f1_tpik") end)
            explosiveSubMenu:AddOption("RPG", function() classEntry:SetValue("weapon_hg_rpg") end)
            
            local armorSubMenu = menu:AddSubMenu(hg.L("ui-modes.armor"))
            armorSubMenu:AddOption(hg.L("ui-modes.event_vest"), function() classEntry:SetValue("ent_armor_vest3") end)
            armorSubMenu:AddOption(hg.L("ui-modes.event_helmet"), function() classEntry:SetValue("ent_armor_helmet1") end)
            
            local specialSubMenu = menu:AddSubMenu(hg.L("ui-modes.event_special"))
            specialSubMenu:AddOption(hg.L("ui-modes.event_random"), function() classEntry:SetValue("*ammo*") end)
            
            menu:Open()
        end
    )
    
    local healButton = createButton(buttonPanel, 335, 20, 160, 30, hg.L("modes-a.shop_medical"),
        Color(80, 160, 80), Color(100, 190, 100),
        function()
            local menu = DermaMenu()
            menu:SetSkin("Default")
            menu:AddOption(hg.L("modes-a.shop_medkit"), function() classEntry:SetValue("weapon_medkit_sh") end)
            menu:AddOption(hg.L("ui-modes.event_bandages"), function() classEntry:SetValue("weapon_bandage_sh") end)
            menu:AddOption(hg.L("modes-a.shop_painkillers"), function() classEntry:SetValue("weapon_painkillers") end)
            menu:Open()
        end
    )
    
    local infoLabel = vgui.Create("DLabel", LootPollingMenu)
    infoLabel:SetPos(0, height - 25)
    infoLabel:SetText(ML("modes-b.event_loot_autosave", "Loot table is automatically saved"))
    infoLabel:SetTextColor(Color(180, 180, 180))
    infoLabel:SizeToContents()
    infoLabel:SetX((width - infoLabel:GetWide()) / 2)
    local buttons = {removeButton, specialButton, healButton, resetButton}
    local total = 0
    for _, button in ipairs(buttons) do
        button:SetWide(button:GetContentSize() + 20)
        total = total + button:GetWide()
    end
    local extra = math.max(0, (buttonPanel:GetWide() - 60 - total) / #buttons)
    local x = 15
    for _, button in ipairs(buttons) do
        button:SetPos(x, 20)
        button:SetWide(button:GetWide() + extra)
        x = x + button:GetWide() + 10
    end
    
    LootPollingMenu:RefreshItems()
    
    if selected and itemList:GetLine(selected) then itemList:SelectItem(itemList:GetLine(selected)) end
    LootPollingMenu.RefreshLanguage = function()
        CreateLootPollingMenu(weightEntry:GetValue(), classEntry:GetValue(), itemList:GetSelectedLine())
    end
    return LootPollingMenu
end


hook.Add("HG_LanguageChanged", "EventLootLanguage", function()
    if IsValid(LootPollingMenu) and LootPollingMenu:IsVisible() then LootPollingMenu.RefreshLanguage() end
end)

net.Receive("event_loot_sync", function()
    eventLootTable = net.ReadTable()

    if IsValid(LootPollingMenu) then
        LootPollingMenu:RefreshItems()
    end
end) 

concommand.Add("zb_event_loot_menu", function(ply)
	if not ply:IsAdmin() then
		return
	end

    RunConsoleCommand("zb_event_lootpoll")
end)


net.Receive("event_loot_request", function()
    CreateLootPollingMenu()
end)
