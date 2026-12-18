util.AddNetworkString("HGNotificate")
util.AddNetworkString("HGNotificateBerserk")
util.AddNetworkString("HGNotificateL")

-- msg may be a phrase object from hg.LPhrase(key, ...): the client translates it into its own language.
local function IsPhrase(msg)
    return hg.Lang and hg.Lang.IsPhrase(msg) or false
end

local function SendPhrase(ply, phrase, clr, berserk, garble)
    net.Start("HGNotificateL")
    hg.Lang.WritePhrase(phrase)
    net.WriteColor(clr)
    net.WriteBool(berserk)
    net.WriteBool(garble)
    net.Send(ply)
end

-- Garbles a plain message one whole UTF-8 character at a time, keeping "?" and "." intact.
-- Walking bytes (msg[i]) would misread multi-byte Turkish letters and mutate the wrong characters.
local function GarbleMessage(msg)
    local chars = {}
    for _, code in utf8.codes(utf8.force(msg)) do
        if code != 63 and code != 46 and math.random(3) == 1 then
            chars[#chars + 1] = math.random(1,2) > 1 and "m" or "b"
        else
            chars[#chars + 1] = utf8.char(code)
        end
    end
    return table.concat(chars)
end

--local hg_old_notificate = ConVarExists("hg_old_notificate") and GetConVar("hg_old_notificate") or CreateConVar("hg_old_notificate",0,FCVAR_SERVER_CAN_EXECUTE,"enable old notifications (chatprints)",0,1)
local hev_color = Color(255,125,0)
local function CreateNotification(ply, msg, delay, msgKey, showTime, func, clr)
    if ply.organism and ply.organism.otrub then return end
    if ply.PlayerClassName and ply.PlayerClassName == "Gordon" and clr != hev_color then return end
    if msg == "" then return end
    if not IsValid(ply) or not ply:IsPlayer() then error("player is not valid!") return false end
    local phrase = IsPhrase(msg) and msg or nil
    if not msg or (not isstring(msg) and not phrase) then error("no message or message is invalid!") return false end
    msgKey = msgKey or (phrase and hg.Lang.PhraseID(phrase) or msg)
    ply.msgs = ply.msgs or {}
    if msgKey and ply.msgs[msgKey] then
        if isnumber(ply.msgs[msgKey]) then
            if ply.msgs[msgKey] > CurTime() then
                return false
            end
        else
            return false
        end
    end

    delay = delay or 0

    if msgKey then ply.msgs[msgKey] = delay and (not isnumber(delay) or CurTime() + delay) or nil end
    --показывать один раз за промежуток времени
    --(если delay не номерок то оно пинганет в следующей жизни)

    local garble = ply.organism and ply.organism.brain > 0.1 or false
    if garble and not phrase then
        msg = GarbleMessage(msg)
    end
    
    showTime = showTime or 0

    local clr = clr or color_white
    local clr2 = Color(clr.r, clr.g, clr.b, 255)

    timer.Simple(showTime, function()
        if !IsValid(ply) then return end
        if !ply.msgs[msgKey] then return end

        if (ply.organism and ply.organism.otrub) or !ply:Alive() then
            return
        end

        if ply.organism and ply.organism.pain > 60 and (!clr or clr.g > 250) then
            return
        end

        if func and isfunction(func) then
            if func(ply) then return end
        end

        if phrase then
            SendPhrase(ply, phrase, clr2, false, garble)
            return
        end

        net.Start("HGNotificate")
        net.WriteString(msg)
        //net.WriteFloat(showTime or 3)
        net.WriteColor(clr2)
        net.Send(ply)
    end)

    return true
end

//erm it's ass but i don't care enough
local function CreateNotificationBerserk(ply, msg, delay, msgKey, showTime, func, clr)
    if ply.organism and ply.organism.otrub then return end
    if ply.PlayerClassName and ply.PlayerClassName == "Gordon" and clr != hev_color then return end
    if msg == "" then return end
    if not IsValid(ply) or not ply:IsPlayer() then error("player is not valid!") return false end
    local phrase = IsPhrase(msg) and msg or nil
    if not msg or (not isstring(msg) and not phrase) then error("no message or message is invalid!") return false end
    msgKey = msgKey or (phrase and hg.Lang.PhraseID(phrase) or msg)
    ply.msgs = ply.msgs or {}
    if msgKey and ply.msgs[msgKey] then
        if isnumber(ply.msgs[msgKey]) then
            if ply.msgs[msgKey] > CurTime() then
                return false
            end
        else
            return false
        end
    end

    delay = delay or 0

    if msgKey then ply.msgs[msgKey] = delay and (not isnumber(delay) or CurTime() + delay) or nil end
    --показывать один раз за промежуток времени
    --(если delay не номерок то оно пинганет в следующей жизни)
    if func and isfunction(func) then
        func(ply)
    end

    local garble = ply.organism and ply.organism.brain > 0.1 or false
    if garble and not phrase then
        msg = GarbleMessage(msg)
    end
    
    showTime = showTime or 0

    local clr = clr or color_white
    local clr2 = Color(clr.r, clr.g, clr.b, 255)

    timer.Simple(showTime, function()
        if !IsValid(ply) then return end
        if !ply.msgs[msgKey] then return end

        if (ply.organism and ply.organism.otrub) or !ply:Alive() then
            return
        end

        if ply.organism and ply.organism.pain > 60 and (!clr or clr.g > 250) then
            return
        end

        if phrase then
            SendPhrase(ply, phrase, clr2, true, garble)
            return
        end

        net.Start("HGNotificateBerserk")
        net.WriteString(msg)
        //net.WriteFloat(showTime or 3)
        net.WriteColor(clr2)
        net.Send(ply)
    end)

    return true
end

local function ResetNotification(ply, key)
    if not ply.msgs or not ply.msgs[key] then return end
    ply.msgs[key] = nil
end

hg.CreateNotification = CreateNotification

hook.Add("Player Spawn","removeNotifications",function(ply)
    ply.msgs = {}
end)

hook.Add("HG_OnOtrub","removeNotifications",function(ply)
    ply.msgs = {}
end)

hook.Add("Player_Death","removeNotifications",function(ply)
    ply.msgs = {}
end)

local PLAYER = FindMetaTable("Player")

function PLAYER:Notify(...)
    return CreateNotification(self, ...)
end

function PLAYER:NotifyBerserk(...)
    return CreateNotificationBerserk(self, ...)
end

function PLAYER:ResetNotification(key)
    ResetNotification(self,key)
end
