local greendarker = Color(3, 32, 3)
local green = Color(10, 120, 10)
local notif = 0
local gainColor = Color(0, 200, 0)

local function DrawSite(x, color, label, inside, minWidth)
	surface.SetFont("ZB_InterfaceMedium")
	local width, height = surface.GetTextSize(label)
	local detail = inside and hg.L("modes-a.on_site")
	if detail then width = math.max(width, (surface.GetTextSize(detail))) end
	width = math.max(minWidth, width + ScreenScale(5))
	height = math.max(ScreenScale(10), height + ScreenScale(1))
	if detail then
		surface.SetDrawColor(122, 0, 0, 255)
		surface.DrawRect(x - width / 2, height, width, height)
		draw.SimpleText(detail, "ZB_InterfaceMedium", x, height * 1.5, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	surface.SetDrawColor(color)
	surface.DrawRect(x - width / 2, 0, width, height)
	draw.SimpleText(label, "ZB_InterfaceMedium", x, height / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function MODE:AddHudPaint()
    local w = ScreenScale(60)
    local ply = LocalPlayer()
    local money = ply:GetNWInt("TDM_Money", 0)
    self.DisplayMoney = self.DisplayMoney or 0
    self.LastMoney = self.LastMoney or 0
    self.MoneyAnims = self.MoneyAnims or {}
    
    if !ply:Alive() then return end
    if zb.rtype == "bomb" then

        local pts = zb.ClPoints["BOMB_ZONE_A"]
        local pts2 = zb.ClPoints["BOMB_ZONE_B"]
        if not pts or #pts < 2 then
            if notif == 0 then
                ply:PrintMessage(HUD_PRINTTALK,
                hg.L("modes-a.sites_missing"))
                notif = 1
            end
        elseif pts and #pts >= 2 then
            local center = pts[2].pos - pts[1].pos
            center = center / 2
            local pos = pts[1].pos + center

            local tscr = pos:ToScreen()

            local clr = zb.Points["BOMB_ZONE_A"].Color
            
            local txt = hg.L("modes-a.site_a", math.Round(pos:Distance(ply:EyePos()) * 0.0254, 0))
			DrawSite(tscr.x, clr, txt, BombInSite(ply:EyePos(), 1), w)
        end

        if pts2 and #pts2 >= 2 then
            local center = pts2[2].pos - pts2[1].pos
            center = center / 2
            local pos = pts2[1].pos + center

            local tscr = pos:ToScreen()

            local clr = zb.Points["BOMB_ZONE_B"].Color
            
            local txt = hg.L("modes-a.site_b", math.Round(pos:Distance(ply:EyePos()) * 0.0254, 0))
			DrawSite(tscr.x, clr, txt, BombInSite(ply:EyePos(), 2), w)
        end
    elseif zb.rtype == "hostage" then
        local pts = zb.ClPoints["HOSTAGE_DELIVERY_ZONE"]
        if not pts or #pts < 2 then return end
        local center = pts[2].pos + pts[1].pos + (#pts >= 4 and (pts[3].pos + pts[4].pos) or vector_origin)
        local pos = center / #pts

        local tscr = pos:ToScreen()

        local clr = zb.Points["HOSTAGE_DELIVERY_ZONE"].Color

        local txt = hg.L("modes-a.rescue", math.Round(pos:Distance(ply:EyePos()) * 0.0254, 0))
		DrawSite(tscr.x, clr, txt, false, w * 2.3)
    end

    self.DisplayMoney = Lerp(FrameTime() * 6, self.DisplayMoney, money)

    if money > self.LastMoney then
        table.insert(self.MoneyAnims, {
            amount = money - self.LastMoney,
            startTime = CurTime(),
            life = 1
        })
    end

    self.LastMoney = money

    draw.SimpleTextOutlined("$" .. math.floor(self.DisplayMoney), "ZB_InterfaceMedium",w * 0.1, ScrH() * 0.5,green,TEXT_ALIGN_LEFT,TEXT_ALIGN_TOP,ScreenScale(0.5),greendarker)

    for k, v in ipairs(self.MoneyAnims) do
        local progress = (CurTime() - v.startTime) / 1

        if progress >= 1 then
            table.remove(self.MoneyAnims, k)
            continue
        end

        local yOffset = Lerp(progress, 0, -ScreenScale(13))
        gainColor.a = 255 * (1 - progress)

        draw.SimpleText("+" .. v.amount,"ZB_InterfaceMedium",w * 0.1,ScrH() * 0.5 + yOffset,gainColor,TEXT_ALIGN_LEFT,TEXT_ALIGN_TOP)
    end

end
