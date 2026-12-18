local PANEL = {}

function PANEL:Paint(w, h)
    hg.DrawBlur(self)
    if self.voteTitle then
        draw.SimpleText(self.voteTitle, "ZB_InterfaceMediumLarge", w / 2, self.titleY, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    surface.SetDrawColor(255, 0, 0, 128)
    surface.DrawOutlinedRect(0, 0, w, h, 2.5)
end

vgui.Register( "ZB_RTVMenu", PANEL, "ZFrame")