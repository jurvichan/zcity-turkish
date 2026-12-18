--
hg.Pointshop = hg.Pointshop or {}

local PLUGIN = hg.Pointshop
PLUGIN.PlayerInstances = PLUGIN.PlayerInstances or {}
-- Loaded[steamID64] is true once the row was read from the database (sqlite or mysqloo). Until then
-- nothing is written for that player: points and items gained meanwhile wait in Pending[steamID64].
-- (This used to check whether the mysqloo binary was installed, so in sqlite mode points were reset
-- to 0 on every call and never saved.)
PLUGIN.Loaded = PLUGIN.Loaded or {}
PLUGIN.Pending = PLUGIN.Pending or {}

local function IsLoaded( ply )
    return PLUGIN.Loaded[ply:SteamID64()] == true
end

local function GetPending( steamID64 )
    local pending = PLUGIN.Pending[steamID64]

    if not pending then
        pending = {points = 0, donpoints = 0, items = {}}
        PLUGIN.Pending[steamID64] = pending
    end

    return pending
end

local function LoadPlayer( ply )
    if not IsValid(ply) or not PLUGIN.Active then return end

    local name = ply:Name()
	local steamID64 = ply:SteamID64()

    if PLUGIN.Loaded[steamID64] then return end

	local query = mysql:Select("hg_pointshop")
		query:Select("donpoints")
		query:Select("points")
        query:Select("items")
		query:Where("steamid", steamID64)
		query:Callback(function(result)
            -- Left before the row arrived: do not insert or overwrite anything for them.
            if not IsValid(ply) or PLUGIN.Loaded[steamID64] then return end

			if (istable(result) and #result > 0 and result[1].donpoints) then
				local updateQuery = mysql:Update("hg_pointshop")
					updateQuery:Update("steam_name", name)
					updateQuery:Where("steamid", steamID64)
				updateQuery:Execute()

				PLUGIN.PlayerInstances[steamID64] = {}

                PLUGIN.PlayerInstances[steamID64].donpoints = tonumber(result[1].donpoints) or 0
                PLUGIN.PlayerInstances[steamID64].points = tonumber(result[1].points) or 0
                PLUGIN.PlayerInstances[steamID64].items = util.JSONToTable(result[1].items or "") or {}
			else
				local insertQuery = mysql:Insert("hg_pointshop")
					insertQuery:Insert("steamid", steamID64)
					insertQuery:Insert("steam_name", name)
					insertQuery:Insert("donpoints", 0)
		            insertQuery:Insert("points", 0)
                    insertQuery:Insert("items", util.TableToJSON({}))
				insertQuery:Execute()

				PLUGIN.PlayerInstances[steamID64] = {}

				PLUGIN.PlayerInstances[steamID64].donpoints = 0
                PLUGIN.PlayerInstances[steamID64].points = 0
                PLUGIN.PlayerInstances[steamID64].items = {}
			end

            PLUGIN.Loaded[steamID64] = true

            -- Points and items gained before the load finished.
            local pending = PLUGIN.Pending[steamID64]
            PLUGIN.Pending[steamID64] = nil

            if pending then
                if pending.points >= 1 then ply:PS_AddPoints(pending.points) end
                if pending.donpoints >= 1 then ply:PS_AddDPoints(pending.donpoints) end

                if next(pending.items) then
                    local items = PLUGIN.PlayerInstances[steamID64].items
                    for uid in pairs(pending.items) do items[uid] = true end
                    ply:PS_SetItems(items)
                end
            end

            hook.Run( "PS_PlayerLoaded", ply, steamID64 )
		end)
	query:Execute()
end

hook.Add("DatabaseConnected", "PointshopCreateData", function()
	local query

	query = mysql:Create("hg_pointshop")
		query:Create("steamid", "VARCHAR(20) NOT NULL")
		query:Create("steam_name", "VARCHAR(32) NOT NULL")
		query:Create("donpoints", "FLOAT NOT NULL")
		query:Create("points", "FLOAT NOT NULL")
        query:Create("items", "TEXT NOT NULL")
		query:PrimaryKey("steamid")
	query:Execute()

    --hook.Run("ZPointshopLoaded")

    PLUGIN.Active = true

    -- Players who joined before the database connected (slow MySQL, sqlite fallback, lua refresh).
    for _, ply in player.Iterator() do
        LoadPlayer(ply)
    end
end)

--local query = mysql:Drop("zb_experience")
--query:Execute()

hook.Add( "PlayerInitialSpawn","Pointshop_OnInitSpawn", function( ply )
    LoadPlayer( ply )
end)

hook.Add( "PlayerDisconnected", "Pointshop_OnDisconnect", function( ply )
    local steamID64 = ply:SteamID64()

    -- Every change is written when it happens, so the session can be forgotten (a little later, in
    -- case something still gives points while the player is being removed).
    timer.Simple(5, function()
        if player.GetBySteamID64(steamID64) then return end -- already back

        PLUGIN.Loaded[steamID64] = nil
        PLUGIN.Pending[steamID64] = nil
        PLUGIN.PlayerInstances[steamID64] = nil
    end)
end)


local plyMeta = FindMetaTable("Player")

function plyMeta:GetPointshopVars()
    local steamID64 = self:SteamID64()
    local vars = PLUGIN.PlayerInstances[steamID64]

    if not vars then
        -- Not loaded yet, or no database: an unsaved placeholder that the loaded row replaces.
        vars = {donpoints = 0, points = 0, items = {}}
        PLUGIN.PlayerInstances[steamID64] = vars
    end

    return vars
end

function plyMeta:PS_AddPoints( ammout )
    local pointshopVars = self:GetPointshopVars()

    if ammout < 1 then
        return false, "How."
    end

    if not IsLoaded(self) then
        local pending = GetPending(self:SteamID64())
        pending.points = pending.points + ammout
        pointshopVars.points = pointshopVars.points + ammout
    else
        self:PS_SetPoints(pointshopVars.points + ammout)
    end

    if callback then
        callback( self )
    end

    return true, ammout .. " points added !pointshop to open a pointshop"
end

function plyMeta:PS_SetPoints( value )
    -- An absolute value cannot be saved before the stored one is known.
    if not IsLoaded(self) then return false end
	local steamID64 = self:SteamID64()
    local pointshopVars = self:GetPointshopVars()

    local updateQuery = mysql:Update("hg_pointshop")
		updateQuery:Update("points", value)
		updateQuery:Where("steamid", steamID64)
	updateQuery:Execute()

    pointshopVars.points = value

    return true
end

function plyMeta:PS_TakePoints( ammout, callback )
    -- Not user-facing: NET_BuyItem refuses players that are not loaded before getting here.
    if not IsLoaded(self) then return false, "Pointshop data is not loaded." end
    local pointshopVars = self:GetPointshopVars()

    if ammout > pointshopVars.points then
        return false, "Not enough ZPoints."
    end

    self:PS_SetPoints(pointshopVars.points - ammout)

    if callback then
        callback( self )
    end

    return true, ammout .. " ZPoints spent."
end

-- ATTACK THE D POINT

function plyMeta:PS_AddDPoints( ammout )
    local pointshopVars = self:GetPointshopVars()

    if ammout < 1 then
        return false, "How."
    end

    if not IsLoaded(self) then
        local pending = GetPending(self:SteamID64())
        pending.donpoints = pending.donpoints + ammout
        pointshopVars.donpoints = pointshopVars.donpoints + ammout
    else
        self:PS_SetDPoints(pointshopVars.donpoints + ammout)
    end

    if callback then
        callback( self )
    end

    return true, ammout .. " DZPoints added !pointshop to open a pointshop"
end

function plyMeta:PS_SetDPoints( value )
    -- An absolute value cannot be saved before the stored one is known.
    if not IsLoaded(self) then return false end
	local steamID64 = self:SteamID64()
    local pointshopVars = self:GetPointshopVars()

    local updateQuery = mysql:Update("hg_pointshop")
		updateQuery:Update("donpoints", value)
		updateQuery:Where("steamid", steamID64)
	updateQuery:Execute()

    pointshopVars.donpoints = value

    return true
end

function plyMeta:PS_TakeDPoints( ammout, callback )
    -- Not user-facing: NET_BuyItem refuses players that are not loaded before getting here.
    if not IsLoaded(self) then return false, "Pointshop data is not loaded." end
    local pointshopVars = self:GetPointshopVars()

    if ammout > pointshopVars.donpoints then
        return false, "Not enough DZPoints."
    end

    self:PS_SetDPoints(pointshopVars.donpoints - ammout)

    if callback then
        callback( self )
    end

    return true, ammout .. " DZPoints spent."
end

-- Items functions

function plyMeta:PS_SetItems( tItems )
    local steamID64 = self:SteamID64()
    local pointshopVars = self:GetPointshopVars()

    pointshopVars.items = tItems

    -- Before the load the list is only this session's; PS_AddItem keeps the additions for later.
    if not IsLoaded(self) then return end

    local updateQuery = mysql:Update("hg_pointshop")
		updateQuery:Update("items", util.TableToJSON(tItems))
		updateQuery:Where("steamid", steamID64)
	updateQuery:Execute()
end

function plyMeta:PS_AddItem( uid )
    if not hg.PointShop.Items[uid] then return end
    local pointshopVars = self:GetPointshopVars()

    pointshopVars.items[ uid ] = true

    if not IsLoaded(self) then
        GetPending(self:SteamID64()).items[ uid ] = true
    end

    self:PS_SetItems(pointshopVars.items)
end

function plyMeta:PS_HasItem( uid )
    local pointshopVars = self:GetPointshopVars()
    --PrintTable(pointshopVars)
    if !pointshopVars then return false end
    return pointshopVars.items[ uid ] or false
end

--print(Player(2):PS_HasItem( "test_item_1" ))

-- networking and other

util.AddNetworkString("hg_pointshop_net")

function PLUGIN:NET_SendPointShopVars( ply )

    net.Start( "hg_pointshop_net" )
        net.WriteTable( ply:GetPointshopVars() )
    net.Send( ply )
end

--PLUGIN:NET_SendPointShopVars( Player(2) )

util.AddNetworkString("hg_pointshop_send_notificate")

function PLUGIN:NET_BuyItem( ply, uid )
    -- Buying needs the saved points (this used to require the mysqloo binary, which broke sqlite).
    if not IsValid(ply) or not IsLoaded(ply) then return end
    if not isstring(uid) or not hg.PointShop.Items[uid] then print(ply, "[PS-ZCity] The player is trying to buy invalid item.", "UID: "..tostring(uid) ) return end
    if hg.PointShop.Items[uid].ISDONATE then return end
    if ply:PS_HasItem( uid ) then PLUGIN:NET_SendPointShopVars( ply ) return end

    local yes = false
    local reason = ""

    if hg.PointShop.Items[uid].ISDONATE then
        yes, reason = ply:PS_TakeDPoints(hg.PointShop.Items[uid].PRICE, function() ply:PS_AddItem( uid ) end)
    else
        yes, reason = ply:PS_TakePoints(hg.PointShop.Items[uid].PRICE, function() ply:PS_AddItem( uid ) end)
    end
    
    net.Start( "hg_pointshop_send_notificate" )
        net.WriteString(reason)
    net.Send( ply )

    PLUGIN:NET_SendPointShopVars( ply )
end

function PLUGIN:NET_GetBuyedItems( ply )
    PLUGIN:NET_SendPointShopVars( ply )
end

net.Receive("hg_pointshop_net",function( _, ply )
    if not IsValid(ply) then return end
    if ply.PSNetCD and ply.PSNetCD > CurTime() then return end

    ply.PSNetCD = CurTime() + 0.01

    -- every request can reach the database: allow a few quick ones (shop + appearance editor), not a flood
    local NG = hg.NetGuard
    if NG and not NG.Allow(ply, "hg_pointshop_net", 0.5, 3) then return end

    local str = net.ReadString()
    local funcstring = PLUGIN[ "NET_" .. str ]

    if not isfunction(funcstring) then print(ply, "[PS-ZCity] Player trying to call an invalid function!", "NAME: "..str ) return end
    local vars = net.ReadTable()
    if table.Count(vars) > 5 then print(ply, "[PS-ZCity] The player is trying to send a bunch of vars to the net.", "NAME: "..str ) return end

    funcstring( PLUGIN, ply, unpack(vars) )
end)

hook.Add("HG_PlayerSay","OpenPointShop",function(ply, txtTbl, txt)
    if txt == "!pointshop" then
        ply:ConCommand("hg_pointshop")
    end
end)