-- Military RP characters: networking (server). Contract: docs/milrp/contracts/character.md
-- Every request is typed, size-capped, rate-limited per player (hg.NetGuard) and validated again by
-- hg.MRP.Characters.Create / Select / Delete, which trust nothing the client sends.
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Characters = hg.MRP.Characters or {}

local C = hg.MRP.Characters
local NG = hg.NetGuard

util.AddNetworkString(C.NET_CREATE)
util.AddNetworkString(C.NET_SELECT)
util.AddNetworkString(C.NET_DELETE)
util.AddNetworkString(C.NET_SYNC)
util.AddNetworkString(C.NET_STATE)
util.AddNetworkString(C.NET_RESULT)

local MAX_ID = 2147483647
local MAX_LIST = 255

local function WriteId(s)
	net.WriteString(string.sub(isstring(s) and s or "", 1, 32))
end

-- Full own state to one player. Small: a few characters and the faction/branch options.
function C.PushState(ply)
	if not IsValid(ply) or ply:IsBot() then return end

	local loaded = C.IsLoaded(ply)
	local chars = loaded and C.GetAll(ply) or {}
	local active = C.GetActive(ply)
	local nameMin, nameMax = C.GetNameLimits()
	local st = C.Players[ply:SteamID64() or ""]

	net.Start(C.NET_STATE)
		net.WriteBool(loaded)
		net.WriteBool(C.IsReady())
		net.WriteUInt(C.GetSlots(), 8)
		net.WriteUInt(nameMin, 8)
		net.WriteUInt(nameMax, 8)
		net.WriteUInt(active and active.id or 0, 32)
		net.WriteFloat(st and st.nextSwitch or 0)

		local count = math.min(#chars, MAX_LIST)
		net.WriteUInt(count, 8)
		for i = 1, count do
			local char = chars[i]
			net.WriteUInt(char.id, 32)
			net.WriteUInt(math.Clamp(char.slot, 0, 255), 8)
			net.WriteString(char.name)
			WriteId(char.faction)
			WriteId(char.branch)
			WriteId(char.rank)
			WriteId(char.unit)
			WriteId(char.status)

			local specs = {}
			for id in pairs(char.specialties) do specs[#specs + 1] = id end
			table.sort(specs)

			local specCount = math.min(#specs, MAX_LIST)
			net.WriteUInt(specCount, 8)
			for j = 1, specCount do WriteId(specs[j]) end

			net.WriteUInt(math.Clamp(char.createdAt, 0, 4294967295), 32)
			net.WriteUInt(math.Clamp(char.lastSeenAt, 0, 4294967295), 32)
		end

		local options = loaded and C.ListBranches() or {}
		local optionCount = math.min(#options, MAX_LIST)
		net.WriteUInt(optionCount, 8)
		for i = 1, optionCount do
			local option = options[i]
			local allowed, reason = C.CanUseBranch(ply, option.faction, option.branch)
			WriteId(option.faction)
			WriteId(option.branch)
			net.WriteBool(allowed)
			net.WriteBool(C.IsWhitelistOnly(option.faction, option.branch))
			net.WriteString(allowed and "" or (reason or ""))
		end
	net.Send(ply)
end

local function SendResult(ply, op, ok, reasonKey, charId)
	if not IsValid(ply) then return end

	net.Start(C.NET_RESULT)
		net.WriteUInt(op, 2)
		net.WriteBool(ok and true or false)
		net.WriteString(isstring(reasonKey) and reasonKey or "")
		net.WriteUInt(charId or 0, 32)
	net.Send(ply)
end

NG.Receive(C.NET_SYNC, function(_, ply)
	C.PushState(ply)
end, {interval = 1, burst = 3, maxBytes = 8})

NG.Receive(C.NET_CREATE, function(_, ply)
	-- name: raw bytes are capped here; the name rules are checked in C.Create
	local name = NG.ReadString(192)
	local factionId = NG.ReadString(32)
	local branchId = NG.ReadString(32)

	if not name or not factionId or not branchId then
		NG.Flag(ply, C.NET_CREATE, "bad field")
		return
	end

	C.Create(ply, {name = name, faction = factionId, branch = branchId}, function(ok, result)
		if ok then
			SendResult(ply, C.OP_CREATE, true, "milrp.char_ok_created", result.id)
		else
			SendResult(ply, C.OP_CREATE, false, result, 0)
		end
	end)
end, {interval = 3, burst = 2, maxBytes = 320})

local function ReceiveCharOp(name, op, fn, okKey)
	NG.Receive(name, function(_, ply)
		local charId = NG.ReadUInt(32, 1, MAX_ID)
		if not charId then
			NG.Flag(ply, name, "bad character id")
			return
		end

		fn(ply, charId, function(ok, reasonKey)
			SendResult(ply, op, ok, ok and okKey or reasonKey, charId)
		end)
	end, {interval = 2, burst = 2, maxBytes = 8})
end

-- looked up at call time, so a lua refresh of sv_characters.lua is picked up
ReceiveCharOp(C.NET_SELECT, C.OP_SELECT, function(...) return C.Select(...) end, "milrp.char_ok_selected")
ReceiveCharOp(C.NET_DELETE, C.OP_DELETE, function(...) return C.Delete(...) end, "milrp.char_ok_deleted")
