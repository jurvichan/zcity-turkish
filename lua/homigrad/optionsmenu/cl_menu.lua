--

local modes = {}
modes.slider = function(optiondata, panel)
    -- optiondata = {convar = "convarname",desc = "descreption", min = 123, max = 123}
    local DermaNumSlider = vgui.Create( "DNumSlider", panel )
    DermaNumSlider:Dock( TOP )
    DermaNumSlider:DockMargin(10,5,5,2.5)
    DermaNumSlider:SetText( optiondata.convar .. "\n" .. hg.L(optiondata.desc) )
    DermaNumSlider.Label:SetWrap(true)
    local layout = DermaNumSlider.PerformLayout
    function DermaNumSlider:PerformLayout(w, h)
        layout(self, w, h)
        local _, height = self.Label:GetContentSize()
        self:SetTall(math.max(32, height + 4))
    end
    DermaNumSlider:SetMin( optiondata.min )				 	
    DermaNumSlider:SetMax( optiondata.max )				
    DermaNumSlider:SetDecimals( optiondata.decimals or 0 )				
    DermaNumSlider:SetConVar( optiondata.convar )	
end
modes.switcher = function(optiondata, panel)
    -- optiondata = {convar = "convarname",desc = "descreption"}
    local DermaCheckbox = panel:Add( "DCheckBoxLabel" )
	DermaCheckbox:Dock( TOP )
    DermaCheckbox:DockMargin(10,5,10,2.5)
	DermaCheckbox:SetText( optiondata.convar .. "\n" .. hg.L(optiondata.desc) )
	DermaCheckbox:SetConVar( optiondata.convar )
	DermaCheckbox:SetValue( GetConVar(optiondata.convar):GetBool() )
    DermaCheckbox.Label:SetWrap(true)
    function DermaCheckbox:PerformLayout(w, h)
        local offset = self.Button:GetWide() + 9
        self.Label:SetWide(math.max(1, w - offset))
        self.Label:SizeToContentsY()
        self:SetTall(math.max(self.Button:GetTall(), self.Label:GetTall()))
        self.Label:SetPos(offset, 0)
        self.Button:CenterVertical()
    end
end
modes.binder = function(optiondata, panel)
    -- optiondata = {convar = "convarname",desc = "descreption"}
end

local options = {}

-- optiondata = {desc = "descreption", and mode vars}
-- desc goes through hg.L when the menu is drawn, so it can be a phrase key ("lane.some_key") or plain text
function hg.AddOptionPanel( convarname, mode, optiondata, category )
    optiondata = optiondata or {}
    category = category or "other"
    optiondata.convar = convarname

    options[category] = options[category] or {}

    options[category][convarname] = {mode, optiondata}
end

hg.AddOptionPanel( "hg_potatopc", "switcher", {desc = "core.opt_potatopc"}, "optimization" )
hg.AddOptionPanel( "hg_dynamic_mags", "switcher", {desc = "core.opt_dynamic_mags"}, "other" )
hg.AddOptionPanel( "hg_anims_draw_distance", "slider", {desc = "core.opt_anims_draw_distance",min = 0,max = 4096}, "optimization" )
hg.AddOptionPanel( "hg_attachment_draw_distance", "slider", {desc = "core.opt_attachment_draw_distance",min = 0,max = 4096}, "optimization" )
hg.AddOptionPanel( "hg_old_notificate", "switcher", {desc = "core.opt_old_notificate",min = 0,max = 4096}, "other" )
hg.AddOptionPanel( "hg_weaponshotblur_enable", "switcher", {desc = "core.opt_weaponshotblur_enable",min = 0,max = 4096}, "other" )
hg.AddOptionPanel( "hg_weaponshotblur_mul", "slider", {desc = "core.opt_weaponshotblur_mul",min = 0,max = 1,decimals = 3}, "other" )
hg.AddOptionPanel( "hg_maxsmoketrails", "slider", {desc = "core.opt_maxsmoketrails",min = 0,max = 30,decimals = 0}, "optimization" )
hg.AddOptionPanel( "hg_optimise_scopes", "slider", {desc = "core.opt_optimise_scopes",min = 0,max = 2,decimals = 0}, "optimization" )

local red = Color(75,25,25)
local redselected = Color(150,0,0)

local blurMat = Material("pp/blurscreen")
local Dynamic = 0
BlurBackground = BlurBackground or hg.DrawBlur

local optionsFrame

-- Language picker: "auto" follows the server default (hg_language), anything else is saved in hg_language_client.
local function AddLanguageOption(panel)
    local DLabel = vgui.Create( "DLabel", panel )
    DLabel:Dock(TOP)
    DLabel:DockMargin(20,5,5,2.5)
    DLabel:SetText( hg.L("core.options_language") )

    local current = GetConVar("hg_language_client")
    current = current and hg.Lang.NormalizeCode(current:GetString()) or "auto"

    local DComboBox = vgui.Create( "DComboBox", panel )
    DComboBox:Dock(TOP)
    DComboBox:DockMargin(10,5,10,2.5)
    DComboBox:SetTall(22)
    DComboBox:SetSortItems(false)
    DComboBox:AddChoice( hg.L("core.language_auto", hg.Lang.GetName(hg.Lang.GetServer())), "auto", current == "auto" )

    for _, code in ipairs(hg.Lang.GetLanguages()) do
        DComboBox:AddChoice( hg.Lang.GetName(code) .. " (" .. code .. ")", code, current == code )
    end

    function DComboBox:OnSelect(index, value, code)
        hg.Lang.Set(code)
    end
end

local function CreateOptionsMenu(posX, posY)
    local sizeX = math.min(ScrW() * 0.95, math.max(420, ScrW() / 3.2))
    local sizeY = math.min(ScrH() * 0.95, math.max(260, ScrH() / 2.2))
	posX,posY = posX or ScrW() / 2 - sizeX / 2, posY or ScrH() / 2 - sizeY / 2

    local MainFrame = vgui.Create("ZFrame") -- The name of the panel we don't have to parent it.
    optionsFrame = MainFrame
    MainFrame:SetPos( posX, posY ) -- Set the position to 100x by 100y. 
    MainFrame:SetSize( sizeX, sizeY ) -- Set the size to 300x by 200y.
    MainFrame:SetTitle( hg.L("core.options_title") ) -- Set the title in the top left to "Derma Frame".
    MainFrame:MakePopup() -- Makes your mouse be able to move around.
    //function MainFrame:Paint( w, h )
    //    draw.RoundedBox( 0, 2.5, 2.5, w-5, h-5, Color( 0, 0, 0, 140) )
    //    BlurBackground(MainFrame)
    //    surface.SetDrawColor( 255, 0, 0, 128)
    //    surface.DrawOutlinedRect( 0, 0, w, h, 2.5 )
    //end

    local DScrollPanel = vgui.Create("DScrollPanel", MainFrame)
    local inset = math.max(5, math.Round(ScreenScale(10 / 3)))
    local top = math.max(30, math.Round(ScreenScaleH(50 / 3)))
    DScrollPanel:SetPos(inset, top)
    DScrollPanel:SetSize(sizeX - inset * 2, sizeY - top - inset)
	--function DScrollPanel:Paint( w, h )
	--	BlurBackground(self)
--
	--	surface.SetDrawColor( 255, 0, 0, 128)
    --    surface.DrawOutlinedRect( 0, 0, w, h, 2.5 )
	--end

    AddLanguageOption(DScrollPanel)

    local DLabel = vgui.Create( "DLabel", DScrollPanel )
    DLabel:Dock(TOP)
    DLabel:DockMargin(20,15,5,2.5)
    DLabel:SetText( hg.L("core.options_optimization") )

    for k,v in pairs(options["optimization"]) do
       
        modes[v[1]](v[2],DScrollPanel)
    end
    
    local DLabel = vgui.Create( "DLabel", DScrollPanel )
    DLabel:Dock(TOP)
    DLabel:DockMargin(20,15,5,2.5)
    DLabel:SetText( hg.L("core.options_other") )

    for k,v in pairs(options["other"]) do
       
        modes[v[1]](v[2],DScrollPanel)
    end
end

-- Rebuild an open options menu in the new language, at the same position.
hook.Add("HG_LanguageChanged", "HGOptionsMenu", function()
    timer.Simple(0, function()
        if not IsValid(optionsFrame) then return end

        local x, y = optionsFrame:GetPos()
        optionsFrame:Remove()
        CreateOptionsMenu(x, y)
    end)
end)

if concommand.GetTable()["hg_options"] then return end
options_old = {}

concommand.Add("hg_options",function()
    CreateOptionsMenu()
end)
