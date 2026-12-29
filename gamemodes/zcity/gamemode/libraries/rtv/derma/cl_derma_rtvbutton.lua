--
local PANEL = {}

function PANEL:Init()
    self.Map = ""
    self.Votes = 0
    self.lerp = 0
    self.BipCD = 0
    
    self.hovered = false
    self.alpha = 0
    self.setalpha = 0
    self.fitLabel = zb.MenuTextFitter("ZB_ScrappersMedium")
    self:SetFont("ZB_ScrappersMedium")
	self:SetPaintBackground(false)
	self:SetContentAlignment(5)
    self:SetTextColor(color_white)

    self.disabled = false
    self.selected = false
end


function PANEL:SetMapLabel(name)
    self.mapLabel = name
    self:SetTooltip(name)
    self:SetText(self.fitLabel(name, self:GetWide() - ScreenScale(6)))
end

function PANEL:OnSizeChanged(w)
    if self.mapLabel then
        self:SetText(self.fitLabel(self.mapLabel, w - ScreenScale(6)))
    end
end

function PANEL:Paint(w, h)
    if self.disabled then return end

    local accent = hg.MenuTheme.accent

    surface.SetDrawColor(255,255,255,255)
    surface.SetMaterial(self.MapIcon)
    surface.DrawTexturedRect(0,-w/2,w+15,w+15)

    hg.DrawBlur(self)

    surface.SetDrawColor(0, 0, 0, 50)
    surface.DrawRect(0, 0, w, h)

    if self.disabled then
        surface.SetDrawColor(255, 255, 255, 50)
    else
        surface.SetDrawColor(accent)
    end

    surface.DrawOutlinedRect(0, 0, w, h, ScreenScale(0.5))

    self.lerp = Lerp( FrameTime() * 5, self.lerp, w * (self.Votes / math.max(1, player.GetCount())) )

    surface.SetDrawColor(accent.r * 0.7, accent.g * 0.7, accent.b * 0.7, 100)
    surface.DrawRect( 0, 0, self.lerp, h )

    surface.SetDrawColor(accent.r, accent.g, accent.b, self.alpha)
    surface.DrawRect(0, 0, w, h)
end

function PANEL:FlashWinner()
    self.alpha = 255
    surface.PlaySound("buttons/blip1.wav")
    self.BipCD = CurTime() + 1
    self:CreateAnimation(0.5, {
        index = 1,
        target = {alpha = 0},
        easing = "inExpo",
        bIgnoreConfig = true
    })
end

function PANEL:OnCursorEntered()
    if self.disabled then return end
    self:CreateAnimation(0.1, {
        index = 1,
        target = {
            alpha = 155
        },
        easing = "inExpo",
        bIgnoreConfig = true
    })
    self.hovered = true
end

function PANEL:OnCursorExited()
    if self.selected then return end

    self:CreateAnimation(0.3, {
        index = 1,
        target = {
            alpha = self.setalpha
        },
        easing = "outExpo",
        bIgnoreConfig = true
    })
    self.hovered = false
end

function PANEL:SetSelected(value)
    self.selected = value
    if value then self:OnCursorEntered()
    else self:OnCursorExited() end
end

function PANEL:Disabled(bool)
    self.disabled = bool
    if bool then
        self:SetTextColor(Color(255, 255, 255, 50))
        self:SetCursor("arrow")
    else
        self:SetTextColor(color_white)
        self:SetCursor("hand")
    end
end

vgui.Register("ZB_RTVButton", PANEL, "DButton")