MODE.name = "hl2dm"

local MODE = MODE

net.Receive("hl2dm_start",function()
    surface.PlaySound("hl2mode1.wav")
	zb.RemoveFade()
	hg.DynaMusic:Start( "hl_coop" )
end)

local teams = {
	[0] = {
		objective = "modes-a.rebel_goal",
		name = "modes-a.rebel",
		name_refugee = "the Refugee",
		color1 = Color(230,100,5),
		color2 = Color(210,80,0),
		color3 = Color(25, 110, 25),
        color4 = Color(5, 90, 5),
		color_subrole = Color(180, 15, 15),
	},
	[1] = {
        objective = "modes-a.combine_goal",
        name = "modes-a.combine",
        name_elite = "the Elite Combine Soldier",
        name_shotgunner = "the Combine Shotgunner",
        color1 = Color(0, 200, 220), -- самый
        color2 = Color(0, 180, 200),
        color3 = Color(180, 15, 15),
		color4 = Color(160, 0, 0),
        color5 = Color(190, 185, 185),
		color6 = Color(170, 175, 175),
	},
}

function MODE:RenderScreenspaceEffects()
    if zb.ROUND_START + 7.5 < CurTime() then return end
    local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(),0,1)

    surface.SetDrawColor(0,0,0,255 * fade)
    surface.DrawRect(-1,-1,ScrW() + 1,ScrH() + 1)
end

--// Ну вроде сделал его чуточку читаемым 
function MODE:HUDPaint()
    if zb.ROUND_START + 8.5 < CurTime() then return end
     
    if not lply:Alive() then return end
    zb.RemoveFade()

    local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)
    local team_id = lply:Team()
    local team_data = teams[team_id]
    if not team_data then return end

    draw.SimpleText(hg.L("modes-a.hl_title"), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.1, zb.ModeUI.TitleColor(fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	team_data.color1.a = 255 * fade

    draw.SimpleText(hg.L("modes-a.role", hg.L(team_data.name)), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.5, team_data.color1, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    local objective_color = team_data.color2

    objective_color.a = 255 * fade

    zb.ModeUI.DrawObjective(hg.L(team_data.objective), objective_color)

	if hg.PluvTown.Active then
		surface.SetMaterial(hg.PluvTown.PluvMadness)
		surface.SetDrawColor(255, 255, 255, math.random(175, 255) * fade / 2)
		surface.DrawTexturedRect(sw * 0.25, sh * 0.44 - ScreenScale(15), sw / 2, ScreenScale(30))

		draw.SimpleText(hg.L("modes-a.pluvtown"), "ZB_ScrappersLarge", sw / 2, sh * 0.44 - ScreenScale(2), zb.ModeUI.LocationColor(fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

hook.Add("radialOptions", "CMB_Airstrike", function()
     
	local org = lply.organism
	
    if lply:GetNWString("PlayerRole") == "Elite" and org and not org.otrub then -- that's a feature apparently
		local tbl = {
			function()
				net.Start("ZB_RequestAirStrike") 
				net.SendToServer()
			end,
			hg.L("modes-a.airstrike")
		}
		hg.radialOptions[#hg.radialOptions + 1] = tbl
    end
end)

local CreateEndMenu
local winnersounds = {
	[0] = { -- rebel wins
		"vo/episode_1/npc/male01/cit_kill04.wav",
		"vo/episode_1/npc/male01/cit_kill01.wav",
		"vo/episode_1/npc/male01/cit_kill09.wav",
		"vo/episode_1/npc/male01/cit_kill14.wav"
	},
	[1] = { -- combine wins
		"vo/episode_1/npc/male01/cit_buddykilled11.wav",
		"vo/episode_1/npc/male01/cit_buddykilled07.wav",
		"vo/episode_1/npc/male01/cit_buddykilled10.wav",
		"vo/episode_1/npc/male01/cit_buddykilled04.wav"
	},
	[2] = {"npc/combine_soldier/vo/overwatchtargetcontained.wav"}, -- draw
	[3] = {"npc/combine_soldier/vo/overwatchsectoroverrun.wav"} -- everybody died
}

net.Receive("hl2dm_roundend", function()
    CreateEndMenu()
end)

CreateEndMenu = function()
	zb.ModeUI.OpenEndMenu(function() return hg.L("modes-a.players") end)
end

function MODE:RoundStart()
    if IsValid(hmcdEndMenu) then
        hmcdEndMenu:Remove()
        hmcdEndMenu = nil
    end
end
