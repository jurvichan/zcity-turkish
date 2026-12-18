--
zb = zb or {}

zb.Experience = zb.Experience or {}
zb.Experience.PlayerInstances = zb.Experience.PlayerInstances or {}
zb.Experience.Active = zb.Experience.Active or false
-- Loaded[steamID64] is true once the row was read from the database. Until then nothing is written
-- for that player, and gains are kept in Pending[steamID64] and applied after the load.
zb.Experience.Loaded = zb.Experience.Loaded or {}
zb.Experience.Pending = zb.Experience.Pending or {}

local function LoadPlayer( ply )
    if not IsValid(ply) or not zb.Experience.Active then return end

    local name = ply:Name()
	local steamID64 = ply:SteamID64()

    if zb.Experience.Loaded[steamID64] then return end

	local query = mysql:Select("zb_experience")
		query:Select("skill")
		query:Select("experience")
        query:Select("deaths")
        query:Select("kills")
        query:Select("suicides")
		query:Where("steamid", steamID64)
		query:Callback(function(result)
            -- Left before the row arrived: do not insert or overwrite anything for them.
            if not IsValid(ply) or zb.Experience.Loaded[steamID64] then return end

			if (istable(result) and #result > 0 and result[1].experience) then
				local updateQuery = mysql:Update("zb_experience")
					updateQuery:Update("steam_name", name)
					updateQuery:Where("steamid", steamID64)
				updateQuery:Execute()

				zb.Experience.PlayerInstances[steamID64] = {}

                zb.Experience.PlayerInstances[steamID64].skill = tonumber(result[1].skill) or 0
                zb.Experience.PlayerInstances[steamID64].experience = tonumber(result[1].experience) or 0
                zb.Experience.PlayerInstances[steamID64].deaths = tonumber(result[1].deaths) or 0
                zb.Experience.PlayerInstances[steamID64].kills = tonumber(result[1].kills) or 0
                zb.Experience.PlayerInstances[steamID64].suicides = tonumber(result[1].suicides) or 0

			else
				local insertQuery = mysql:Insert("zb_experience")
					insertQuery:Insert("steamid", steamID64)
					insertQuery:Insert("steam_name", name)
					insertQuery:Insert("skill", 0)
		            insertQuery:Insert("experience", 0)
                    insertQuery:Insert("deaths", 0)
		            insertQuery:Insert("kills", 0)
                    insertQuery:Insert("suicides", 0)
				insertQuery:Execute()

				zb.Experience.PlayerInstances[steamID64] = {}

				zb.Experience.PlayerInstances[steamID64].skill = 0
                zb.Experience.PlayerInstances[steamID64].experience = 0
                zb.Experience.PlayerInstances[steamID64].deaths = 0
                zb.Experience.PlayerInstances[steamID64].kills = 0
                zb.Experience.PlayerInstances[steamID64].suicides = 0

			end

            zb.Experience.Loaded[steamID64] = true

            -- Gains made before the load finished.
            local pending = zb.Experience.Pending[steamID64]
            zb.Experience.Pending[steamID64] = nil

            if pending then
                for field, amount in pairs(pending) do
                    zb.Experience.AddStat(ply, field, amount)
                end
            end
		end)
	query:Execute()
end

hook.Add("DatabaseConnected", "ExperienceCreateData", function()
	local query

	query = mysql:Create("zb_experience")
		query:Create("steamid", "VARCHAR(20) NOT NULL")
		query:Create("steam_name", "VARCHAR(32) NOT NULL")
		query:Create("skill", "FLOAT NOT NULL")
		query:Create("experience", "INT NOT NULL") -- Надо перевести в большие числа INT НЕ ХВАТАЕТ!!! - хватает просто кое-кто придурок да салат?
        query:Create("deaths", "INT NOT NULL")
        query:Create("kills", "INT NOT NULL")
        query:Create("suicides", "INT NOT NULL")
		query:PrimaryKey("steamid")
	query:Execute()

    zb.Experience.Active = true

    -- Players who joined before the database connected (slow MySQL, sqlite fallback, lua refresh).
    for _, ply in player.Iterator() do
        LoadPlayer(ply)
    end
end)

--local query = mysql:Drop("zb_experience")
--query:Execute()

hook.Add( "PlayerInitialSpawn","ZB_Exp_OnInitSpawn", function( ply )
    LoadPlayer( ply )
end)

hook.Add( "PlayerDisconnected", "ZB_Exp_OnDisconnect", function( ply )
    local steamID64 = ply:SteamID64()

    -- Every change is written when it happens, so the session can be forgotten. Wait a little:
    -- code reacting to the disconnect (death, round end) may still give stats in the same tick.
    timer.Simple(5, function()
        if player.GetBySteamID64(steamID64) then return end -- already back

        zb.Experience.Loaded[steamID64] = nil
        zb.Experience.Pending[steamID64] = nil
        zb.Experience.PlayerInstances[steamID64] = nil
    end)
end)

-- Adds amount to one stat (never below 0) and writes it. Before the player's row is loaded the
-- amount is only remembered: writing then would overwrite the saved value with a fresh one.
function zb.Experience.AddStat( ply, field, amount )
    local steamID64 = ply:SteamID64()

    if not zb.Experience.Loaded[steamID64] then
        local pending = zb.Experience.Pending[steamID64] or {}
        zb.Experience.Pending[steamID64] = pending
        pending[field] = (pending[field] or 0) + amount
        return false
    end

    local instance = zb.Experience.PlayerInstances[steamID64]
    instance[field] = math.max( (instance[field] or 0) + amount, 0 )

    local value = instance[field]
    if field == "experience" then value = math.Round(value) end

	local updateQuery = mysql:Update("zb_experience")
		updateQuery:Update(field, value)
		updateQuery:Where("steamid", steamID64)
	updateQuery:Execute()

    return true
end

-- Saved value once loaded; before that, only what was gained this session (never a stored 0).
local function GetStat( ply, field )
    local steamID64 = ply:SteamID64()
    local instance = zb.Experience.PlayerInstances[steamID64]

    if zb.Experience.Loaded[steamID64] and instance then
        return instance[field] or 0
    end

    local pending = zb.Experience.Pending[steamID64]
    return math.max(pending and pending[field] or 0, 0)
end

local plyMeta = FindMetaTable("Player")

function plyMeta:GetExp()

    return math.Round(GetStat(self, "experience"))

end

function plyMeta:GiveExp( ammout )

    zb.Experience.AddStat(self, "experience", ammout)

    local points = math.min(ammout / 5, 10) * (1 + (self.EA_HasAccess and self:EA_HasAccess() and 2 or 0))
    local mul = math.min(player.GetCount() / 10, 1)
    self:PS_AddPoints(math.Round(points * mul,0))
    --self:SetNWInt( "experience", exp + ammout )
end


function plyMeta:GetSkill()

    return GetStat(self, "skill")

end

function plyMeta:GiveSkill( ammout )

    zb.Experience.AddStat(self, "skill", ammout)
    --self:SetNWFloat( "skill", skill + ammout )
    
end

function plyMeta:GetDeaths()

    return GetStat(self, "deaths")

end

function plyMeta:GiveDeaths( ammout )

    zb.Experience.AddStat(self, "deaths", ammout)
    --self:SetNWInt( "experience", exp + ammout )
end

function plyMeta:GetKills()

    return GetStat(self, "kills")

end

function plyMeta:GiveKills( ammout )

    zb.Experience.AddStat(self, "kills", ammout)
    --self:SetNWInt( "experience", exp + ammout )
end


function plyMeta:GetSuicides( ammout )

    return GetStat(self, "suicides")

end

function plyMeta:GiveSuicides( ammout )

    zb.Experience.AddStat(self, "suicides", ammout)
    --self:SetNWInt( "experience", exp + ammout )
end

util.AddNetworkString("zb_xp_get")

local xpGetBudget = {}

hook.Add("PlayerDisconnected","ZB_XPGetBudgetCleanup",function(ply)
    xpGetBudget[ply] = nil
end)

net.Receive("zb_xp_get",function(len,ply)
    if not IsValid(ply) then return end
    local b = xpGetBudget[ply]
    if not b or b.reset < CurTime() then b = { reset = CurTime() + 1, n = 0 } xpGetBudget[ply] = b end
    b.n = b.n + 1
    if b.n > 30 then return end

    local steamID64 = ply:SteamID64()

    -- (this used to reset the requester's own stats to {} when the database was not active)
    if not zb.Experience.Active then return end

    local get_ply = net.ReadEntity()
    if not IsValid(get_ply) or not get_ply:IsPlayer() then return end
    if not zb.Experience.PlayerInstances[get_ply:SteamID64()] then return end

    net.Start("zb_xp_get")
        --print( ply:GetExp() )
        net.WriteEntity( get_ply )
        net.WriteFloat( get_ply:GetSkill() )
        net.WriteInt( get_ply:GetExp(), 19 )
    net.Send(ply)

end)


--hook.Add( "ZB_EndRound", "ZB_Exp_Give", function()
--    local exp = ply.RoundEXP or 0
--    local skill = ply.RoundSkill or 0
--
--    ply:SetPData( "zb_experience", exp )
--    ply:SetPData( "zb_skill", skill )
--
--    ply:SetNWInt( "experience", exp )
--    ply:SetNWFloat( "skill", skill )
--
--    ply.RoundEXP = 0
--    ply.RoundSkill = 0
--end)
