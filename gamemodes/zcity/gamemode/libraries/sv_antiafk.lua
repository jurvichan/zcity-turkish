local function GL(key, fallback, ...)
	if hg and hg.L then return hg.L(key, ...) end
	return select("#", ...) > 0 and string.format(fallback, ...) or fallback
end

--
local AfkToSpectTime = 300

-- Persistent mode (zb_persistent 1) only; round-based modes keep 300 s to spectators and 600 s to kick.
local cvMRPSpectate = CreateConVar("zb_mrp_afk_spectate", "0", FCVAR_ARCHIVE, "Persistent mode: seconds of AFK before a player is moved to spectators (0 = never)", 0, 86400)
local cvMRPKick = CreateConVar("zb_mrp_afk_kick", "0", FCVAR_ARCHIVE, "Persistent mode: seconds of AFK before a player is kicked (0 = never)", 0, 86400)

local function IsPersistent()
    return (zb and zb.IsPersistent and zb.IsPersistent()) and true or false
end

local function stopAFK(ply)
    if not IsValid(ply) then return end

    ply.afkTime = 0
    ply.afkTime2 = 0
    ply.afkIsIdle = nil
end

hook.Add("PlayerInitialSpawn", "ZB_AnitAfk", function(ply)
  ply.afkTime = 0
  ply.afkTime2 = 0
  ply.afkIsIdle = true
end)


local cvDev

timer.Create("ZB_AntiAfkThink",10,0,function()
    cvDev = cvDev or GetConVar("zb_dev")
    if cvDev and cvDev:GetBool() then return end

    local persistent = IsPersistent()
    -- 0 disables the step
    local spectTime = persistent and cvMRPSpectate:GetFloat() or AfkToSpectTime
    local kickTime = persistent and cvMRPKick:GetFloat() or AfkToSpectTime * 2

    for k,ply in player.Iterator() do
        if not IsValid(ply) or ply:IsBot() then continue end -- The silly, little, furry boy salat couldn't think to let the bots pass (BECAUSE MAYBE THEY GO INTO SPECTATORS AND BECAUSE OF THIS, WHEN I PLAY, I HAVE TO SPAWN ANOTHER ONE) -- Fuck you

        -- the organism / counters may not exist yet (late joiner, lua refresh); an error here would abort the loop for everyone
        ply.afkTime = ply.afkTime or 0
        ply.afkTime2 = ply.afkTime2 or 0
        local otrub = ply.organism and ply.organism.otrub

        if ply:Alive() and not otrub then --дека по русски пиши ZZZZZZZZZZ
          ply.afkTime = ply.afkTime + 10
        end

        if not ply:Alive() then
          ply.afkTime2 = ply.afkTime2 + 10
        end

        if otrub then ply.afkTime = 0 end
        
        if spectTime > 0 and ply.afkTime > spectTime and ply:Team() ~= TEAM_SPECTATOR and ply:Alive() then
            if ply:Alive() then ply:Kill() end 
            ply:SetTeam(TEAM_SPECTATOR)
            PrintMessage(HUD_PRINTTALK, GL("gm-core.afk_spec", "%s joined the spectators, because he was AFK.", ply:Name()))
        end
        if ply:Team() == TEAM_SPECTATOR and not ply:IsAdmin() then
          ply.afkTime = ply.afkTime + 10
        end
        if kickTime > 0 and ply.afkTime > kickTime then ply:Kick(GL("gm-core.afk_kick", "AFK")) end
        
    end
end)

hook.Add("KeyPress", "ZB_AnitAfk", stopAFK)
hook.Add("HG_PlayerSay", "ZB_AnitAfk", stopAFK)


--[[                                                   I HATE MY LIFE SOO MUCH        

                                                      ▒▒▒▒▒▒              ▒▒▒▒                                                   
                                                    ▒▒▒▒▒▒▒▒            ▒▒▒▒▒▒▒                                                  
                                                   ▒▒▒▒▒▒▒▒▒▒          ▒▒▒▒▒▒▒▒▒                                                 
                ░░░░░░░░░░░░░░░                   ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                 
     ░░░░░░░░░░░░░░░░░░░░░░░░░░░                 ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                
    ░░▒▒▒▒▒░░░░░░░                               ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                
 ░░░░▒▒▒▒▒▒░                                     ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                 
 ░▒▒▒▒▒▒▒▒▒░░░░                                 ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                  
░░▒▒▒▒▒▒▒▒▒▒▒▒░░░░░░░                           ▒▒▒▒▒▒▒▒▒▒▒▒▒▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                   
 ░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒░░░░                       ▒▒▒▒▒▒▒▒▓▓▓▒▒▒▒▒▒▒▓▓▓▒▒▒▒▒▒▒▒▒   ▒▒▒▒                                             
    ░░░░░░░▒▒▒▒▒▒▒▒▒▒▒▒▒░░░░           ▒▒▒▒▒▒ ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                               
          ░░░░░░▒▒▒▒▒▒▒▒▒▒▒░              ▒▒▒▒▒▒▒▒▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                             
                ░░░▒▒▒▒▒▒▒▒░░            ▒▒▒ ▒▒▒▒▒▓███████▓▒▒▒███▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                            
                   ▒▒▒▒▒▒▒░░         ▒▒▒▒ ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒████████▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                           
                 ░░▒▒▒▒▒▒▒░              ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒   ▒▓▒                                            
               ░░░▒▒▒▒▒▒░░░           ▒▒▒▒▒ ▒▒▒▒▒▒▒▒▒▒▒▒▒███▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                               
            ░░░░▒▒▒▒▒░░░░             ▒▒ ▒▒▒▒▓▓▓▓▓▓▓▓▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ ▒▒▒▒                                             
          ░░░▒▒▒░░░░░░                   ▓▓  ░▒░░░▒▒▒▒▒░▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ ▒▒▒                                            
         ░░▒▒▒░░░                   ▒▒▒▒▓░░░░░▒▓▓▒▒▒▒▓▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                   
        ░▒▒▒▒▒░             ▒▓█░░░▒▓░░▒▒▒░░░░░░░░▒▓▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                  
       ░░▒▒▒▒▒░          ▒▒▒▒▒███▒░░▒░░░░░▓▓░░▒░▓▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                
        ░░▒▒▒▒░░       ▒▒▒▓▓▒▒▒▒███░░░▒░░░░░▒▒▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                 
         ░░░░▒▒░░      ▒▒▓▒▓▓▓▓▒▒██▒░░▒▒▒▒▓▓ ▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                 
            ░░░░░░░░   ▒▒▒▒▓▓▒▒▓▒▒█▒░░░▒▒▓▓▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                               
                    ░░   ▒▒▓▓▒▓▓▒▒█▒░░░░▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                                
                          ▒▒▒▒▒▒▓▓█░░   ▒▒▒▒▒▒▒▒ ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                               
                                          ▒▒▒ ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                               
                                              ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                              
                                              ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                               
                                             ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                          
                                              ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ ▒                                        
                                             ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                                    
                                            ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ ▒                             
                                            ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                      
                                             ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                   
                                           ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                  
                                           ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒               
                                          ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒               
                                            ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒             
                                           ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒           
                                              ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒           
                                                  ▒▒▒▒▒▒▒▒▒▒ ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒ ▒▓  ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒             
                                                          ▒▒▒  ▒▒▒▒▒▒▒▒▒  ▒▒▒▒▒▒  ▒▒▓▓▓▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒             
                                                                              ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒           
                                                                            ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                 
                                                                        ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                 
                                                                         ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒                       
                                                                        ▒▒     ▒▒▒     ▒  ▒▒  ▒▒  ▒▒ ▒                           
--]]