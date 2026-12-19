local function GL(key, fallback, ...)
	if hg and hg.L then return hg.L(key, ...) end
	return select("#", ...) > 0 and string.format(fallback, ...) or fallback
end

-- СДЕЛАЙТЕ СИНХРУ С СКУЭЛЬ УЖЕ // ЛАДНО Я САМ СДЕЛАЮ
zb = zb or {}

zb.GuiltTable = zb.GuiltTable or {}
zb.HarmDone = zb.HarmDone or {}
zb.HarmDoneKarma = zb.HarmDoneKarma or {}
zb.HarmDoneDetailed = zb.HarmDoneDetailed or {}
zb.HarmAttacked = zb.HarmAttacked or {}
zb.GuiltSQL = zb.GuiltSQL or {}
zb.GuiltSQL.PlayerInstances = zb.GuiltSQL.PlayerInstances or {}
-- Loaded[steamID64] is true once the player's row was read. Until then nothing is written for that
-- player: guilt_GetValue returns 100 for an unloaded player, and writing it would reset the stored karma.
zb.GuiltSQL.Loaded = zb.GuiltSQL.Loaded or {}
-- HarmLastTouch[victim][attacker] = CurTime() of the last harm; used to forget old harm in persistent mode.
zb.HarmLastTouch = zb.HarmLastTouch or {}

local hg_developer = ConVarExists("hg_developer") and GetConVar("hg_developer") or CreateConVar("hg_developer",0,FCVAR_SERVER_CAN_EXECUTE,"Toggle developer mode (enables damage traces)",0,1)

-- Persistent mode (zb_persistent 1) only; round-based modes ignore these.
local cvKarmaSaveInterval = CreateConVar("zb_mrp_karma_save_interval", "60", FCVAR_ARCHIVE, "Persistent mode: seconds between saves of changed karma", 10, 3600)
local cvKarmaAutoBan = CreateConVar("zb_mrp_karma_autoban", "0", FCVAR_ARCHIVE, "Persistent mode: 1 = keep the automatic karma/team damage bans, 0 = only notify staff and run ZB_MRP_KarmaThreshold", 0, 1)
local cvHarmForget = CreateConVar("zb_mrp_harm_forget", "600", FCVAR_ARCHIVE, "Persistent mode: seconds after which harm between two players is forgotten (round modes reset it every round)", 30, 86400)

local function IsPersistent()
	return (zb and zb.IsPersistent and zb.IsPersistent()) and true or false
end

-- Automatic bans and kicks happen in round modes, and in persistent mode only with zb_mrp_karma_autoban 1.
local function KarmaAutoBan()
	return not IsPersistent() or cvKarmaAutoBan:GetBool()
end

-- Instead of a ban: log for staff and let other code (admin tools, a future MRP staff system) react.
-- reason: "karma_low" (karma fell to 0 or below), "join_negative" (joined with negative stored karma),
-- "team_damage" (the mode's GuiltCheck asked for a team damage ban).
local function KarmaThreshold(ply, karma, reason)
	if not IsValid(ply) then return end

	ServerLog(string.format("[MRP] Karma threshold (%s): %s (%s) karma %s, automatic ban disabled (zb_mrp_karma_autoban 0)\n", reason, ply:Name(), ply:SteamID(), tostring(math.Round(karma or 0, 1))))
	hook.Run("ZB_MRP_KarmaThreshold", ply, karma, reason)
end

local function LoadPlayer( ply )
	if not IsValid(ply) or not zb.GuiltSQL.Active then return end

	local name = ply:Name()
	local steamID64 = ply:SteamID64()

	if zb.GuiltSQL.Loaded[steamID64] then
		-- Reconnected within the few seconds the session is kept: give the new entity the saved karma.
		local instance = zb.GuiltSQL.PlayerInstances[steamID64]
		if instance and instance.value and not ply.Karma then
			ply.Karma = instance.value
			ply:SetNetVar("Karma", ply.Karma)
		end
		return
	end

	local query = mysql:Select("zb_guilt")
		query:Select("value")
		query:Where("steamid", steamID64)
		query:Callback(function(result)
			-- Left before the row arrived: do not insert or overwrite anything for them.
			if not IsValid(ply) or zb.GuiltSQL.Loaded[steamID64] then return end

			-- Karma gained or lost before the load (ply.Karma starts at 100 when unset) is kept on top of the stored value.
			local delta = (ply.Karma or 100) - 100

			if (istable(result) and #result > 0 and result[1].value) then
				local updateQuery = mysql:Update("zb_guilt")
					updateQuery:Update("steam_name", name)
					updateQuery:Where("steamid", steamID64)
				updateQuery:Execute()

				zb.GuiltSQL.PlayerInstances[steamID64] = {}

				zb.GuiltSQL.PlayerInstances[steamID64].value = tonumber(result[1].value) or 100
			else
				local insertQuery = mysql:Insert("zb_guilt")
					insertQuery:Insert("steamid", steamID64)
					insertQuery:Insert("steam_name", name)
					insertQuery:Insert("value", 100)
				insertQuery:Execute()

				zb.GuiltSQL.PlayerInstances[steamID64] = {}

				zb.GuiltSQL.PlayerInstances[steamID64].value = 100
			end

			zb.GuiltSQL.Loaded[steamID64] = true

			local stored = zb.GuiltSQL.PlayerInstances[steamID64].value

			ply.Karma = ply:guilt_GetValue()
			if delta ~= 0 then
				ply.Karma = math.Clamp(ply.Karma + delta, -60, zb.MaxKarma or 120)
			end
			ply:SetNetVar("Karma", ply.Karma)

			if stored < 0 then
				if not KarmaAutoBan() then
					KarmaThreshold(ply, stored, "join_negative")
					return
				end

				ply:guilt_SetValue( 10 )
				local karma = stored

				ply.Karma = 10
				ply:SetNetVar("Karma", ply.Karma)

				timer.Simple(0, function()
					if not IsValid(ply) then return end
					ply:Ban(5, false)
					ply:Kick(GL("gm-core.guilt_kick", "Your karma is too low: %s. Try again in 5 minutes.", math.Round( karma, 0 )))
				end)
			end
		end)
	query:Execute()
end

hook.Add("DatabaseConnected", "GuiltCreateData", function()
	local query

	query = mysql:Create("zb_guilt")
		query:Create("steamid", "VARCHAR(20) NOT NULL")
		query:Create("steam_name", "VARCHAR(32) NOT NULL")
		query:Create("value", "FLOAT NOT NULL")
		query:PrimaryKey("steamid")
	query:Execute()

    zb.GuiltSQL.Active = true

	-- Players who joined before the database connected (slow MySQL, sqlite fallback, lua refresh).
	for _, ply in player.Iterator() do
		LoadPlayer(ply)
	end
end)

hook.Add( "PlayerInitialSpawn","ZB_GuiltSQL", function( ply )
	LoadPlayer( ply )
end)

local plyMeta = FindMetaTable("Player")

function plyMeta:guilt_GetValue()

    return zb.GuiltSQL.PlayerInstances[self:SteamID64()] and zb.GuiltSQL.PlayerInstances[self:SteamID64()].value or 100

end

-- Stores and writes the karma. Returns false (and writes nothing) while the player's row is not loaded.
function plyMeta:guilt_SetValue( zb_guilt )

    local steamID64 = self:SteamID64()

	if not zb.GuiltSQL.Loaded[steamID64] then return false end

	zb.GuiltSQL.PlayerInstances[steamID64] = zb.GuiltSQL.PlayerInstances[steamID64] or {}
    zb.GuiltSQL.PlayerInstances[steamID64].value = zb_guilt

	local updateQuery = mysql:Update("zb_guilt")
		updateQuery:Update("value", zb_guilt)
		updateQuery:Where("steamid", steamID64)
	updateQuery:Execute()

	return true
end

local function IsLookingAt(ply, targetVec)
    if not IsValid(ply) or not ply:IsPlayer() then return false end
    local diff = targetVec - ply:GetShootPos()
    return ply:GetAimVector():Dot(diff) / diff:Length() >= 0.8
end

hook.Add("HomigradDamage", "GuiltReg", function(ply, dmgInfo, hitgroup, ent, harm) 
    local Attacker, Victim = dmgInfo:GetAttacker(), ply
    
    --[[if !IsValid(Attacker) and dmgInfo:GetInflictor().steamid then
        local steamid = dmgInfo:GetInflictor().steamid
        
        ULib.addBan( steamid, 60, "Kicked and banned for trying to exploit karma system.", steamid, "System" )
    end--]]

    if not IsValid(Attacker) or not Attacker:IsPlayer() then return end
    if not IsValid(Victim) or not (Victim:IsPlayer() or (Victim.organism.fakePlayer and Victim.organism.alive)) then return end
	if Victim:IsNPC() or Victim:IsNextBot() then return end

    local id = Victim:IsPlayer() and Victim:SteamID() or Victim:EntIndex()
    local id2 = Attacker:IsPlayer() and Attacker:SteamID() or Attacker:EntIndex()
    local maxharm = zb.MaximumHarm
    zb.HarmDone[Victim] = zb.HarmDone[Victim] or {}
    zb.HarmDoneDetailed[id] = zb.HarmDoneDetailed[id] or {}
    zb.HarmDoneKarma[Victim] = zb.HarmDoneKarma[Victim] or {}
    zb.HarmDoneKarma[Victim][Attacker] = zb.HarmDoneKarma[Victim][Attacker] or 0
    
    local oldharmdone = zb.HarmDone[Victim][Attacker] or 0
    zb.HarmDone[Victim][Attacker] = math.Clamp((zb.HarmDone[Victim][Attacker] or 0) + harm, 0, maxharm)
    
    zb.HarmAttacked[Attacker] = zb.HarmAttacked[Attacker] or 0
    zb.HarmAttacked[Attacker] = zb.HarmAttacked[Attacker] + harm

    zb.HarmLastTouch[Victim] = zb.HarmLastTouch[Victim] or {}
    zb.HarmLastTouch[Victim][Attacker] = CurTime()

    local newharm = math.min(harm + oldharmdone, maxharm)
    local harm = newharm - oldharmdone
    local amt = harm / maxharm
    
    if amt > 0.2 or newharm / maxharm > 0.8 then
        --print("Player "..Attacker:Name().." harmed player "..(Victim:IsPlayer() and Victim:Name() or (tostring(Victim))).." with "..harm.." points.")
        --print("They contributed a total of "..math.Round(newharm / maxharm * 100, 0).."% of "..(Victim:IsPlayer() and Victim:Name() or (tostring(Victim))).."'s death")
    end

    if zb and zb.hostage and Victim == zb.hostage then
        zb.hostageLastTouched = Attacker
    end

    local attackerTeam = dmgInfo:GetInflictor().team or (Attacker:IsPlayer() and Attacker:Team()) or Attacker.team
    zb.HarmDoneDetailed[id][id2] = {
        harm = newharm,
        amt = newharm / maxharm,
        teamVictim = Victim:IsPlayer() and Victim:Team() or Victim.team or -1,
        teamAttacker = attackerTeam or -1,
        lasthitgroup = hitgroup,
        lastdmgtype = dmgInfo:GetDamageType(),
        lastattacked = CurTime(),
    }

    if hg_developer:GetBool() then
        Attacker:ChatPrint("This harm done is: "..math.Round(harm,3))
        Attacker:ChatPrint("Overall amt done is: "..math.Round(amt,3))
        Attacker:ChatPrint("Overall harm done is: "..math.Round(newharm,3))
        Attacker:ChatPrint("Guilt done is: "..math.Round(amt * 60,3))
        Attacker:ChatPrint(" ")
    end

    hook.Run("HarmDone", Attacker, Victim, amt)

    if newharm >= maxharm and oldharmdone < newharm then
        //Attacker:AddFrags(1) -- better make it a system that counts kills and gives frags at the end of the round
    end

    Victim = hg.GetCurrentCharacter(Victim) or Victim
    Victim = hg.RagdollOwner(Victim) or Victim

    local rnd, cround = CurrentRound()
    
    if rnd.GuiltDisabled or GetConVar("zb_dev"):GetBool() then return end

    if Attacker == Victim then return end

    zb.GuiltTable[Attacker] = zb.GuiltTable[Attacker] or {}
    zb.GuiltTable[Victim] = zb.GuiltTable[Victim] or {}
    
    Attacker.LastAttacked = CurTime()

    if Victim.isTraitor and !Attacker.isTraitor and rnd.name == "hmcd" and !zb.IsForce(Attacker) then return end
    if Attacker.isTraitor and !Victim.isTraitor and rnd.name == "hmcd" then return end
    
    if rnd.name != "hmcd" and (Attacker.Team and Victim.Team and attackerTeam ~= Victim:Team()) then return end
    if zb.ROUND_STATE != 1 and (rnd.name != "cstrike" or !zb.RoundsLeft) then return end
    if Victim.Guilt and Victim.Guilt > 1 and !zb.IsForce(Attacker) then return end
    if Attacker:IsBerserk() then return end

    local victimWep = Victim:IsPlayer() and IsValid(Victim:GetActiveWeapon()) and Victim:GetActiveWeapon()
    
    if newharm >= maxharm and oldharmdone < newharm then
        //Attacker:AddFrags(-1)
    end
    
    amt = amt * 1
        * (Victim:IsPlayer() and math.Clamp(((Victim.Karma or 100) / 100), 1, 1.2) or 1)
        * (Victim:IsPlayer() and ((IsLookingAt(Victim, Attacker:EyePos()) and (victimWep and (ishgweapon(victimWep) or ((victimWep:GetClass() == "weapon_hands_sh" and victimWep:GetFists() or victimWep.ismelee2) and Victim:EyePos():DistToSqr(Attacker:EyePos()) <= (90 * 90))))) and 0.5 or 1) or 1)

    local add = amt * maxharm

    add = add * (Victim:IsPlayer() and Attacker:PlayerClassEvent("Guilt", Victim) or 1)
    add = add * 2

    local mul, shouldBanGuilt
    
    if rnd.GuiltCheck then
        mul, shouldBanGuilt = rnd.GuiltCheck(Attacker, Victim, add, harm, amt)

        add = add * (mul or 1)
    end
    
    local guiltadd = amt * 60
    Attacker.Guilt = (Attacker.Guilt or 0) + guiltadd
    Attacker.Karma = math.Clamp((Attacker.Karma or 100) - add * math.max(((1 - (zb.GuiltTable[Victim][Attacker] or 0)) / 1),0), -60, zb.MaxKarma)

    zb.HarmDoneKarma[Victim][Attacker] = zb.HarmDoneKarma[Victim][Attacker] + add

    if Attacker.Guilt < 100 then Attacker.MRP_TeamDamageNotified = nil end

    if shouldBanGuilt and Attacker.Guilt >= 100 and not KarmaAutoBan() then
        if not Attacker.MRP_TeamDamageNotified then
            Attacker.MRP_TeamDamageNotified = true
            KarmaThreshold(Attacker, Attacker.Karma, "team_damage")
        end
    elseif shouldBanGuilt and Attacker.Guilt >= 100 then
		-- if ULib then
        	ULib.addBan( Attacker:SteamID(), 30, "Kicked and banned for dealing too much team damage.", Attacker:Name(), "System" )
		-- else
		-- 	Attacker:Ban(30, true)
		-- end

        PrintMessage(HUD_PRINTTALK, GL("gm-core.guilt_rdm_ban", "Player %s has been banned for 30 minutes for RDMing in a team based gamemode.", Attacker:Name()))
    end

    Attacker:SetNetVar("Karma", Attacker.Karma)
    
    zb.GuiltTable[Attacker][Victim] = math.Clamp((zb.GuiltTable[Attacker][Victim] or 0) + guiltadd, 0, 200)

    if Attacker.Karma > 0 then Attacker.MRP_KarmaLowNotified = nil end

    if Attacker.Karma <= 0 and not KarmaAutoBan() then
        -- Once per drop below zero; the stored karma is not reset to 10 since nobody is banned.
        if not Attacker.MRP_KarmaLowNotified then
            Attacker.MRP_KarmaLowNotified = true
            KarmaThreshold(Attacker, Attacker.Karma, "karma_low")
        end
    elseif Attacker.Karma <= 0 then
        local steamID = Attacker:SteamID()
        local name = Attacker:Name()
        local karma = Attacker.Karma

        Attacker:guilt_SetValue( 10 )

        -- we wait one tick to make them pay for all the murders they've done
        -- also makes sure the message is displayed only once
        timer.Create("simplewaitforkarmadrop"..Attacker:EntIndex(), 0, 1, function()
            if IsValid(Attacker) then -- if the player haven't left in that exact tick then we do him dirty
                karma = Attacker.Karma
            end

            local time = math.Round(60 - karma * 4, 0)

			-- if ULib then
				ULib.addBan( steamID, 60, "Kicked and banned for having too low karma.", name, "System" )
			-- else
			-- 	Attacker:Ban(60, true)
			-- end
            
            PrintMessage(HUD_PRINTTALK, GL("gm-core.guilt_karma_ban", "Player %s has been banned for %s minutes for having too low karma.", name, time))
        end)
    end
end)

function zb.IsForce(Attacker)
    return Attacker.PlayerClassName == "police" and Attacker.PlayerClassName == "nationalguard" and Attacker.PlayerClassName == "swat"
end

local function IsLookingAt(ply, targetVec)
    if not IsValid(ply) or not ply:IsPlayer() then return false end
    local diff = targetVec - ply:GetShootPos()
    return true--ply:GetAimVector():Dot(diff) / diff:Length() >= 0.6 
end -- i dont think it should matter if he looks at you or not. just drop your weapon

function zb.ForcesAttackedInnocent(self, Victim)
    local victimWep = Victim:IsPlayer() and IsValid(Victim:GetActiveWeapon()) and Victim:GetActiveWeapon()

    return 1 * ((!Victim.LastAttacked or (Victim.LastAttacked + 10 > CurTime())) and 0 or 1) + 1 * (Victim:IsPlayer() and ((IsLookingAt(Victim, self:EyePos()) and (victimWep and (ishgweapon(victimWep) or ((victimWep:GetClass() == "weapon_hands_sh" and victimWep:GetFists() or victimWep.ismelee2) and Victim:GetPos():DistanceSqr(self:GetPos()) <= (72 * 72))))) and 0 or 1) or 1)
end

hook.Add("PlayerDisconnected","GuiltSaveOnDisconect",function(ply)
    ply:guilt_SetValue( ply.Karma or 100 )

    local steamID64 = ply:SteamID64()

    -- Saved above (if loaded); forget the session a little later unless the player is already back.
    timer.Simple(5, function()
        if player.GetBySteamID64(steamID64) then return end

        zb.GuiltSQL.Loaded[steamID64] = nil
        zb.GuiltSQL.PlayerInstances[steamID64] = nil
    end)
end)

hook.Add("Player Spawn","SlowlyRestoreKarma",function(ply)
    if OverrideSpawn then return end

    ply.lastwarning = nil
    //ply.firstwarning = nil
    ply.Karma = ply.Karma or 100
    ply:SetNetVar("Karma",ply.Karma)
    //ply:guilt_SetValue( ply.Karma or 100 )
    
    ply.Guilt = 0
end)

hook.Add("Player Think", "karmagain", function(ply)
    if (ply.KarmaGainThink or 0) > CurTime() then return end
    ply.KarmaGainThink = CurTime() + 120

    ply.Karma = math.Clamp(ply.Karma + (ply.Karma > 100 and 0.1 or (ply.KarmaGain or 0.75)), 0, zb.MaxKarma)// * (1 + ply:HasPurchase("zpremium")), 0, zb.MaxKarma)
    
    ply:SetNetVar("Karma", ply.Karma)
    //ply:guilt_SetValue( ply.Karma or 100 )
end)

hook.Add("Org Clear","removekarmashaking",function(org)
    org.start_shaking = nil
end)

hook.Add("Should Fake Up", "karma", function(ply)
    if ply.organism and ply.organism.start_shaking then return false end
end)

local seizuremsgs = {
    "bllllhlhmmmbmmmmbmbmb",
    "bbb b-bbbbbb bllmbmmbb",
    "ddgdgg-d bbbglgggg",
    "mmmmammmm aaghbgbblllb",
    "hhel-bbbphphpppph",
    "zzzzblzzzmzzzzz",
}
hook.Add("Org Think", "Its_Karma_Bro",function(owner, org, timeValue)
    if not owner or not owner:IsPlayer() or org.otrub or not org.isPly then return end
    if not owner:IsPlayer() or not owner:Alive() then return end
    
    local ply = owner
    
    if (ply.Karma or 100) < 50 then
        if ((math.random(math.Clamp((ply.Karma or 100),20,zb.MaxKarma) * 300) == 1 or org.start_shaking)) then
            hg.StunPlayer(ply)
            local time = 15
            
            ply:Notify(seizuremsgs[math.random(#seizuremsgs)], 16, "seizure", 1, function()
                if !IsValid(ply) then return end
                
                ply:ChatPrint(GL("gm-core.guilt_seizure", "You are experiencing an epileptic seizure."))
            end)

            org.start_shaking = org.start_shaking or (CurTime() + time)
            local ent = hg.GetCurrentCharacter(owner)
            local mul = ((org.start_shaking) - CurTime()) / time
            
            if mul > 0 then
                ent:GetPhysicsObjectNum(math.random(ent:GetPhysicsObjectCount()) - 1):ApplyForceCenter(VectorRand(-750 * mul,750 * mul))
            else
                org.start_shaking = nil
            end
        else
            org.start_shaking = nil
        end
	end

    if (ply.Karma or 100) < 35 then
        if math.random(2000) == 1 then
            hg.organism.Vomit(owner)
        end
    end
end)

hook.Add("ZB_EndRound","savevalues",function()
    for i,ply in player.Iterator() do
        ply:guilt_SetValue( ply.Karma or 100 )
    end
end)

hook.Add("ZB_StartRound","NO_HARM",function()
    for i,ply in player.Iterator() do
        if (ply.Guilt or 0) < 1 then
            ply.KarmaGain = math.Clamp((ply.KarmaGain or 0.75) + 0.25, 0.75, 1.5)
        else
            ply.KarmaGain = 0.75
        end

        //ply:guilt_SetValue( ply.Karma or 100 )
    end
    
    zb.HarmDone = {}
    zb.HarmDoneKarma = {}
    zb.HarmLastTouch = {}
end)

util.AddNetworkString("get_karma")
net.Receive("get_karma",function(len, ply)
    if not ply:IsAdmin() then return end

    local tbl = {}

    for i,pl in player.Iterator() do
        tbl[pl:UserID()] = pl.Karma
    end

    net.Start("get_karma")
    net.WriteTable(tbl)
    net.Send(ply)
end)

concommand.Add("hg_setkarma",function(ply,cmd,args)
    if not IsValid(ply) or not ply:IsAdmin() then return end
    
    local lenargs = #args
    local newply = player.GetListByName(lenargs > 1 and args[1] or ply:Name())[1]
    if not IsValid(newply) then return end

    local value = tonumber(lenargs > 1 and args[2] or args[1])
    if not value then return end

    newply.Karma = value
    newply:SetNetVar("Karma",newply.Karma)
    //newply:guilt_SetValue( ply.Karma or 100 )
end)

util.AddNetworkString("open_guilt_menu")
util.AddNetworkString("forgive_player")

net.Receive("open_guilt_menu",function(len, ply)
    if ply:Alive() then return end
    local tbl = zb.HarmDoneKarma[ply] or {}
    net.Start("open_guilt_menu")
    net.WriteTable(tbl)
    net.Send(ply)
    //current round guilt
end)

net.Receive("forgive_player", function(len, ply)
    local ent = net.ReadEntity()
    if not IsValid(ent) or not ent:IsPlayer() or not zb.HarmDoneKarma[ply] then return end
    local harm = zb.HarmDoneKarma[ply][ent]
    if not harm or harm == 0 then return end

    ent.Karma = math.Clamp((ent.Karma or zb.MaxKarma) + harm, 0, zb.MaxKarma)
    ent:SetNetVar("Karma",ent.Karma)
    //ent:guilt_SetValue((ent.Karma or 100))

    zb.HarmDone[ply] = zb.HarmDone[ply] or {}
    zb.HarmDone[ply][ent] = 0
    zb.HarmDoneKarma[ply][ent] = 0
    net.Start("open_guilt_menu")
    net.WriteTable(zb.HarmDoneKarma[ply])
    net.Send(ply)
end)

hook.Add("Player Spawn", "GuiltKnown",function(ply)
    if ply.Karma then
        ply:ChatPrint(GL("gm-core.guilt_karma_now", "Your current karma is %s", tostring(math.Round(ply.Karma))))
    end
end)

hook.Add("ZC_SomeoneGetFallBy","IdiotsMustBeKilled",function(Attacker,Victim)
    local rnd = CurrentRound()
    
    if rnd.GuiltDisabled or GetConVar("zb_dev"):GetBool() then return end
   
    if Attacker == Victim then return end

    if Victim.isTraitor and !Attacker.isTraitor and rnd.name == "hmcd" and !zb.IsForce(Attacker) then return end
    if Attacker.isTraitor and !Victim.isTraitor and rnd.name == "hmcd" then return end
    if rnd.name != "hmcd" and (Attacker.Team and Victim.Team and Attacker:Team() ~= Victim:Team()) then return end
    if zb.ROUND_STATE != 1 and (rnd.name != "cstrike" or !zb.RoundsLeft) then return end
    if Victim.Guilt and Victim.Guilt > 1 then return end

    Attacker.Guilt = Attacker.Guilt or 0
    Attacker.Guilt = Attacker.Guilt < 4 and 5 or Attacker.Guilt 
end)

-- Persistent mode: rounds never end, so karma is not saved by ZB_EndRound. Write the karma of every
-- loaded player whose value changed since the last write (the stored value is the dirty check, so
-- every place that changes ply.Karma is covered).
local nextKarmaSave = 0

timer.Create("ZB_GuiltPersistentSave", 5, 0, function()
    if not IsPersistent() or not zb.GuiltSQL.Active then return end
    if nextKarmaSave > CurTime() then return end
    nextKarmaSave = CurTime() + cvKarmaSaveInterval:GetFloat()

    for _, ply in player.Iterator() do
        local steamID64 = ply:SteamID64()
        local instance = zb.GuiltSQL.PlayerInstances[steamID64]

        if zb.GuiltSQL.Loaded[steamID64] and instance and isnumber(ply.Karma) and math.abs((instance.value or 100) - ply.Karma) > 0.01 then
            ply:guilt_SetValue(ply.Karma)
        end
    end
end)

-- Persistent mode: a new life starts clean, like a new round does in round modes. Without this the
-- harm received in an earlier life would still count (kill credit in experience/sh_util.lua reads
-- zb.HarmDone[victim], the forgive menu reads zb.HarmDoneKarma[victim]).
hook.Add("PlayerSpawn", "ZB_GuiltPersistentNewLife", function(ply)
    -- OverrideSpawn: getting up from a ragdoll (hg.FakeUp) also calls ply:Spawn(); that is the same life.
    if OverrideSpawn or not IsPersistent() then return end

    zb.HarmDone[ply] = nil
    zb.HarmDoneKarma[ply] = nil
    zb.HarmLastTouch[ply] = nil
end)

-- Persistent mode: also write on shutdown/map change (sqlite writes immediately; MySQL may not finish).
hook.Add("ShutDown", "ZB_GuiltPersistentSave", function()
    if not IsPersistent() or not zb.GuiltSQL.Active then return end

    for _, ply in player.Iterator() do
        if isnumber(ply.Karma) then ply:guilt_SetValue(ply.Karma) end
    end
end)

-- Persistent mode: harm tables are no longer emptied by ZB_StartRound. Forget harm older than
-- zb_mrp_harm_forget seconds and entries of entities that no longer exist, so the tables stay bounded.
local function Expired(time, now, forget)
    return not time or now - time > forget
end

timer.Create("ZB_GuiltPersistentHarmDecay", 30, 0, function()
    if not IsPersistent() then return end

    local now = CurTime()
    local forget = cvHarmForget:GetFloat()

    -- HarmDone / HarmDoneKarma[victim][attacker], timed by HarmLastTouch[victim][attacker].
    for _, tbl in ipairs({zb.HarmDone, zb.HarmDoneKarma}) do
        for victim, attackers in pairs(tbl) do
            local touch = zb.HarmLastTouch[victim]

            if not IsValid(victim) or not istable(attackers) then
                tbl[victim] = nil
            else
                for attacker in pairs(attackers) do
                    if not IsValid(attacker) or Expired(touch and touch[attacker], now, forget) then
                        attackers[attacker] = nil
                    end
                end

                if next(attackers) == nil then tbl[victim] = nil end
            end
        end
    end

    -- Last attack time of each attacker, for the per-attacker tables below.
    local lastAttack = {}

    for victim, attackers in pairs(zb.HarmLastTouch) do
        if not IsValid(victim) then
            zb.HarmLastTouch[victim] = nil
        else
            for attacker, time in pairs(attackers) do
                if not IsValid(attacker) or Expired(time, now, forget) then
                    attackers[attacker] = nil
                else
                    lastAttack[attacker] = math.max(lastAttack[attacker] or 0, time)
                end
            end

            if next(attackers) == nil then zb.HarmLastTouch[victim] = nil end
        end
    end

    -- HarmAttacked[attacker] (total harm dealt) and GuiltTable[attacker][victim].
    for attacker in pairs(zb.HarmAttacked) do
        if not lastAttack[attacker] then zb.HarmAttacked[attacker] = nil end
    end

    for attacker, victims in pairs(zb.GuiltTable) do
        if not IsValid(attacker) or not istable(victims) then
            zb.GuiltTable[attacker] = nil
        else
            for victim in pairs(victims) do
                if not IsValid(victim) or not lastAttack[attacker] then victims[victim] = nil end
            end

            if next(victims) == nil and not lastAttack[attacker] then zb.GuiltTable[attacker] = nil end
        end
    end

    -- HarmDoneDetailed[victim id][attacker id] = { lastattacked = CurTime(), ... }
    for id, attackers in pairs(zb.HarmDoneDetailed) do
        if not istable(attackers) then
            zb.HarmDoneDetailed[id] = nil
        else
            for id2, info in pairs(attackers) do
                if not istable(info) or Expired(info.lastattacked, now, forget) then
                    attackers[id2] = nil
                end
            end

            if next(attackers) == nil then zb.HarmDoneDetailed[id] = nil end
        end
    end
end)
