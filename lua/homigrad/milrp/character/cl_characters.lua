-- Military RP characters (client, data only: no drawing). Contract: docs/milrp/contracts/character.md
-- The create/select screen (lua/homigrad/milrp/character/view/, another lane) reads GetViewState() and
-- listens to HG_MRP_CharacterViewStateChanged; it sends nothing itself except through the Request* functions.
-- Until that screen exists, the console commands at the end drive the same requests.
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Characters = hg.MRP.Characters or {}

local C = hg.MRP.Characters

local PENDING_TIMEOUT = 10 -- seconds without an answer before a request counts as failed

-- Last state from the server. Fields: see GetViewState.
C.View = C.View or {
	loaded = false, ready = false, slots = 0, nameMin = 0, nameMax = 0,
	activeId = nil, switchReadyAt = 0, characters = {}, options = {},
	pending = nil, lastResult = nil,
}

local View = C.View

local function L(key, ...)
	return (hg.L and hg.L(key, ...)) or key
end

local function Changed()
	hook.Run("HG_MRP_CharacterViewStateChanged", C.GetViewState())
end

-- Always a new table; never nil. Safe to call every frame (but cache it in the screen if you can).
function C.GetViewState()
	local state = table.Copy(View)

	state.active = nil
	for _, char in ipairs(state.characters) do
		if char.id == state.activeId then state.active = char break end
	end

	state.freeSlots = math.max(state.slots - #state.characters, 0)

	return state
end

--\\ Incoming
	-- cl_ sorts before sh_ in this folder, so C.NET_* may not exist yet when this file runs:
	-- the receivers are registered once the loader finished (HomigradRun), or now on a lua refresh.
	local function OnState()
		View.loaded = net.ReadBool()
		View.ready = net.ReadBool()
		View.slots = net.ReadUInt(8)
		View.nameMin = net.ReadUInt(8)
		View.nameMax = net.ReadUInt(8)

		local activeId = net.ReadUInt(32)
		View.activeId = activeId ~= 0 and activeId or nil
		View.switchReadyAt = net.ReadFloat()

		local characters = {}
		for i = 1, net.ReadUInt(8) do
			local char = {
				id = net.ReadUInt(32),
				slot = net.ReadUInt(8),
				name = net.ReadString(),
				faction = net.ReadString(),
				branch = net.ReadString(),
				rank = net.ReadString(),
				unit = net.ReadString(),
				status = net.ReadString(),
				specialties = {},
			}
			if char.unit == "" then char.unit = nil end

			for _ = 1, net.ReadUInt(8) do
				char.specialties[net.ReadString()] = true
			end

			char.createdAt = net.ReadUInt(32)
			char.lastSeenAt = net.ReadUInt(32)
			characters[i] = char
		end
		View.characters = characters

		local options = {}
		for i = 1, net.ReadUInt(8) do
			local option = {
				faction = net.ReadString(),
				branch = net.ReadString(),
				allowed = net.ReadBool(),
				whitelistOnly = net.ReadBool(),
			}
			local reason = net.ReadString()
			option.reasonKey = reason ~= "" and reason or nil
			options[i] = option
		end
		View.options = options

		Changed()
	end

	local function OnResult()
		local op = C.OP_NAMES[net.ReadUInt(2)] or "unknown"
		local ok = net.ReadBool()
		local reasonKey = net.ReadString()
		local charId = net.ReadUInt(32)

		View.pending = nil
		View.lastResult = {op = op, ok = ok, reasonKey = reasonKey ~= "" and reasonKey or nil, charId = charId ~= 0 and charId or nil, time = CurTime()}

		-- also in the console, so the console commands give feedback before the screen exists
		if reasonKey ~= "" then
			MsgC(ok and Color(120, 220, 120) or Color(230, 120, 100), "[MRP] ", color_white, L(reasonKey), "\n")
		end

		Changed()
	end

	local function RegisterReceivers()
		net.Receive(C.NET_STATE, OnState)
		net.Receive(C.NET_RESULT, OnResult)
	end

	if C.NET_STATE then
		RegisterReceivers()
	else
		hook.Add("HomigradRun", "hg_mrp_char_net", RegisterReceivers)
	end
--//

--\\ Requests. Each returns false (and sends nothing) while another request is waiting for its answer.
	local function Begin(op)
		if View.pending then return false end

		local token = {}
		View.pending = {op = op, since = CurTime(), token = token}
		Changed()

		timer.Simple(PENDING_TIMEOUT, function()
			if View.pending and View.pending.token == token then
				View.pending = nil
				View.lastResult = {op = op, ok = false, reasonKey = "milrp.char_err_timeout", time = CurTime()}
				Changed()
			end
		end)

		return true
	end

	-- data = { name = string, faction = id, branch = id }
	function C.RequestCreate(data)
		if not istable(data) or not isstring(data.name) or not isstring(data.faction) or not isstring(data.branch) then return false end
		if #data.name > 192 or #data.faction > 32 or #data.branch > 32 then return false end
		if not Begin("create") then return false end

		net.Start(C.NET_CREATE)
			net.WriteString(data.name)
			net.WriteString(data.faction)
			net.WriteString(data.branch)
		net.SendToServer()

		return true
	end

	local function SendCharOp(op, name, charId)
		charId = tonumber(charId)
		if not charId or charId < 1 or charId % 1 ~= 0 or charId > 2147483647 then return false end
		if not Begin(op) then return false end

		net.Start(name)
			net.WriteUInt(charId, 32)
		net.SendToServer()

		return true
	end

	function C.RequestSelect(charId)
		return SendCharOp("select", C.NET_SELECT, charId)
	end

	function C.RequestDelete(charId)
		return SendCharOp("delete", C.NET_DELETE, charId)
	end

	-- Asks the server for a fresh state (sent automatically once after joining).
	function C.RequestSync()
		net.Start(C.NET_SYNC)
		net.SendToServer()
	end

	hook.Add("InitPostEntity", "hg_mrp_char_sync", function()
		timer.Simple(1, C.RequestSync)
	end)
--//

--\\ Console commands (testing until the screen exists)
	local function Print(key, ...)
		MsgC(Color(120, 200, 255), "[MRP] ", color_white, L(key, ...), "\n")
	end

	local function BySlot(slot)
		slot = tonumber(slot)
		for _, char in ipairs(View.characters) do
			if char.slot == slot then return char end
		end
	end

	concommand.Add("mrp_char_list", function()
		if not View.loaded then
			Print(View.ready and "milrp.char_list_loading" or "milrp.char_err_db")
			C.RequestSync()
			return
		end

		Print("milrp.char_list_header", #View.characters, View.slots)

		if #View.characters == 0 then Print("milrp.char_list_empty") end

		for _, char in ipairs(View.characters) do
			Print("milrp.char_list_entry", char.slot, char.id == View.activeId and "*" or " ", char.name,
				char.faction, char.branch, char.rank, char.unit or "-", L("milrp.char_status_" .. char.status))
		end

		Print("milrp.char_list_options")
		for _, option in ipairs(View.options) do
			Print(option.allowed and "milrp.char_list_option_open" or "milrp.char_list_option_locked", option.faction, option.branch)
		end
	end)

	concommand.Add("mrp_char_create", function(_, _, args)
		if not args[1] or not args[2] or not args[3] then Print("milrp.char_cmd_usage_create") return end

		if not C.RequestCreate({name = args[1], faction = args[2], branch = args[3]}) then Print("milrp.char_err_busy") end
	end)

	concommand.Add("mrp_char_select", function(_, _, args)
		local char = BySlot(args[1])
		if not char then Print("milrp.char_cmd_usage_select") return end

		if not C.RequestSelect(char.id) then Print("milrp.char_err_busy") end
	end)

	concommand.Add("mrp_char_delete", function(_, _, args)
		local char = BySlot(args[1])
		if not char or args[2] ~= "confirm" then Print("milrp.char_cmd_usage_delete") return end

		if not C.RequestDelete(char.id) then Print("milrp.char_err_busy") end
	end)
--//
