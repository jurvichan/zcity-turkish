local PANEL = {}

local gradient_u = Material("vgui/gradient-u")

local function PaintPanel1(self,w,h)
end

local function RenderMedalBox(w,h)
    if w > h then
        surface.SetDrawColor( 0,0,0,155 )
        surface.DrawTexturedRect( (w/2 - h/2) + 5, 0+5, h, h )
        surface.SetDrawColor( 255,255,255,255 )
        surface.DrawTexturedRect( w/2 - h/2, 0, h, h )
    else
        surface.SetDrawColor( 0,0,0,155 )
        surface.DrawTexturedRect( 0+5, ( h/2 - w/2 )+5, w, w )
        surface.SetDrawColor( 255,255,255,255 )
        surface.DrawTexturedRect( 0, h/2 - w/2, w, w )
    end
end

local function PrepareLabel(label)
    label:SetContentAlignment(8)
    label:SetFont("ZB_InterfaceMedium")
    label:SetColor(color_white)
    label:SetWrap(true)
    label:SetAutoStretchVertical(true)
    label:DockMargin(0, ScreenScale(2), 0, ScreenScale(2))
end

function PANEL:Init()
    self.Player = nil

    self.PlyLabel = vgui.Create( "DLabel", self )
    self.PlyLabel:Dock( TOP )
    PrepareLabel(self.PlyLabel)

    self.MedalPanel = vgui.Create( "DPanel", self )
    self.MedalPanel:Dock( FILL )
    self.MedalPanel.Band = nil
    self.MedalPanel.Medal = nil

    function self:Paint( w, h )  
        PaintPanel1( self, w, h )
    end

    function self.MedalPanel:Paint( w, h )
        if not self.Band or not self.Medal then return end
        surface.SetMaterial( self.Band.icon )

        RenderMedalBox(w,h)

        surface.SetMaterial( self.Medal.icon )

        RenderMedalBox(w,h)
    end

    self.ExpLabel = vgui.Create( "DLabel", self )
    self.ExpLabel:Dock( BOTTOM )
    PrepareLabel(self.ExpLabel)
    zb.BindMenuLanguage(self, function(panel)
        panel:RefreshLabels()
    end)

end

function PANEL:RefreshLabels()
    local ply = self.Player
    if not IsValid(ply) then return end
    self.lastExp, self.lastSkill = ply.exp, ply.skill
    local name = ply:Nick()
    self.PlyLabel:SetText(self.accountView and name or hg.L("ui-menus.medal", name))
    self.ExpLabel:SetText(hg.L("ui-menus.xp_skill", ply.exp or 0, math.Round(ply.skill or 0, 3)))
end

function PANEL:SetPlayer(ply)
    self.Player = ply
    self.MedalPanel.Band, self.MedalPanel.Medal = ply:GetAwards()
    self:RefreshLabels()
end

function PANEL:Think()
    local ply = self.Player
    if not IsValid(ply) then return end
    if self.lastExp ~= ply.exp then
        self.MedalPanel.Band, self.MedalPanel.Medal = ply:GetAwards()
    end
    if self.lastExp ~= ply.exp or self.lastSkill ~= ply.skill then
        self:RefreshLabels()
    end
end

vgui.Register( "ZB_ExpPanel", PANEL, "DPanel" )