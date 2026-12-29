local PANEL = {}

function PANEL:Paint(w, h)
    hg.DrawMenuFrame(self, w, h)
    if self.voteTitle then
        draw.SimpleText(self.voteTitle, "ZB_InterfaceMediumLarge", w / 2, self.titleY, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

vgui.Register( "ZB_RTVMenu", PANEL, "ZFrame")