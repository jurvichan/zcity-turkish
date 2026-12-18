local function GL(key, fallback, ...)
	if hg and hg.L then return hg.L(key, ...) end
	return select("#", ...) > 0 and string.format(fallback, ...) or fallback
end

-- Values
local maps = {}
local time = 0
local votes = {}
local winmap = ""
local rtvStarted = false
local rtvEnded = false

local VoteCD = 0

-- RTV CL Functions

function zb.RTVMenu()
    system.FlashWindow()

    local RTVMenu = vgui.Create("ZB_RTVMenu")
    RTVMenu:SetSize(ScrW() / 2.0, ScrH() / 1.05)
    RTVMenu:Center()
    RTVMenu:SetTitle("")
    RTVMenu:SetBackgroundBlur(true)
    RTVMenu:ShowCloseButton(false)
    RTVMenu:SetDraggable(false)
    RTVMenu:MakePopup()
    RTVMenu:SetKeyboardInputEnabled(false)

    local gap = math.max(4, ScreenScale(3))
    local MAPSPanel = vgui.Create("DScrollPanel", RTVMenu)
    MAPSPanel:Dock(FILL)
    local randomButton
    surface.SetFont("ZB_ScrappersMedium")
    local _, rowHeight = surface.GetTextSize("Ğş")

    for k, v in ipairs(maps) do
        local MapButton = vgui.Create("ZB_RTVButton", MAPSPanel)
        MapButton:Dock(TOP)
        MapButton:DockMargin(0, gap / 2, 0, 0)
        MapButton:SetTall(math.max(rowHeight + gap, ScrH() * 0.06))
        
        if v == "random" then
            randomButton = MapButton
            MapButton.Map = "random"
            MapButton.MapIcon = Material("icon64/random.png")
            if MapButton.MapIcon:IsError() then
                MapButton.MapIcon = Material("icon64/tool.png")
            end
        else
            local name = v:match("^[^_]+_(.+)$") or v
            name = name:gsub("_", " "):gsub("^[a-z]", string.upper)
            MapButton:SetMapLabel(name)
            MapButton.Map = v
            MapButton.MapIcon = Material("maps/thumb/" .. MapButton.Map .. ".png")
            if MapButton.MapIcon:IsError() then
                MapButton.MapIcon = Material("icon64/tool.png")
            end
        end

        function MapButton:Think()
            self.Votes = votes[self.Map] or 0
            self.Win = self.Map ~= "random" and self.Map == winmap
            if self.Win and not self.disabled and self.BipCD < CurTime() then
                self:FlashWinner()
            end
        end

        function MapButton:DoClick()
            if VoteCD > CurTime() then return end
            net.Start("ZB_RockTheVote_vote")
                net.WriteString(self.Map)
            net.SendToServer()
            VoteCD = CurTime() + 1
        end
    end

    local button = vgui.Create("DButton", RTVMenu)
    button:SetFont("ZB_InterfaceMedium")
    button:SetTextColor(color_white)
    zb.BindMenuLanguage(RTVMenu, function(self)
        if IsValid(randomButton) then randomButton:SetMapLabel(GL("gm-core.rtv_random", "Random Map")) end
        button:SetText(GL("gm-core.rtv_exit", "Exit"))
        button:SizeToContentsX(gap * 2)
        button:SizeToContentsY(gap)
        surface.SetFont("ZB_InterfaceMediumLarge")
        self.voteTitle = GL("gm-core.rtv_title", "Time to Rock The Vote")
        local titleW, titleH = surface.GetTextSize(self.voteTitle)
        local stacked = titleW + 2 * (button:GetWide() + 2 * gap) > self:GetWide()
        local headerH = stacked and titleH + button:GetTall() + gap or math.max(titleH, button:GetTall())
        self.titleY = gap + (stacked and titleH or headerH) / 2
        button:SetPos(self:GetWide() - button:GetWide() - gap, gap + headerH - button:GetTall())
        MAPSPanel:DockMargin(gap, headerH + 2 * gap, gap, gap)
        self:InvalidateLayout()
    end)

    function button:Paint(w, h)
        hg.DrawBlur(self)
        surface.SetDrawColor(255, 0, 0, 128)
        surface.DrawOutlinedRect(0, 0, w, h, 2.5)
    end

    function button:DoClick()
        if IsValid(RTVMenu) then
            RTVMenu:Remove()
        end
    end
end

function zb.StartRTV()
    maps = net.ReadTable()
    time = net.ReadFloat()
    zb.RTVMenu()
    rtvStarted = true
end

net.Receive("RTVMenu", function()
    zb.RTVMenu()
end)

function zb.RTVregVote()
    votes = net.ReadTable()
end

function zb.EndRTV()
    winmap = net.ReadString()
    rtvEnded = true
end

-- NETWORKING

net.Receive("ZB_RockTheVote_start", zb.StartRTV)
net.Receive("ZB_RockTheVote_voteCLreg", zb.RTVregVote)
net.Receive("ZB_RockTheVote_end", zb.EndRTV)
