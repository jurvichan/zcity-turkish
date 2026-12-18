local MODE = MODE

-- Per-receiver text: each player gets the phrase in their own language.
-- A table argument {key} is itself translated for that player (e.g. team names).
local function CSL(ply, key, ...)
    local code = hg.Lang.Get(ply)
    local args = {...}
    for i = 1, select("#", ...) do
        if istable(args[i]) then args[i] = hg.Lang.LFor(code, args[i][1]) end
    end

    return hg.Lang.LFor(code, key, unpack(args, 1, select("#", ...)))
end

local function CSBroadcast(key, ...)
    for _, ply in player.Iterator() do
        ply:ChatPrint(CSL(ply, key, ...))
    end
end


MODE.KillMoney = 1000
MODE.StartMoney = 1000
MODE.start_time = 20

MODE.Rounds = 5

MODE.ROUND_TIME = 240

MODE.ForBigMaps = false -- if it can launch, then it doesn't really matter

MODE.CooldownRounds = 5 -- 5 rounds of cs, 5 rounds without cs (at least 5)

function MODE:ChanceFunction(info)
    if info.rounds then
        for i = #info.rounds, #info.rounds - self.CooldownRounds + 1, -1 do
            if info.rounds[i] == self.name then
                return 0
            else
                continue
            end
        end
    end

    return zb.ModesChances["cstrike"] or self.Chance
end

util.AddNetworkString("CS_Intermission")
util.AddNetworkString("CS_Killfeed")
util.AddNetworkString("CS_Roundover")

function MODE:DontKillPlayer(ply)
    return zb.RoundsLeft and (zb.RoundsLeft != self.Rounds)
end

function MODE:CanLaunch()
	local points = zb.GetMapPoints( "HMCD_TDM_T" )
	local points2 = zb.GetMapPoints( "HMCD_TDM_CT" )
	local points3 = zb.GetMapPoints( "BOMB_ZONE_A" )
	local points4 = zb.GetMapPoints( "BOMB_ZONE_B" )

    local points5 = zb.GetMapPoints( "HOSTAGE_DELIVERY_ZONE" )

    return (#points > 0) and (#points2 > 0) and (((#points3 > 1) or (#points4 > 1)) or (#points5 > 1))
end

function MODE:OverrideBalance()--return true to keep alive players
    return zb.RoundsLeft and (zb.RoundsLeft != self.Rounds)
end

function MODE:RoundStartPost()
    if zb.RoundsLeft and zb.RoundsLeft > 1 then
        NextRound(self.name)
    end
end

function MODE:Intermission()
	game.CleanUpMap()
    
    zb.RoundsLeft = zb.RoundsLeft or self.Rounds
    zb.Winners = zb.Winners or {}

    self.GameStarted = zb.RoundsLeft == self.Rounds
    zb.rtype = zb.rtype or "bomb"

    zb.hostagepoints = zb.GetMapPoints( "HOSTAGE_DELIVERY_ZONE" )

    if self.GameStarted then
        zb.Winners = {}
        zb.bombexploded = nil
        zb.bomb = nil
        --zb.rtype = zb.nextcsround or (math.random(2) == 1 and "bomb" or "hostage")
        zb.rtype = (
            (#zb.GetMapPoints( "BOMB_ZONE_A" ) > 0 or #zb.GetMapPoints( "BOMB_ZONE_B" ) > 0) and  "bomb") or 
            (zb.hostagepoints and #zb.hostagepoints > 0 and "hostage")
        zb.nextcsround = nil
    end

    if !zb.rtype then
        zb.rtype = (
            (#zb.GetMapPoints( "BOMB_ZONE_A" ) > 0 or #zb.GetMapPoints( "BOMB_ZONE_B" ) > 0) and  "bomb") or 
            (zb.hostagepoints and #zb.hostagepoints > 0 and "hostage")
    end

    zb.SendSpecificPointsToPly(nil, "BOMB_ZONE_A", false)
    zb.SendSpecificPointsToPly(nil, "BOMB_ZONE_B", false)
    zb.SendSpecificPointsToPly(nil, "HOSTAGE_DELIVERY_ZONE", false)

	self.CTPoints = {}
	self.TPoints = {}
	table.CopyFromTo( zb.GetMapPoints( "HMCD_TDM_T" ), self.TPoints)
	table.CopyFromTo( zb.GetMapPoints( "HMCD_TDM_CT" ), self.CTPoints)

	for i, ply in player.Iterator() do
		ply:SetupTeam(ply:Team())
        
        if self.GameStarted then
            ply:SetNWInt( "TDM_Money", self.StartMoney )
        end
        net.Start("CS_Intermission")
            net.WriteBool(ply:Team() == 0)
            net.WriteInt(MODE.Rounds - zb.RoundsLeft or 0,6)
            net.Send(ply)
    end

    if zb.rtype == "bomb" then
        timer.Simple(3,function()
            local team_t = team.GetPlayers(0)
            if #team_t == 0 then return end
            local ply = team_t[math.random(#team_t)]
            
            local ent = ents.Create("bomb")
            if not IsValid(ent) then return end
            ent:SetPos(ply:EyePos())
            ent:Spawn()

            zb.bomb = ent
            ent.tbl = self
        end)
    elseif zb.rtype == "hostage" then
        timer.Simple(3,function()
            local team_t = team.GetPlayers(0)
            if #team_t == 0 then return end
            local ply = team_t[math.random(#team_t)]
            local ent = ents.Create("prop_ragdoll")
            if not IsValid(ent) then return end
			--ent:SetModel("models/humans/group01/"..(math.random(2) == 1 and "fe" or "").."male_0"..math.random(9)..".mdl")
            ent:SetModel("models/player/hostage/hostage_0"..math.random(4)..".mdl")
            ent:SetPos(ply:GetPos())
            ent:Spawn()
            ent:SetCollisionGroup(COLLISION_GROUP_WEAPON)
            hg.organism.Add(ent)
            hg.organism.Clear(ent.organism)
            ent.organism.fakePlayer = true

            zb.hostage = ent

            timer.Simple(1, function()
                if IsValid(ent) then hg.handcuff(ent) end
            end)
        end)
    end

	net.Start("tdm_start")
        net.WriteString(zb.rtype or "bomb")
        net.Broadcast()
    
    self.GameStarted = nil
end

concommand.Add("tdm_setrounds", function(ply, cmd, args)
    if not ply:IsAdmin() then return end--idiot
	if not args[1] then return end
	local oldRounds = MODE.Rounds
    local oldLeft = zb.RoundsLeft or oldRounds
    local played = oldRounds - oldLeft
    MODE.Rounds = math.max(tonumber(args[1]) or oldRounds, 1)
    zb.RoundsLeft = math.max(MODE.Rounds - played, 0)
    CSBroadcast("modes-a.rounds_set", MODE.Rounds, zb.RoundsLeft)
end)

COMMANDS.nextcsround = {
	function(ply, args)
		if not ply:IsAdmin() then ply:ChatPrint(CSL(ply, "modes-a.no_access")) return end
		if not args or not isstring(args[1]) then return end
		local choice = string.lower(args[1])
		if choice == "bomb" then
            zb.nextcsround = "bomb"
            CSBroadcast("modes-a.bomb_round")
        end

        if choice == "hostage" then
            zb.nextcsround = "hostage"
            CSBroadcast("modes-a.hostage_round")
        end
	end,
	0
}

function MODE:CanLaunch()
    return true
end

function MODE:EndRound()
    zb.RoundsLeft = zb.RoundsLeft or self.Rounds
    zb.Winners = zb.Winners or {}

	timer.Simple(2,function()
		net.Start("tdm_roundend")
		net.Broadcast()
	end)

    local winner = 3

	local tbl = zb:CheckAliveTeams(true)
    local tcount = #tbl[0]
    local ctcount = #tbl[1]

    if zb.rtype == "bomb" then
        if not IsValid(zb.bomb) then
            winner = 1
        end

        if zb.bombexploded then
            winner = 0
            zb.bombexploded = nil
        else
            winner = 1
        end

        if IsValid(zb.bomb) and tcount == 0 and not zb.bombexploded then
            winner = 1
        end

        if IsValid(zb.bomb) and ctcount == 0 and tcount > 0 then
            winner = 0
        end

        if IsValid(zb.bomb) and ctcount == 0 and tcount == 0 and zb.bombexploded then
            winner = 0
        end

        if IsValid(zb.bomb) and tcount == 0 and ctcount == 0 and not zb.bomb:GetNWBool("active") then
            winner = 1
        end
    elseif zb.rtype == "hostage" then
        if not IsValid(zb.hostage) then
            winner = 3
            
            if IsValid(zb.hostageLastTouched) then
                winner = zb.hostageLastTouched:Team() == 0 and 1 or 0
            end
        end
        
        if IsValid(zb.hostage) and not zb.hostage.organism.alive then
            local max, maxTeam = 0
            if zb.HarmDoneDetailed[zb.hostage:EntIndex()] then
                for steamid, tbl in pairs(zb.HarmDoneDetailed[zb.hostage:EntIndex()]) do
                    if tbl.harm > max then
                        max = tbl.harm
                        maxTeam = tbl.teamAttacker
                    end
                end
                
                winner = maxTeam == 0 and 1 or 0
                CSBroadcast("modes-a.hostage_killed", {maxTeam == 0 and "modes-a.terrorists" or "modes-a.counters"})
            else
                winner = 3
            end
        end

        if IsValid(zb.hostage) and zb.hostage.organism.alive then
            winner = 0

            if tcount == 0 then
                winner = 1
            end
        end

        if IsValid(zb.hostage) and zb.hostage.organism.alive and HostageInZone(zb.hostage:GetPos()) then
            zb.hostage:Remove()
            winner = 1
        end
    end

    local winnerprt = (winner == 1 and "Counter-Terrorists") or (winner == 0 and "Terrorists") or "Nobody"
    
	for k,ply in player.Iterator() do
		if ply:Team() == winner then
			ply:GiveExp(math.random(15,30))
			ply:GiveSkill(math.Rand(0.1,0.15))

            ply:SetNWInt( "TDM_Money", math.max(ply:GetNWInt( "TDM_Money" ) + 2500, 0) )
		else
			ply:GiveSkill(-math.Rand(0.05,0.1))
            
            ply:SetNWInt( "TDM_Money", math.max(ply:GetNWInt( "TDM_Money" ) + 1750, 0) )
		end
	end
    
    net.Start("CS_Roundover")
        net.WriteBool(winner)
        net.WriteString(winnerprt)
        net.Broadcast()
    winreason = 0

	local winsTeam0 = zb.Winners[0] or 0
	local winsTeam1 = zb.Winners[1] or 0
	if winsTeam0 > winsTeam1 then
		for _, ply in ipairs(team.GetPlayers(1)) do
			ply:SetNWInt("TDM_Money", math.max(ply:GetNWInt("TDM_Money") + 1000, 0))
			ply:ChatPrint(CSL(ply, "modes-a.compensation"))
		end
	elseif winsTeam1 > winsTeam0 then
		for _, ply in ipairs(team.GetPlayers(0)) do
			ply:SetNWInt("TDM_Money", math.max(ply:GetNWInt("TDM_Money") + 1000, 0))
			ply:ChatPrint(CSL(ply, "modes-a.compensation"))
		end
	end

    
    if zb.nextround != self.name then
        zb.Winners = {}
        zb.bombexploded = nil
        zb.bomb = nil
        zb.rtype = nil
        zb.nextcsround = nil
        zb.RoundsLeft = nil

        return
    end

    if zb.RoundsLeft > 0 then
        zb.RoundsLeft = zb.RoundsLeft - 1
        
        zb.Winners[winner] = (zb.Winners[winner] or 0) + 1
    else
        local winner
        local min = 0
        for team_, roundswon in pairs(zb.Winners) do
            if roundswon > min then
                winner = team_
                min = roundswon
            end
        end

        if winner then
            local teamKey = winner == 1 and "modes-a.counters" or winner == 0 and "modes-a.terrorists"

            if teamKey then
                CSBroadcast("modes-a.game_win", {teamKey})
            else
                CSBroadcast("modes-a.game_draw")
            end
        end

        zb.RoundsLeft = nil
    end
end

function HostageInZone(pos)
	local pts = zb.hostagepoints

	local vec1
	local vec2
	local vec3
	local vec4

	if #pts >= 2 then
		vec1 = -(-pts[1].pos)
		vec1[3] = vec1[3] - 256
		vec2 = -(-pts[2].pos)
		vec2[3] = vec2[3] + 256
	end

    if #pts >= 4 then
        vec3 = -(-pts[3].pos)
		vec3[3] = vec3[3] - 256
		vec4 = -(-pts[4].pos)
		vec4[3] = vec4[3] + 256
    end
    
	return (#pts >= 2 and pos:WithinAABox(vec1,vec2)) or (#pts >= 4 and pos:WithinAABox(vec3,vec4))
end

function MODE:ShouldRoundEnd()
    if zb.ROUND_START + 5 > CurTime() then return false end

	local tbl = zb:CheckAliveTeams(true)
    local tcount = #tbl[0]
    local ctcount = #tbl[1]
    
    if zb.rtype == "bomb" then
        if IsValid(zb.bomb) and zb.bomb:GetNWBool("active") and ctcount == 0 then
            return true
        end

        if IsValid(zb.bomb) and zb.bomb:GetNWBool("active") then
            return false    
        end

        if zb.bombexploded then
            return true
        end
        
        if not IsValid(zb.bomb) then
            return true
        end

        if tcount == 0 and not zb.bombexploded then
            return true
        end

        if ctcount == 0 and tcount > 0 then
            return true
        end

        if ctcount == 0 and tcount == 0 and zb.bombexploded then
            return true
        end
    elseif zb.rtype == "hostage" then
        if not IsValid(zb.hostage) then
            return true
        end

        if tcount == 0 or ctcount == 0 or not zb.hostage.organism.alive then
            return true
        end
        
        if zb.hostage.organism.alive and HostageInZone(zb.hostage:GetPos()) then
            return true
        end
    else
        if tcount == 0 and ctcount == 0 then
            return true
        end

        if tcount == 0 and ctcount > 0 then
            return true
        end

        if ctcount == 0 and tcount > 0 then
            return true
        end
    end
end

function MODE:RoundThink()
end
    
local killfeedcv = CreateConVar("zb_killfeed",0,nil,"Killfeed for Counter-Strike",0,1)

local sumamt = 0
hook.Add("HarmDone", "CS_PlayerDeath", function(ply, victim, amt)
    -- not sure how this works. even PlayerDeath hook returns same player as a victim and attacker for some reason. 
    if not CurrentRound().KillMoney then return end
    sumamt = sumamt + amt
    if sumamt < 1 and victim:Alive() then return end
    sumamt = 0 
    local add = amt * MODE.KillMoney * (ply:Team() == victim:Team() and -1 or 1)
    add = math.Round(add,0)
    --print(add,ply,ply:GetNWInt("TDM_Money"),victim)
    ply:SetNWInt( "TDM_Money", math.max(ply:GetNWInt( "TDM_Money" ) + add, 0) )
    
    if (ply:Team() == victim:Team()) and add <= 0 then
        victim:SetNWInt( "TDM_Money", math.max(victim:GetNWInt( "TDM_Money" ) - add, 0) )
    end

    if killfeedcv:GetBool() then
        net.Start("CS_Killfeed")
            net.WriteBool(ply:Team() == 0)
            net.WriteBool(victim:Team() == 0)
            net.WriteString(ply:Nick())
            net.WriteString(victim:Nick())
            net.Broadcast()
    end
end)

