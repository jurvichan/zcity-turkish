local function ML(k, fb, ...)
    if hg and hg.L then
        local r = hg.L(k, ...)
        if r and r ~= k then return r end
    end
    if select("#", ...) > 0 then return string.format(fb, ...) end
    return fb
end

MODE.name = "defense"

local MODE = MODE


local highlightNPCs = {}


net.Receive("npc_defense_start",function()
    surface.PlaySound("csgo_round.wav")
end)

local teams = {
	[1] = {
		objective = "ui-modes.defense_objective",
		name = "a Refugee",
		color1 = Color(240,109,1),
		color2 = Color(190,95,0)
	},
}

function MODE:RenderScreenspaceEffects()
    if zb.ROUND_START + 7.5 < CurTime() then return end
    local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1)

    surface.SetDrawzb.ModeUI.LocationColor(fade)
    surface.DrawRect(-1, -1, ScrW() + 1, ScrH() + 1)
end

local NextWave_Time = 0

net.Receive("npc_defense_newwave", function()
	local time = net.ReadFloat()
	NextWave_Time = time
end)

local timePos = 0

local defenseColors = {
    wave = Color(87, 146, 255),
    menu = Color(30, 30, 30, 220),
    title = Color(230, 230, 230),
    subtitle = Color(200, 200, 200),
    white = Color(255, 255, 255),
    urgent = Color(255, 50, 50),
    warn = Color(255, 200, 50),
    panel = Color(40, 40, 40, 180),
    standard = Color(50, 100, 200, 150),
    body = Color(220, 220, 220),
    extended = Color(200, 100, 50, 150),
    zombie = Color(50, 200, 50, 150),
    disabled = Color(20, 20, 20, 220),
    normal = Color(30, 30, 30, 200),
    outline = Color(70, 70, 70, 100),
    dark = Color(40, 40, 40, 100),
    light = Color(50, 50, 50, 100),
    warning = Color(255, 70, 70),
    muted = Color(150, 150, 150),
    dim = Color(120, 120, 120),
    inactive = Color(15, 15, 15, 160),
    detail = Color(20, 20, 20, 160),
    faint = Color(130, 130, 130),
    notice = Color(255, 100, 100),
    standardResult = Color(50, 150, 255),
    extendedResult = Color(255, 150, 50),
    zombieResult = Color(50, 255, 50),
}
local roleLabels = {
    Commander = "ui-modes.defense_commander",
    Medic = "ui-modes.defense_medic",
    Engineer = "ui-modes.defense_engineer",
    Soldier = "ui-modes.defense_soldier",
    Refugee = "ui-modes.defense_refugee",
}

function MODE:HUDPaint()
	if NextWave_Time > CurTime() - 5 then
		timePos = Lerp( FrameTime()*5, timePos, 1-math.min((NextWave_Time - CurTime())/1,1) )
		local time = string.FormattedTime(NextWave_Time - CurTime())
		time.s = (time.s < 10 and "0" or "")..time.s
		time.m = (time.m < 10 and "0" or "")..time.m
		draw.SimpleText( ML("modes-b.defense_next_wave", "Next wave in %s:%s", time.m, time.s), "ZB_HomicideMedium", sw * 0.5, sh * (0.9 + timePos), defenseColors.wave, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

    if zb.ROUND_START + 8.5 < CurTime() then return end
	 
	if not lply:Alive() then return end
    local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)
	local team_ = lply:Team()
    draw.SimpleText(hg.L("ui-modes.defense_title"), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.1, zb.ModeUI.TitleColor(fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	
    local playerRole = lply:GetNWString("PlayerRole", "Refugee") 
    if not teams[team_] then return end
    local roleColor = teams[team_].color1
    roleColor.a = 255 * fade
    draw.SimpleText(ML("modes-b.defense_you_are", "You are a %s", roleLabels[playerRole] and hg.L(roleLabels[playerRole]) or playerRole), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.5, roleColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    local objective = hg.L(teams[team_].objective)
    local objectiveColor = teams[team_].color2
    objectiveColor.a = 255 * fade
    zb.ModeUI.DrawObjective(objective, objectiveColor)

	if hg.PluvTown.Active then
		surface.SetMaterial(hg.PluvTown.PluvMadness)
		surface.SetDrawColor(255, 255, 255, math.random(175, 255) * fade / 2)
		surface.DrawTexturedRect(sw * 0.25, sh * 0.44 - ScreenScale(15), sw / 2, ScreenScale(30))

		draw.SimpleText(hg.L("modes-a.pluvtown"), "ZB_ScrappersLarge", sw / 2, sh * 0.44 - ScreenScale(2), zb.ModeUI.LocationColor(fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end


net.Receive("defense_highlight_last_npcs", function()
    local npcs = net.ReadTable()
    highlightNPCs = {}
    
    for _, entIndex in ipairs(npcs) do
        local ent = Entity(entIndex)
        if IsValid(ent) then
            highlightNPCs[entIndex] = ent
        end
    end
end)



hook.Add("SetupOutlines", "HighlightLastNPCs", function(outline_Add)

    for entIndex, npc in pairs(highlightNPCs) do
        if not IsValid(npc) then
            highlightNPCs[entIndex] = nil
            continue
        end
        
        outline_Add(npc, defenseColors.urgent, OUTLINE_MODE_BOTH)
    end
end)



local currentMusic

local function StopCurrentMusic()
    if currentMusic then
        currentMusic:Stop()
        currentMusic = nil
    end
end

local CreateEndMenu

net.Receive("npc_defense_roundend",function()
    CreateEndMenu()
    StopCurrentMusic()
end)

local colGray = Color(85,85,85,255)
local colRed = Color(130,10,10)
local colRedUp = Color(160,30,30)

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

		surface.SetFont( "ZB_InterfaceMediumLarge" )
		surface.SetTextColor(col.r,col.g,col.b,col.a)
		local lengthX, lengthY = surface.GetTextSize(hg.L("modes-a.players"))
		surface.SetTextPos(w / 2 - lengthX/2,20)
		surface.DrawText(hg.L("modes-a.players"))
	end

	local DScrollPanel = vgui.Create("DScrollPanel", hmcdEndMenu)
	DScrollPanel:SetPos(10, 80)
	DScrollPanel:SetSize(sizeX - 20, sizeY - 90)

	for i,ply in player.Iterator() do
		if ply:Team() == TEAM_SPECTATOR then continue end
		local but = vgui.Create("DButton",DScrollPanel)
		but:SetTall(math.max(32, ScreenScale(17)))
		but:Dock(TOP)
		but:DockMargin( 8, 6, 8, -1 )
		but:SetText("")
		but.Paint = function(self,w,h)
            if not IsValid(ply) then return end
            local col1 = (ply:Alive() and colRed) or colGray
            local col2 = (ply:Alive() and colRedUp) or colSpect1
			surface.SetDrawColor(col1.r,col1.g,col1.b,col1.a)
			surface.DrawRect(0,0,w,h)
			surface.SetDrawColor(col2.r,col2.g,col2.b,col2.a)
			surface.DrawRect(0,h/2,w,h/2)

            zb.ModeUI.DrawPlayerResult(self, w, h, ply)
		end

		function but:DoClick()
			if ply:IsBot() then chat.AddText(Color(255,0,0), hg.L("modes-a.bot_profile")) return end
			gui.OpenURL("https://steamcommunity.com/profiles/"..ply:SteamID64())
		end

		DScrollPanel:AddItem(but)
	end

	return true
end

function MODE:RoundStart()
    if IsValid(hmcdEndMenu) then
        hmcdEndMenu:Remove()
        hmcdEndMenu = nil
    end
end


function createSupportMenu()
    local frame = vgui.Create("ZFrame")
    frame:SetSize(400, 200)
    frame:Center()
    frame:SetTitle(ML("modes-b.defense_order_prompt", "What do you want to order?"))
    frame:SetVisible(true)
    frame:SetDraggable(true)
    frame:ShowCloseButton(true)
    frame:MakePopup()

    local function createButton(text, command)
        local button = vgui.Create("DButton", frame)
        button:SetText(text)
        button:SetSize(100, 30)
        button.DoClick = function()
            net.Start("RequestSupport")
            net.WriteString(command)
            net.SendToServer()
            frame:Close()
        end
        return button
    end

    local armorButton = createButton("", "Armor")
    local medsButton = createButton("", "Medications")
    local ammoButton = createButton("", "Ammunition")
    local function RefreshSupport()
        frame:SetTitle(hg.L("modes-b.defense_order_prompt"))
        armorButton:SetText(hg.L("ui-modes.armor"))
        medsButton:SetText(hg.L("ui-modes.meds"))
        ammoButton:SetText(hg.L("ui-modes.ammo"))
        local width = 0
        for _, button in ipairs(frame.supportButtons) do
            button:SetWide(button:GetContentSize() + ScreenScale(6))
            width = width + button:GetWide()
        end
        frame:SetWide(math.max(400, width + ScreenScale(12)))
        frame:Center()
        local x = (frame:GetWide() - width) / 2
        for _, button in ipairs(frame.supportButtons) do
            button:SetPos(x, frame:GetTall() / 4)
            x = x + button:GetWide()
        end
    end
    frame.supportButtons = {armorButton, medsButton, ammoButton}
    RefreshSupport()
    hook.Add("HG_LanguageChanged", frame, RefreshSupport)
end


hook.Add("radialOptions", "CommanderSupportOptions", function()
    local ply = LocalPlayer()
    local organism = ply.organism or {}

    if ply:GetNWString("PlayerRole") == "Commander" and not organism.otrub then
        local tbl = {createSupportMenu, hg.L("ui-modes.support")}
        hg.radialOptions[#hg.radialOptions + 1] = tbl
    end
end)

local currentMusic
local fadeDuration = 2  
local fadeInterval = 0.1  

local musicConvar = CreateConVar("cl_wavemusic", "1", FCVAR_ARCHIVE, "Toggle music during enemy waves.")

local function FadeOutMusic(music, duration, interval)
    if not IsValid(music) then return end
    
    local volume = music:GetVolume()
    local steps = duration / interval
    local stepDecrease = volume / steps

    timer.Create("MusicFadeOut", interval, steps, function()
        if not IsValid(music) then 
            timer.Remove("MusicFadeOut")
            return 
        end
        
        volume = volume - stepDecrease
        if volume <= 0 then
            music:Stop()
            timer.Remove("MusicFadeOut")
        else
            music:SetVolume(volume)
        end
    end)
end

local function StopCurrentMusic(fade)
    if currentMusic then
        if fade then
            FadeOutMusic(currentMusic, fadeDuration, fadeInterval)
        else
            currentMusic:Stop()
        end
        currentMusic = nil
    end
end

local function PlayMusic(musicFile)
    sound.PlayFile("sound/" .. musicFile, "", function(station)
        if IsValid(station) then
            currentMusic = station

            local musicVolume = GetConVar("snd_musicvolume"):GetFloat()
            currentMusic:SetVolume(musicVolume * 0.5)

            station:Play()
            station:EnableLooping(true)
        end
    end)
end

net.Receive("StartWaveMusic", function()
    local musicFile = net.ReadString()

    game.RemoveRagdolls()

    StopCurrentMusic(true) 

    if musicConvar:GetBool() then
        PlayMusic(musicFile)
    end
end)

net.Receive("StopWaveMusic", function()
    StopCurrentMusic(true)  
end)

cvars.AddChangeCallback("cl_wavemusic", function(convar_name, old_value, new_value)
    if tonumber(new_value) == 0 then
        StopCurrentMusic(true)  
    elseif tonumber(new_value) == 1 then
        
    end
end)

cvars.AddChangeCallback("snd_musicvolume", function(convar_name, old_value, new_value)
    if IsValid(currentMusic) then
        local newVolume = tonumber(new_value) * 0.5  
        currentMusic:SetVolume(newVolume)
    end
end)

local voteEndTime = 0
local selectedMode = nil
local voteMenu = nil
local currentSubMode = nil
local showSelectedMode = false
local selectedModeDisplayTime = 0
local selectedModeDisplayDuration = 5
local voteResults = {}
local totalVotes = 0

local function CreateVoteFonts()
    surface.CreateFont("Defense_Title", {
        extended = true,
        font = "Roboto",
        size = 32,
        weight = 700,
        antialias = true,
        shadow = true
    })
    
    surface.CreateFont("Defense_Subtitle", {
        extended = true,
        font = "Roboto",
        size = 22,
        weight = 500,
        antialias = true
    })
    
    surface.CreateFont("Defense_Button", {
        extended = true,
        font = "Roboto",
        size = 24,
        weight = 600,
        antialias = true
    })
    
    surface.CreateFont("Defense_Description", {
        extended = true,
        font = "Roboto",
        size = 18,
        weight = 400,
        antialias = true
    })
    
    surface.CreateFont("Defense_SmallText", {
        extended = true,
        font = "Roboto",
        size = 16,
        weight = 400,
        antialias = true
    })
    
    surface.CreateFont("Defense_Stats", {
        extended = true,
        font = "Roboto",
        size = 16,
        weight = 500,
        antialias = true
    })
    
    surface.CreateFont("Defense_Timer", {
        extended = true,
        font = "Roboto",
        size = 26,
        weight = 700,
        antialias = true,
        shadow = true
    })
end


CreateVoteFonts()

local function DrawBackgroundBlur()
    local x, y = 0, 0
    local scrW, scrH = ScrW(), ScrH()
    
    surface.SetDrawColor(0, 0, 0, 150)
    surface.SetMaterial(blurMat)
    
    for i = 1, 5 do
        blurMat:SetFloat("$blur", (i / 3) * 4)
        blurMat:Recompute()
        render.UpdateScreenEffectTexture()
        surface.DrawTexturedRect(x * -1, y * -1, scrW, scrH)
    end

    surface.SetDrawColor(0, 0, 0, 180)
    surface.DrawRect(0, 0, scrW, scrH)
end

local function CreateVoteMenu()
    if IsValid(voteMenu) then 
        voteMenu:Remove() 
    end

    local blurPanel = vgui.Create("DPanel")
    blurPanel:SetSize(ScrW(), ScrH())
    blurPanel:SetPos(0, 0)
    blurPanel:SetZPos(-100)
    blurPanel.Paint = function(self, w, h)
        DrawBackgroundBlur()
    end

    voteMenu = vgui.Create("ZFrame")
    voteMenu:SetSize(math.min(950, ScrW() * 0.96), math.min(880, ScrH() * 0.96))
    voteMenu:Center()
    voteMenu:SetTitle("")
    voteMenu:SetDraggable(false)
    voteMenu:ShowCloseButton(false)
    voteMenu:MakePopup()
    

    voteMenu.OnRemove = function()
        if IsValid(blurPanel) then
            blurPanel:Remove()
        end
    end

    local gradientDown = Material("gui/gradient_down")
    local gradientUp = Material("gui/gradient_up")
    
    voteMenu.Paint = function(self, w, h)

        draw.RoundedBox(8, 0, 0, w, h, defenseColors.menu)
        


        surface.SetDrawColor(40, 40, 40, 230)
        surface.DrawRect(0, 0, w, 80)
        
        surface.SetDrawColor(50, 50, 50, 100)
        surface.SetMaterial(gradientDown)
        surface.DrawTexturedRect(0, 0, w, 80)

        surface.SetDrawColor(70, 70, 70, 150)
        surface.DrawLine(50, 80, w - 50, 80)
        

        surface.SetDrawColor(40, 40, 40, 230)
        surface.DrawRect(0, h - 150, w, 150) 
        
        surface.SetDrawColor(60, 60, 60, 100)
        surface.SetMaterial(gradientUp)
        surface.DrawTexturedRect(0, h - 150, w, 150)
        

        surface.SetDrawColor(70, 70, 70, 150)
        surface.DrawLine(50, h - 150, w - 50, h - 150)
        

        draw.SimpleText(ML("modes-b.defense_vote_title", "SELECT GAME MODE"), "Defense_Title", w / 2, 28, defenseColors.title, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(ML("modes-b.defense_vote_subtitle", "Vote for the current round mode"), "Defense_Subtitle", w / 2, 55, defenseColors.subtitle, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    

    local timerPanel = vgui.Create("DPanel", voteMenu)
    timerPanel:SetSize(180, 50)
    timerPanel:SetPos((voteMenu:GetWide() - timerPanel:GetWide()) / 2, voteMenu:GetTall() - 140)
    timerPanel.Paint = function(self, w, h)
        local timeLeft = math.ceil(voteEndTime - CurTime())
        local timeColor = defenseColors.white

        if timeLeft <= 10 then
            timeColor = defenseColors.urgent
        elseif timeLeft <= 20 then
            timeColor = defenseColors.warn
        end
        
        draw.RoundedBox(6, 0, 0, w, h, defenseColors.panel)
        draw.SimpleText(ML("modes-b.defense_vote_time_left", "TIME LEFT:"), "Defense_Stats", w / 2, 12, defenseColors.subtitle, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(ML("modes-b.defense_vote_sec", "%s SEC", timeLeft), "Defense_Timer", w / 2, 32, timeColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    

    local voteStatsPanel = vgui.Create("DPanel", voteMenu)
    voteStatsPanel:SetSize(math.min(870, voteMenu:GetWide() - 20), 70)
    voteStatsPanel:SetPos((voteMenu:GetWide() - voteStatsPanel:GetWide()) / 2, voteMenu:GetTall() - 80)
    voteStatsPanel.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, defenseColors.panel)
        
        local standardPercent = totalVotes > 0 and math.floor((voteResults[1] or 0) / totalVotes * 100) or 0
        local extendedPercent = totalVotes > 0 and math.floor((voteResults[2] or 0) / totalVotes * 100) or 0
        local zombiePercent = totalVotes > 0 and math.floor((voteResults[3] or 0) / totalVotes * 100) or 0
        

        draw.SimpleText(ML("modes-b.defense_vote_stats", "Vote Statistics:"), "Defense_Stats", 20, 11, defenseColors.subtitle, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText(ML("modes-b.defense_vote_total", "Total votes: %s", totalVotes), "Defense_Stats", w - 20, 11, defenseColors.subtitle, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        

        draw.RoundedBox(5, w * 0.16, 22, w * 0.22, 42, defenseColors.standard)
        draw.SimpleText(ML("modes-b.defense_vote_standard", "Standard: %s%%", standardPercent), "Defense_Stats", w * 0.27, 34, defenseColors.white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(ML("modes-b.defense_vote_count", "(%s votes)", (voteResults[1] or 0)), "Defense_SmallText", w * 0.27, 51, defenseColors.body, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        

        draw.RoundedBox(5, w * 0.39, 22, w * 0.22, 42, defenseColors.extended)
        draw.SimpleText(ML("modes-b.defense_vote_extended", "Extended: %s%%", extendedPercent), "Defense_Stats", w * 0.5, 34, defenseColors.white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(ML("modes-b.defense_vote_count", "(%s votes)", (voteResults[2] or 0)), "Defense_SmallText", w * 0.5, 51, defenseColors.body, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        

        draw.RoundedBox(5, w * 0.62, 22, w * 0.22, 42, defenseColors.zombie)
        draw.SimpleText(ML("modes-b.defense_vote_zombie", "Zombie: %s%%", zombiePercent), "Defense_Stats", w * 0.73, 34, defenseColors.white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(ML("modes-b.defense_vote_count", "(%s votes)", (voteResults[3] or 0)), "Defense_SmallText", w * 0.73, 51, defenseColors.body, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    

    voteMenu.Think = function()
        if CurTime() >= voteEndTime then
            if IsValid(voteMenu) then voteMenu:Remove() end
            return
        end
    end
    
    local modeDescriptions = {
        [1] = {
            title = ML("modes-b.defense_mode_standard", "Standard Mode"),
            shortDesc = ML("modes-b.defense_desc_standard", "Classic 6 waves of combine attacks"),
            longDesc = hg.L("ui-modes.vote_detail_1"),
            color = Color(50, 100, 200),
            features = {
                hg.L("ui-modes.vote_detail_2"),
                hg.L("ui-modes.vote_detail_3"),
                hg.L("ui-modes.vote_detail_4"),
                hg.L("ui-modes.vote_detail_5")
            }
        },
        [2] = {
            title = ML("modes-b.defense_mode_extended", "Extended Mode"),
            shortDesc = ML("modes-b.defense_desc_extended", "12 waves with bosses and special enemies"),
            longDesc = hg.L("ui-modes.vote_detail_6"),
            color = Color(200, 100, 50),
            features = {
                hg.L("ui-modes.vote_detail_7"),
                hg.L("ui-modes.vote_detail_8"),
                hg.L("ui-modes.vote_detail_9"),
                hg.L("ui-modes.vote_detail_10")
            }
        },
        [3] = {
            title = ML("modes-b.defense_mode_zombie", "Zombie Mode"),
            shortDesc = ML("modes-b.defense_desc_zombie", "6 waves of zombie apocalypse"),
            longDesc = hg.L("ui-modes.vote_detail_11"),
            color = Color(50, 200, 50),
            features = {
                hg.L("ui-modes.vote_detail_12"),
                hg.L("ui-modes.vote_detail_13"),
                hg.L("ui-modes.vote_detail_14")
            }
        }
    }
    

    local choices = vgui.Create("DScrollPanel", voteMenu)
    choices:SetPos(0, 85)
    choices:SetSize(voteMenu:GetWide(), voteMenu:GetTall() - 240)
    local cardWidth = math.min(750, choices:GetWide() - 40)
    local cardX = (choices:GetWide() - cardWidth) / 2
    local yPos = 5
    local function CreateModeButton(index)
        local button = vgui.Create("DButton", choices)
        button:SetSize(cardWidth, 80)
        button:SetPos(cardX, yPos)
        button:SetText("")
        button.Color = modeDescriptions[index].color
        button.HoverFrac = 0
        button.SelectedFrac = 0
        
  
        local isDisabled = false
        
        local baseColor = modeDescriptions[index].color
        local border = ColorAlpha(baseColor, 100)
        local gradient = Color(baseColor.r * 0.5, baseColor.g * 0.5, baseColor.b * 0.5)
        local selected = Color(255, 255, 255)
        button.Paint = function(self, w, h)
            if not isDisabled then
                self.HoverFrac = Lerp(FrameTime() * 10, self.HoverFrac, self:IsHovered() and 1 or 0)
                self.SelectedFrac = Lerp(FrameTime() * 8, self.SelectedFrac, selectedMode == index and 1 or 0)
            else
                self.HoverFrac = 0
                self.SelectedFrac = 0
            end
            

            gradient.a = 100 * self.SelectedFrac
            selected.a = 255 * self.SelectedFrac
            if isDisabled then
                draw.RoundedBox(6, 0, 0, w, h, defenseColors.disabled)
            else
                draw.RoundedBox(6, 0, 0, w, h, defenseColors.normal)
            end
            
            local borderColor
            if isDisabled then
                borderColor = defenseColors.outline
            else
                border.a = 100 + 100 * math.max(self.HoverFrac, self.SelectedFrac)
                borderColor = border
            end
            
            surface.SetDrawColor(borderColor)
            surface.DrawOutlinedRect(0, 0, w, h, 2)
            

            local gradientColor
            if isDisabled then
                gradientColor = defenseColors.dark
            else
                gradientColor = self.SelectedFrac > 0 and gradient or defenseColors.light
            end
                
            surface.SetDrawColor(gradientColor)
            surface.SetMaterial(gradientDown)
            surface.DrawTexturedRect(0, 0, w, h)
            

            local percent = totalVotes > 0 and math.floor((voteResults[index] or 0) / totalVotes * 100) or 0
            
            if isDisabled then
                draw.RoundedBox(4, w - 180, 10, 170, 30, defenseColors.panel)
                draw.SimpleText(ML("modes-b.defense_vote_in_dev", "IN DEVELOPMENT"), "Defense_Stats", w - 95, 25, defenseColors.warning, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            else
                draw.RoundedBox(4, w - 70, 10, 60, 30, defenseColors.panel)
                draw.SimpleText(percent .. "%", "Defense_Stats", w - 40, 25, defenseColors.white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            
            local textColor = isDisabled and defenseColors.muted or defenseColors.white
            draw.SimpleText(modeDescriptions[index].title, "Defense_Button", 20, 22, textColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(modeDescriptions[index].shortDesc, "Defense_SmallText", 20, 50, isDisabled and defenseColors.dim or defenseColors.subtitle, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            

            if self.SelectedFrac > 0 and not isDisabled then
                draw.SimpleText(ML("modes-b.defense_vote_selected", "SELECTED"), "Defense_SmallText", w - 120, 50, selected, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end
        
        button.DoClick = function()
            if isDisabled then
                surface.PlaySound("buttons/button10.wav")
                return
            end
            
            local previousSelection = selectedMode
            selectedMode = index
            
            if previousSelection ~= selectedMode then
                surface.PlaySound("ui/buttonclick.wav")
                

                net.Start("defense_change_vote")
                net.WriteInt(previousSelection or 0, 4) 
                net.WriteInt(selectedMode, 4) 
                net.SendToServer()
            end
        end
        

        local descPanel = vgui.Create("DPanel", choices)
        local description, descHeight = zb.ModeUI.Wrap(modeDescriptions[index].longDesc, "Defense_Description", cardWidth - 30)
        local features = {}
        local columnWidth = (cardWidth - 45) / 2
        local y = descHeight + 18
        local rowHeight = 0
        for i, feature in ipairs(modeDescriptions[index].features) do
            local col = (i - 1) % 2
            local label, height = zb.ModeUI.Wrap(feature, "Defense_SmallText", columnWidth)
            features[i] = {text = label, x = 15 + col * (columnWidth + 15), y = y}
            rowHeight = math.max(rowHeight, height)
            if col == 1 then
                y, rowHeight = y + rowHeight + 3, 0
            end
        end
        descPanel:SetSize(cardWidth, math.max(110, y + rowHeight + (isDisabled and 32 or 10)))
        descPanel:SetPos(cardX, yPos + 85)
        yPos = yPos + 95 + descPanel:GetTall()
        descPanel.Paint = function(self, w, h)

            local bgColor = isDisabled and defenseColors.inactive or defenseColors.detail
            draw.RoundedBox(6, 0, 0, w, h, bgColor)

            local textColor = isDisabled and defenseColors.muted or defenseColors.body
            draw.DrawText(description, "Defense_Description", 15, 10, textColor, TEXT_ALIGN_LEFT)
            

            local featureColor = isDisabled and defenseColors.faint or defenseColors.subtitle
            for _, feature in ipairs(features) do
                draw.DrawText(feature.text, "Defense_SmallText", feature.x, feature.y, featureColor, TEXT_ALIGN_LEFT)
            end

            if isDisabled then
                draw.SimpleText(ML("modes-b.defense_vote_dev_note", "This mode is currently under development and will be available soon!"), 
                               "Defense_SmallText", w/2, h-20, defenseColors.notice, TEXT_ALIGN_CENTER)
            end
        end
        
        return button
    end

    for i = 1, 3 do CreateModeButton(i) end
end

hook.Add("HG_LanguageChanged", "DefenseVoteLanguage", function()
    if IsValid(voteMenu) then CreateVoteMenu() end
end)

net.Receive("defense_start_vote", function()
    voteEndTime = net.ReadFloat()
    selectedMode = nil
    voteResults = {0, 0, 0}
    totalVotes = 0
    CreateVoteMenu()
end)

net.Receive("defense_vote_update", function()
    voteResults = net.ReadTable()
    totalVotes = 0
    for _, votes in pairs(voteResults) do
        totalVotes = totalVotes + votes
    end
end)

net.Receive("defense_vote_result", function()
    currentSubMode = net.ReadString()
    voteResults = net.ReadTable()
    
    if IsValid(voteMenu) then
        voteMenu:Remove()
    end
    
    surface.PlaySound("buttons/button14.wav")
end)

net.Receive("defense_show_selected_mode", function()
    local mode = net.ReadString()
    currentSubMode = mode
    showSelectedMode = true
    selectedModeDisplayTime = CurTime()
    
    if mode == "ZOMBIE" then
        surface.PlaySound("npc/zombie/zombie_alert1.wav")
    elseif mode == "EXTENDED" then
        surface.PlaySound("ambient/alarms/klaxon1.wav")
    else
        surface.PlaySound("buttons/combine_button1.wav")
    end
end)

local descriptionColor = Color(255, 255, 255)
local originalHUDPaint = MODE.HUDPaint
MODE.HUDPaint = function(self)
    if originalHUDPaint then
        originalHUDPaint(self)
    end
    
    if showSelectedMode and CurTime() - selectedModeDisplayTime < selectedModeDisplayDuration then
        local alpha = 255
        if CurTime() - selectedModeDisplayTime > selectedModeDisplayDuration - 1 then
            alpha = 255 * (1 - (CurTime() - (selectedModeDisplayTime + selectedModeDisplayDuration - 1)))
        end
        
        local modeName = hg.L("modes-a.unknown")
        local modeColor = descriptionColor
        local description = ""
        
        if currentSubMode == "STANDARD" then
            modeName = ML("modes-b.defense_mode_standard", "Standard Mode")
            modeColor = defenseColors.standardResult
            description = ML("modes-b.defense_desc_standard", "Classic 6 waves of combine attacks")
        elseif currentSubMode == "EXTENDED" then
            modeName = ML("modes-b.defense_mode_extended", "Extended Mode")
            modeColor = defenseColors.extendedResult
            description = ML("modes-b.defense_desc_extended", "12 waves with bosses and special enemies")
        elseif currentSubMode == "ZOMBIE" then
            modeName = ML("modes-b.defense_mode_zombie", "Zombie Mode")
            modeColor = defenseColors.zombieResult
            description = ML("modes-b.defense_desc_zombie", "6 waves of zombie apocalypse")
        end
        
        modeColor.a = alpha
        descriptionColor.a = alpha
        
        local text = ML("modes-b.defense_selected_mode", "Selected mode: %s", modeName)
        
        draw.SimpleText(text, "Defense_Title", ScrW() * 0.5, ScrH() * 0.3, modeColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(description, "Defense_Subtitle", ScrW() * 0.5, ScrH() * 0.35, descriptionColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    
    if showSelectedMode and CurTime() - selectedModeDisplayTime >= selectedModeDisplayDuration then
        showSelectedMode = false
    end
end




hook.Remove("radialOptions", "CommanderSupportOptions")

net.Receive("defense_submit_vote", function(len, ply)
    if not IsValid(ply) then return end
    
    local vote = net.ReadInt(4)
    if vote < 1 or vote > 3 then return end
    
    local MODE = CurrentRound()
    if not MODE or MODE.name ~= "defense" or not MODE.VoteInProgress then return end
    
    if not ply.HasVoted then
        MODE.VoteResults[vote] = MODE.VoteResults[vote] + 1
        ply.HasVoted = vote 
        
        net.Start("defense_vote_update")
        net.WriteTable(MODE.VoteResults)
        net.Broadcast()
    end
end)

hook.Add("Think", "MonitorPlayerRoleChange", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    
    local currentRole = ply:GetNWString("PlayerRole", "")
    
    if not ply.lastRole then
        ply.lastRole = currentRole
    elseif ply.lastRole ~= currentRole then
        hook.Run("OnLocalPlayerRoleChanged", ply.lastRole, currentRole)
        ply.lastRole = currentRole
    end
end)


local bossWaveData = {
    active = false,
    startTime = 0,
    duration = 6, 
    fadeInTime = 0.5, 
    showTime = 5,
    fadeOutTime = 0.5, 
    scale = 0,
    targetScale = 1
}

local bossBannerColors = {
    main = Color(220, 30, 30),
    glow = Color(255, 80, 80),
    text = Color(255, 255, 255),
    shadow = Color(0, 0, 0, 180),
    background = Color(30, 30, 30, 220),
    border = Color(255, 0, 0)
}


net.Receive("defense_boss_incoming", function()
    bossWaveData.active = true
    bossWaveData.startTime = CurTime()
    bossWaveData.scale = 0
    

    surface.PlaySound("ambient/alarms/razortrain_horn1.wav")
    timer.Simple(0.8, function()
        surface.PlaySound("ambient/alarms/klaxon1.wav")
    end)
end)


local barColor = Color(50, 50, 50)
local function DrawBossIncomingBanner()
    if not bossWaveData.active then return end
    
    local curTime = CurTime()
    local elapsedTime = curTime - bossWaveData.startTime

    if elapsedTime > bossWaveData.duration then
        bossWaveData.active = false
        return
    end

    local alpha = 255
    local centerX = ScrW() / 2
    local centerY = ScrH() * 0.2 
    local title = hg.L("modes-b.defense_boss_incoming")
    local info = hg.L("modes-b.defense_boss_prepare")
    surface.SetFont("ZB_HomicideMediumLarge")
    local titleWidth, titleHeight = surface.GetTextSize(title)
    surface.SetFont("ZB_HomicideMedium")
    local infoWidth, infoHeight = surface.GetTextSize(info)
    local minWidth = math.max(titleWidth, infoWidth) + ScreenScale(12)
    local bannerWidth = ScrW() * 0.45 
    local bannerHeight = ScrH() * 0.13 
    

    if elapsedTime < bossWaveData.fadeInTime then

        local progress = elapsedTime / bossWaveData.fadeInTime
        alpha = 255 * progress
        bossWaveData.scale = Lerp(progress, 0.5, 1)
    elseif elapsedTime > (bossWaveData.duration - bossWaveData.fadeOutTime) then

        local progress = (elapsedTime - (bossWaveData.duration - bossWaveData.fadeOutTime)) / bossWaveData.fadeOutTime
        alpha = 255 * (1 - progress)
        bossWaveData.scale = Lerp(progress, 1, 1.1) 
    else

        bossWaveData.scale = 1 
    end
    
    local scaledWidth = math.max(minWidth, bannerWidth * bossWaveData.scale)
    local scaledHeight = math.max(titleHeight * 2, infoHeight * 2.5, bannerHeight * bossWaveData.scale)
    local x = centerX - scaledWidth / 2
    local y = centerY - scaledHeight / 2
    
    local mainColor = bossBannerColors.main
    mainColor.a = alpha
    local textColor = bossBannerColors.text
    textColor.a = alpha
    local shadowColor = bossBannerColors.shadow
    shadowColor.a = alpha * 0.8
    local backgroundColor = bossBannerColors.background
    backgroundColor.a = alpha * 0.9
    local borderColor = bossBannerColors.border
    borderColor.a = alpha
    

    surface.SetDrawColor(0, 0, 0, alpha * 0.15)
    surface.DrawRect(0, 0, ScrW(), ScrH())
    

    draw.RoundedBox(6, x, y, scaledWidth, scaledHeight, backgroundColor)
    

    local headerHeight = scaledHeight * 0.55
    draw.RoundedBoxEx(6, x, y, scaledWidth, headerHeight, mainColor, true, true, false, false)
    

    surface.SetDrawColor(borderColor)
    for i = 1, 2 do
        surface.DrawOutlinedRect(x + (i-1), y + (i-1), scaledWidth - (i-1)*2, scaledHeight - (i-1)*2)
    end
    

    local textY = y + headerHeight / 2
    

    draw.SimpleText(title, "ZB_HomicideMediumLarge", centerX + 2, textY + 2, shadowColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    

    draw.SimpleText(title, "ZB_HomicideMediumLarge", centerX, textY, textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    

    local infoY = y + headerHeight + (scaledHeight - headerHeight) / 2
    draw.SimpleText(info, "ZB_HomicideMedium", centerX, infoY, textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    

    local barHeight = scaledHeight * 0.04
    local barY = y + scaledHeight - barHeight 
    local barWidth = scaledWidth 
    local barX = x 
    

    barColor.a = alpha * 0.7
    draw.RoundedBox(0, barX, barY, barWidth, barHeight, barColor)
    

    local barProgress = 1 - (elapsedTime / bossWaveData.duration)
    local barProgressWidth = barWidth * barProgress
    draw.RoundedBox(0, barX, barY, barProgressWidth, barHeight, mainColor)
end


hook.Add("HUDPaint", "DrawBossIncomingBanner", DrawBossIncomingBanner)


--[[concommand.Add("defense_test_boss_banner", function()
	if not LocalPlayer():IsAdmin() then return end
    bossWaveData.active = true
    bossWaveData.startTime = CurTime()
    bossWaveData.scale = 0
    

    surface.PlaySound("ambient/alarms/razortrain_horn1.wav")
    timer.Simple(0.8, function()
        surface.PlaySound("ambient/alarms/klaxon1.wav")
    end)
    
    --chat.AddText(Color(255, 50, 50), "[DEFENSE] ", Color(255, 255, 255), "Boss banner test activated!")
end)]]



