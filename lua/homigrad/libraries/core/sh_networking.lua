zb = zb or {}

--\\ Delta netvars
    --[[
        Some netvars (inventory) are big tables what change often, sending them fully every time is stupid.
        So table is sent fully only once, after that SetNetVar sends only what changed (delta).

        Delta works 2 levels deep: var[category][key] = value
            Inventory.Weapons["weapon_ak74"] = ent  -> category "Weapons", key "weapon_ak74"
            Inventory.Ammo[5] = 30                  -> category "Ammo", key 5
        If value is a table (weapon info) it's compared deeply, but sent whole.

        Server keeps a copy of what clients already have (zb.net.sent[ent][key]),
        diffs new value with it and broadcasts only changed/removed keys.
        New clients get this copy fully through SyncVars, so everyone has the same table.

        On client table is patched in place and OnNetVarSet is called like before,
        so all old code with SetNetVar/GetNetVar works without changes :D
    --]]

    -- key == nil - whole category, value == nil - remove it
    local function ApplyDelta(tbl, category, key, value)
        if key == nil then tbl[category] = value return end
        if !istable(tbl[category]) then tbl[category] = {} end

        tbl[category][key] = value
    end
--//

--\\ Organism wire schemas (used by sv_organism.lua and cl_statistics.lua)
    --[[
        "organism_send_typed" sends organism fields by position instead of net.WriteTable,
        so key names are not on the wire. Both realms read the field order from here, so it
        can never differ between server and client. Values still go through net.WriteType,
        so a field keeps whatever type it has (nil, bool, number, string, entity, table).

        Append new fields at the END of a list. Adding a field changes the count the client
        checks, so a client with an old list drops the message instead of misreading it.
    --]]
    zb.net = zb.net or {}
    zb.net.OrganismSchemas = {
        -- 1: full organism, sent to the owner (and to spectators of the owner)
        {
            "alive", "otrub", "stamina", "immobilization", "adrenaline", "adrenalineAdd",
            "analgesia", "lleg", "rleg", "rarm", "larm", "pelvis", "skull", "chest",
            "internalBleed", "internalBleedHeal", "disorientation", "brain", "o2", "CO",
            "blood", "bloodtype", "bleed", "hurt", "pain", "shock", "pulse", "heartbeat",
            "timeValue", "holdingbreath", "arteria", "recoilmul", "meleespeed", "temperature",
            "canmove", "fear", "llegdislocation", "rlegdislocation", "rarmdislocation",
            "larmdislocation", "jawdislocation", "llegamputated", "rlegamputated",
            "rarmamputated", "larmamputated", "headamputated", "lungsfunction",
            "consciousness", "assimilated", "berserk", "noradrenaline", "LodgedEntities",
            "CantCheckPulse", "blindness", "critical", "incapacitated", "berserkActive2",
            "noradrenalineActive", "superfighter",
        },
        -- 2: bare info, sent to everyone in PVS except the owner
        {
            "alive", "otrub", "bloodtype", "pulse", "blood", "heartbeat", "analgesia", "o2",
            "timeValue", "superfighter", "lungsfunction", "lleg", "rleg", "rarm", "larm",
            "llegdislocation", "rlegdislocation", "rarmdislocation", "larmdislocation",
            "jawdislocation", "llegamputated", "rlegamputated", "rarmamputated",
            "larmamputated", "headamputated", "LodgedEntities", "berserkActive2",
            "CantCheckPulse", "noradrenalineActive",
        },
    }
--//

if (CLIENT) then
    local entityMeta = FindMetaTable("Entity")
    local playerMeta = FindMetaTable("Player")

    zb.net = zb.net or {}
    zb.net.globals = zb.net.globals or {}

    net.Receive("zbGlobalVarSet", function()
        local key, var = net.ReadString(), net.ReadType()

    	zb.net.globals[key] = var

        hook.Run("OnGlobalVarSet", key, var)
    end)

    net.Receive("zbNetVarSet", function()
        local index = net.ReadUInt(16)

		local key = net.ReadString()
    	local var = net.ReadType()
		
        zb.net[index] = zb.net[index] or {}
        zb.net[index][key] = var

		-- print(index, key)
		
		if IsValid(Entity(index)) then
			hook.Run("OnNetVarSet", index, key, var)
		else
			zb.net[index].waiting = true
		end
    end)

    net.Receive("zbNetVarDelta", function()
        local index = net.ReadUInt(16)
        local key = net.ReadString()

        zb.net[index] = zb.net[index] or {}
        if !istable(zb.net[index][key]) then zb.net[index][key] = {} end

        local var = zb.net[index][key]
        for i = 1, net.ReadUInt(16) do
            local category, k, value = net.ReadType(), net.ReadType(), net.ReadType()
            ApplyDelta(var, category, k, value)
        end

        if IsValid(Entity(index)) then
            hook.Run("OnNetVarSet", index, key, var)
        else
            zb.net[index].waiting = true
        end
    end)

    net.Receive("zbNetVarDelete", function()
    	zb.net[net.ReadUInt(16)] = nil
    end)

    net.Receive("zbLocalVarSet", function()
    	local key = net.ReadString()
    	local var = net.ReadType()

    	zb.net[LocalPlayer():EntIndex()] = zb.net[LocalPlayer():EntIndex()] or {}
    	zb.net[LocalPlayer():EntIndex()][key] = var

    	hook.Run("OnLocalVarSet", key, var)
    end)

    function GetNetVar(key, default) -- luacheck: globals GetNetVar
    	local value = zb.net.globals[key]

    	return value != nil and value or default
    end

    function entityMeta:GetNetVar(key, default)
    	local index = self:EntIndex()

    	if (zb.net[index] and zb.net[index][key] != nil) then
    		return zb.net[index][key]
    	end

    	return default
    end

    playerMeta.GetLocalVar = entityMeta.GetNetVar

	hook.Add("InitPostEntity", "OnRequestFullUpdate_zb", function()
		LocalPlayer():SyncVars()
	end)

	function playerMeta:SyncVars()
		net.Start("ZB_request_fullupdate")
		net.SendToServer()
	end
else
	util.AddNetworkString("ZB_request_fullupdate")

	net.Receive("ZB_request_fullupdate",function(len,ply)
		ply.cooldown_sendnet = ply.cooldown_sendnet or 0
		if ply.cooldown_sendnet < CurTime() then
			ply.cooldown_sendnet = CurTime() + 1

			ply:SyncVars()
		end
	end)

	gameevent.Listen( "OnRequestFullUpdate" )
	hook.Add("OnRequestFullUpdate", "OnRequestFullUpdate_zb", function(data)
		local id = data.userid
		local ply = Player(id)
		if !IsValid(ply) then return end
		
		ply:SyncVars()
	end)
	
	
    local entityMeta = FindMetaTable("Entity")
    local playerMeta = FindMetaTable("Player")

    zb.net = zb.net or {}
    zb.net.list = zb.net.list or {}
    zb.net.locals = zb.net.locals or {}
    zb.net.globals = zb.net.globals or {}

    util.AddNetworkString("zbGlobalVarSet")
    util.AddNetworkString("zbLocalVarSet")
    util.AddNetworkString("zbNetVarSet")
    util.AddNetworkString("zbNetVarDelete")
    util.AddNetworkString("zbNetVarDelta")

    local hg_netvar_skip_unchanged = ConVarExists("hg_netvar_skip_unchanged") and GetConVar("hg_netvar_skip_unchanged") or CreateConVar("hg_netvar_skip_unchanged", 1, FCVAR_ARCHIVE, "Do not broadcast an entity netvar again when its value did not change since the last broadcast", 0, 1)
    local hg_netvar_sync_per_tick = ConVarExists("hg_netvar_sync_per_tick") and GetConVar("hg_netvar_sync_per_tick") or CreateConVar("hg_netvar_sync_per_tick", 0, FCVAR_ARCHIVE, "Max netvar messages sent per tick to a joining player (0 = all at once, like before)", 0, 100000)

    --\\ Net stats (hg_net_stats)
        --[[
            Counters per channel: messages and bytes (message size * recipients).
            zb.net.CountStat is called right before net.Send/Broadcast, while net.BytesWritten
            still reports the size of the message being built.
        --]]
        zb.net.stats = zb.net.stats or {}
        zb.net.statsStart = zb.net.statsStart or SysTime()

        function zb.net.CountStat(name, recipients)
            local stat = zb.net.stats[name]
            if !stat then
                stat = {msgs = 0, bytes = 0}
                zb.net.stats[name] = stat
            end

            recipients = recipients or 1
            stat.msgs = stat.msgs + recipients

            local bytes = net.BytesWritten and net.BytesWritten() or 0
            stat.bytes = stat.bytes + (bytes or 0) * recipients
        end

        -- counts something that was NOT sent (e.g. skipped unchanged netvar)
        function zb.net.CountSkip(name)
            local stat = zb.net.stats[name]
            if !stat then
                stat = {msgs = 0, bytes = 0}
                zb.net.stats[name] = stat
            end

            stat.msgs = stat.msgs + 1
        end

        -- how many players a receiver argument reaches (nil = broadcast)
        function zb.net.RecipientCount(receiver)
            if receiver == nil then return player.GetCount() end
            if istable(receiver) then return #receiver end
            if type(receiver) == "CRecipientFilter" then return receiver:GetCount() end

            return 1
        end

        concommand.Add("hg_net_stats", function(ply, cmd, args)
            if IsValid(ply) and !ply:IsSuperAdmin() then return end

            local function out(text)
                if IsValid(ply) then ply:PrintMessage(HUD_PRINTCONSOLE, text) else print(text) end
            end

            local elapsed = math.max(SysTime() - zb.net.statsStart, 0.001)
            out(string.format("[hg_net_stats] %.1f s since last reset, %d players", elapsed, player.GetCount()))
            out(string.format("%-24s %10s %10s %12s %12s", "channel", "msgs", "msgs/s", "bytes", "bytes/s"))

            local names = table.GetKeys(zb.net.stats)
            table.sort(names)
            for _, name in ipairs(names) do
                local stat = zb.net.stats[name]
                out(string.format("%-24s %10d %10.1f %12d %12.1f", name, stat.msgs, stat.msgs / elapsed, stat.bytes, stat.bytes / elapsed))
            end
            out("bytes = message size * recipients; *_skipped rows count sends that were avoided. 'hg_net_stats reset' clears.")

            if args[1] == "reset" then
                zb.net.stats = {}
                zb.net.statsStart = SysTime()
                out("[hg_net_stats] counters reset")
            end
        end)
    --//

    --\\ Delta netvars
        -- add your key here if netvar is a big table of tables and it changes often
        local DeltaVars = {
            ["Inventory"] = true,
        }

        zb.net.sent = zb.net.sent or {}

        -- deep compare; tables nested deeper than 16 levels (or cyclic) count as changed,
        -- which only costs an extra send, never a missed one
        local function IsEqual(a, b, depth)
            if a == b then return true end
            if !istable(a) or !istable(b) then return false end

            depth = (depth or 0) + 1
            if depth > 16 then return false end

            for k, v in pairs(a) do
                if !IsEqual(v, b[k], depth) then return false end
            end

            for k in pairs(b) do
                if a[k] == nil then return false end
            end

            return true
        end

        local function Copy(value)
            return istable(value) and table.Copy(value) or value
        end

        zb.net.IsEqual = IsEqual
        zb.net.Copy = Copy

        -- {category, key, value}, see ApplyDelta
        local function GetDelta(old, new)
            local delta = {}

            for category, items in pairs(new) do
                local oldItems = old[category]

                if istable(items) and istable(oldItems) then
                    for k, v in pairs(items) do
                        if !IsEqual(oldItems[k], v) then delta[#delta + 1] = {category, k, v} end
                    end

                    for k in pairs(oldItems) do
                        if items[k] == nil then delta[#delta + 1] = {category, k} end
                    end
                elseif !IsEqual(oldItems, items) then
                    delta[#delta + 1] = {category, nil, items}
                end
            end

            for category in pairs(old) do
                if new[category] == nil then delta[#delta + 1] = {category} end
            end

            return delta
        end

        function entityMeta:SendNetVarDelta(key)
            local sent = zb.net.sent[self]
            local old, new = sent and sent[key], zb.net.list[self][key]

            -- first send (or not a table), send it fully
            if !istable(old) or !istable(new) then
                if IsEqual(old, new) then return end

                zb.net.sent[self] = sent or {}
                zb.net.sent[self][key] = Copy(new)

                self:SendNetVar(key)
                return
            end

            local delta = GetDelta(old, new)
            if #delta < 1 then return end

            net.Start("zbNetVarDelta")
                net.WriteUInt(self:EntIndex(), 16)
                net.WriteString(key)
                net.WriteUInt(#delta, 16)
                for i = 1, #delta do
                    local category, k, value = delta[i][1], delta[i][2], delta[i][3]
                    net.WriteType(category)
                    net.WriteType(k)
                    net.WriteType(value)

                    ApplyDelta(old, category, k, Copy(value))
                end
            zb.net.CountStat("netvar_delta", player.GetCount())
            net.Broadcast()
        end
    --//

    local function CheckBadType(name, object)
		return false
    	--[[if (isfunction(object)) then
    		ErrorNoHalt("Net var '" .. name .. "' contains a bad object type!")

    		return true
    	elseif (istable(object)) then
    		for k, v in pairs(object) do
    			if (CheckBadType(name, k) or CheckBadType(name, v)) then
    				return true
    			end
    		end
    	end--]]
    end

    function GetNetVar(key, default)
    	local value = zb.net.globals[key]

    	return value != nil and value or default
    end

    function SetNetVar(key, value, receiver, unreliable)
    	if (CheckBadType(key, value)) then return end
    	--if (GetNetVar(key) == value) then return end
		
    	zb.net.globals[key] = value

    	net.Start("zbGlobalVarSet", unreliable)
    	net.WriteString(key)
    	net.WriteType(value)

    	zb.net.CountStat("netvar_global", zb.net.RecipientCount(receiver))

    	if (receiver == nil) then
    		net.Broadcast()
    	else
    		net.Send(receiver)
    	end
    end
	
    --\\ Full sync for a (re)joining player
        --[[
            SyncVars builds a queue of {kind, key, entity} and sends it in the same order as
            before: globals, then the player's locals, then entity vars. hg_netvar_sync_per_tick
            caps how many messages go out per tick (0 = whole queue now, the old behaviour),
            so a late joiner on a long-running server is not kicked for reliable buffer overflow.

            The queue holds keys, not values: each value is read when its message is sent.
            A var changed meanwhile was already broadcast to this player too, so reading the
            current value keeps the queued message from overwriting it with an older one.
            Delta vars (Inventory) send zb.net.sent, the copy the deltas are built from.
        --]]
        local SYNC_GLOBAL, SYNC_LOCAL, SYNC_ENTITY = 1, 2, 3
        zb.net.syncQueue = zb.net.syncQueue or {}

        local function SendSyncItem(ply, item)
            local kind, k = item[1], item[2]

            if kind == SYNC_GLOBAL then
                local v = zb.net.globals[k]
                if v == nil then return end

                net.Start("zbGlobalVarSet")
                    net.WriteString(k)
                    net.WriteType(v)
                zb.net.CountStat("netvar_sync", 1)
                net.Send(ply)
            elseif kind == SYNC_LOCAL then
                local locals = zb.net.locals[ply]
                local v = locals and locals[k]
                if v == nil then return end

                net.Start("zbLocalVarSet")
                    net.WriteString(k)
                    net.WriteType(v)
                zb.net.CountStat("netvar_sync", 1)
                net.Send(ply)
            else
                local entity = item[3]
                local data = zb.net.list[entity]
                if !data or !IsValid(entity) then return end

                local v = data[k]
                if v == nil then return end

                -- delta vars: send what other clients have, next deltas are made from it
                local sent = zb.net.sent[entity]
                if DeltaVars[k] and sent and sent[k] != nil then v = sent[k] end

                net.Start("zbNetVarSet")
                    net.WriteUInt(entity:EntIndex(), 16)
                    net.WriteString(k)
                    net.WriteType(v)
                zb.net.CountStat("netvar_sync", 1)
                net.Send(ply)
            end
        end

        local function ProcessSyncQueue(ply, budget)
            local queue = zb.net.syncQueue[ply]
            if !queue then return end

            local items = queue.items
            local pos = queue.pos
            local last = math.min(#items, pos + budget - 1)

            for i = pos, last do
                SendSyncItem(ply, items[i])
            end

            queue.pos = last + 1
            if queue.pos > #items then zb.net.syncQueue[ply] = nil end
        end

        function playerMeta:SyncVars()
            local items = {}

            for k in pairs(zb.net.globals) do
                items[#items + 1] = {SYNC_GLOBAL, k}
            end

            for k in pairs(zb.net.locals[self] or {}) do
                items[#items + 1] = {SYNC_LOCAL, k}
            end

            for entity, data in pairs(zb.net.list) do
                if (IsValid(entity)) then
                    for k in pairs(data) do
                        items[#items + 1] = {SYNC_ENTITY, k, entity}
                    end
                else
                    zb.net.list[entity] = nil
                    zb.net.sent[entity] = nil
                    if zb.net.snapshot then zb.net.snapshot[entity] = nil end
                end
            end

            -- a new sync replaces an unfinished one: it covers everything the old one would
            zb.net.syncQueue[self] = {items = items, pos = 1}

            local perTick = hg_netvar_sync_per_tick:GetInt()
            ProcessSyncQueue(self, perTick > 0 and perTick or #items)
        end

        hook.Add("Think", "ZB_netvar_sync_queue", function()
            if !next(zb.net.syncQueue) then return end

            local perTick = hg_netvar_sync_per_tick:GetInt()

            for ply in pairs(zb.net.syncQueue) do
                if !IsValid(ply) then
                    zb.net.syncQueue[ply] = nil
                else
                    ProcessSyncQueue(ply, perTick > 0 and perTick or math.huge)
                end
            end
        end)
    --//
	
    function playerMeta:GetLocalVar(key, default)
    	if (zb.net.locals[self] and zb.net.locals[self][key] != nil) then
    		return zb.net.locals[self][key]
    	end

    	return default
    end

    function playerMeta:SetLocalVar(key, value)
    	if (CheckBadType(key, value)) then return end

    	zb.net.locals[self] = zb.net.locals[self] or {}
    	zb.net.locals[self][key] = value

    	net.Start("zbLocalVarSet")
    		net.WriteString(key)
    		net.WriteType(value)
    	net.Send(self)
    end

    function entityMeta:GetNetVar(key, default)
    	if (zb.net.list[self] and zb.net.list[self][key] != nil) then
    		return zb.net.list[self][key]
    	end

    	return default
    end

    function entityMeta:SetNetVar(key, value, receiver)
    	if (CheckBadType(key, value)) then return end

		zb.net.list[self] = zb.net.list[self] or {}

		--if not hg.IsChanged(value, key, zb.net.list[self]) then return end

    	if (zb.net.list[self][key] != value) then
    		zb.net.list[self][key] = value
    	end

		if DeltaVars[key] and receiver == nil then
			self:SendNetVarDelta(key)
			return true
		end

		-- skip a broadcast that would give every client the value it already has
		if receiver == nil and hg_netvar_skip_unchanged:GetBool() then
			local snapshot = zb.net.snapshot[self]
			if snapshot and snapshot[key] != nil and IsEqual(snapshot[key], value) then
				zb.net.CountSkip("netvar_skipped")
				return false
			end
		end

		self:SendNetVar(key, receiver)
		return true
	end

    --\\ Unchanged-value skip for entity netvars (hg_netvar_skip_unchanged)
        --[[
            Callers often mutate a table in place and pass the same table again
            (owner:SetNetVar("wounds", org.wounds)), so comparing with zb.net.list would
            always say "unchanged". Instead every broadcast stores a deep copy of what was
            sent in zb.net.snapshot[ent][key], and SetNetVar compares the new value with
            that copy. In-place edits therefore show up as a difference and are sent.

            A send to specific receivers drops the snapshot for that key: the other clients
            may now be behind, so the next broadcast always goes out. Delta vars (Inventory)
            keep their own copy in zb.net.sent and are not snapshotted here.
            SetNetVar returns true when it sent (or delta-sent) something, false when skipped.
        --]]
        zb.net.snapshot = zb.net.snapshot or {}
    --//

    function entityMeta:SendNetVar(key, receiver)
    	local value = zb.net.list[self] and zb.net.list[self][key]

    	net.Start("zbNetVarSet")
    	net.WriteUInt(self:EntIndex(), 16)
    	net.WriteString(key)
    	net.WriteType(value)

    	zb.net.CountStat("netvar", zb.net.RecipientCount(receiver))

    	if (receiver == nil) then
    		net.Broadcast()

    		if !DeltaVars[key] then
    			zb.net.snapshot[self] = zb.net.snapshot[self] or {}
    			zb.net.snapshot[self][key] = Copy(value)
    		end
    	else
    		net.Send(receiver)

    		if zb.net.snapshot[self] then zb.net.snapshot[self][key] = nil end
    	end
    end

    function entityMeta:ClearNetVars(receiver)
    	if !zb.net.list[self] and !zb.net.locals[self] then return end

    	zb.net.list[self] = nil
    	zb.net.sent[self] = nil
    	zb.net.snapshot[self] = nil
    	zb.net.locals[self] = nil

    	net.Start("zbNetVarDelete")
    	net.WriteUInt(self:EntIndex(), 16)

    	if (receiver == nil) then
    		net.Broadcast()
    	else
    		net.Send(receiver)
    	end
    end
	
	hook.Add("EntityRemoved","ZB_clear_net",function(ent,fullUpdate)
		ent:ClearNetVars()
	end)

	hook.Add("PlayerDisconnected","ZB_clear_net",function(ply)
		ply:ClearNetVars()
	end)
end