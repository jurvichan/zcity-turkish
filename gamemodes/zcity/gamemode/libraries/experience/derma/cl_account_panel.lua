local function GL(key, fallback, ...)
	if hg and hg.L then return hg.L(key, ...) end
	return select("#", ...) > 0 and string.format(fallback, ...) or fallback
end

--
local PANEL = {}

local Statics = {
    {"Kills", "gm-core.exp_kills"},
    {"Suicides", "gm-core.exp_suicides"},
    {"Deaths", "gm-core.exp_deaths"},
}

function PANEL:Init()
    self:SetSize(ScrW()/2,ScrH()*0.6)
    self:Center()
    
    self.MainInfo = vgui.Create("ZB_ExpPanel",self)
    local MInfo = self.MainInfo
    MInfo.accountView = true
    MInfo:Dock(LEFT)
    MInfo:SetSize(self:GetWide()*0.35,self:GetTall())

    self.SecInfo = vgui.Create( "DPropertySheet", self )
    local SInfo = self.SecInfo
    SInfo:Dock( FILL )

    local panel1 = vgui.Create( "DScrollPanel", SInfo )
    self.StatPanel = panel1
    function panel1:Paint() end

    local sheet = SInfo:AddSheet(GL("gm-core.exp_statistics", "Statistics"), panel1, "icon16/chart_bar.png")
    self.statLabels = {}
    local margin = math.max(3, ScreenScale(2))
    for i in ipairs(Statics) do
        local label = vgui.Create("DLabel", panel1)
        self.statLabels[i] = label
        label:Dock(TOP)
        label:DockMargin(margin, margin, margin, margin)
        label:SetFont("ZB_InterfaceMedium")
        label:SetWrap(true)
        label:SetAutoStretchVertical(true)
    end
    zb.BindMenuLanguage(self, function(panel)
        sheet.Tab:SetText(GL("gm-core.exp_statistics", "Statistics"))
        sheet.Tab:InvalidateLayout(true)
        SInfo:InvalidateLayout()
        panel:RefreshStats()
    end)
end

function PANEL:RefreshStats()
    for i, stat in ipairs(Statics) do
        local label = self.statLabels[i]
        label:SetText(GL(stat[2], stat[1]) .. ": " .. (label.value or 0))
    end
end

function PANEL:SetPlayer(ply)
    self.MainInfo:SetPlayer(ply)
    for i, stat in ipairs(Statics) do
        self.statLabels[i].value = ply:GetStatVal(stat[1], 0)
    end
    self:RefreshStats()
end

function PANEL:Udpate(ply)
    for i, stat in ipairs(Statics) do
        self.statLabels[i].value = ply.SvDB and ply.SvDB[stat[1]] or 0
    end
    self:RefreshStats()
end

local gradient_d = Material("vgui/gradient-d")

local blurMat = Material("pp/blurscreen")
local Dynamic = 0

BlurBackground = hg.DrawBlur

local function PaintFrame(self,w,h)
	BlurBackground(self)
    surface.SetDrawColor(155, 0, 0, 155)
    surface.SetMaterial(gradient_d)
    surface.DrawTexturedRect( 0, 0, w, h )

	surface.SetDrawColor( 255, 0, 0, 128)
    surface.DrawOutlinedRect( 0, 0, w, h, 2.5 )
end

function PANEL:Paint( w, h )  
    PaintFrame( self, w, h )
end

vgui.Register( "ZB_AccountFrame", PANEL, "ZFrame" )


--vgui.Create("ZB_AccountFrame"):MakePopup()