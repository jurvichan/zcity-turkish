-- Military RP characters (server). Contract: docs/milrp/contracts/core.md section 2 and
-- docs/milrp/contracts/character.md. Tables: migrations 2-6 in libraries/sv_database_migrations.lua.
--
-- Loading follows the "loaded" flag pattern of sv_experience.lua: nothing is written for a player before
-- their rows were read, and "not loaded" is never treated as "no characters".
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Characters = hg.MRP.Characters or {}

local C = hg.MRP.Characters
local Rules = C.Rules

C.SCHEMA_VERSION = 6 -- last migration the character tables need

local cvSlots = CreateConVar("hg_mrp_char_slots", "2", FCVAR_ARCHIVE, "Characters a player may have (Military RP).", 1, 8)
local cvNameMin = CreateConVar("hg_mrp_char_name_min", "5", FCVAR_ARCHIVE, "Minimum characters in a character name (Military RP).", 3, 32)
local cvNameMax = CreateConVar("hg_mrp_char_name_max", "32", FCVAR_ARCHIVE, "Maximum characters in a character name, at most 32 (Military RP).", 3, 32)
local cvSwitchCooldown = CreateConVar("hg_mrp_char_switch_cooldown", "60", FCVAR_ARCHIVE, "Seconds between switching to another character (Military RP; superadmins are exempt).", 0, 3600)
local cvAutoSelect = CreateConVar("hg_mrp_char_autoselect", "0", FCVAR_ARCHIVE, "1: after loading, select the character the player used last (Military RP).", 0, 1)

-- C.Players[steamid64] = { loaded, loading, chars = { [id] = char }, whitelist = { ["faction|branch"] = true },
--                          activeId, nextSwitch, creating }
C.Players = C.Players or {}
C.Locks = C.Locks or {} -- [charId] = true while a change to that character is being written

local function noop() end

local function IsPersistent()
	return (zb and zb.IsPersistent and zb.IsPersistent()) and true or false
end

local function Log(text)
	MsgC(Color(120, 200, 255), "[milrp characters] ", color_white, text, "\n")
end

function C.GetSlots()
	return cvSlots:GetInt()
end

function C.GetNameLimits()
	local minChars = cvNameMin:GetInt()
	return minChars, math.max(minChars, math.min(cvNameMax:GetInt(), Rules.MAX_NAME_CHARS))
end

-- True once the database is connected and the character tables exist.
function C.IsReady()
	return hg.db and hg.db.IsConnected and hg.db.IsConnected() and (hg.db.SchemaVersion or 0) >= C.SCHEMA_VERSION or false
end

--\\ Actors and log rows
	local function ActorId(actor)
		if IsValid(actor) and actor:IsPlayer() then return actor:SteamID64() or "unknown" end
		return "console"
	end

	local function ActorName(actor)
		if IsValid(actor) and actor:IsPlayer() then return string.sub(actor:Nick(), 1, 64) end
		return "console"
	end

	local function JSON(detail)
		if not istable(detail) then return mysql.NULL end
		return util.TableToJSON(detail) or mysql.NULL
	end

	-- Inside a transaction builder. charId may be nil (whitelist changes).
	local function TxAudit(tx, actor, action, targetSid, charId, detail)
		tx:Query("INSERT INTO `mrp_audit_log` (`actor`, `actor_name`, `action`, `target_steamid64`, `char_id`, `detail`, `created_at`) VALUES (?, ?, ?, ?, ?, ?, ?)",
			{ActorId(actor), ActorName(actor), action, targetSid or mysql.NULL, charId or mysql.NULL, JSON(detail), os.time()})
	end

	local function TxRecord(tx, charId, event, detail, actor)
		tx:Query("INSERT INTO `mrp_service_record` (`char_id`, `event`, `detail`, `actor`, `created_at`) VALUES (?, ?, ?, ?, ?)",
			{charId, event, JSON(detail), ActorId(actor), os.time()})
	end
--//

--\\ Rows
	local function IsNull(v)
		return v == nil or v == "NULL" or v == mysql.NULL
	end

	local function RowToChar(row)
		local id = tonumber(row.id)
		if not id then return nil end

		local status = tostring(row.status or "active")

		return {
			id = id,
			steamid64 = tostring(row.steamid64),
			slot = tonumber(row.slot) or 0,
			name = tostring(row.name or ""),
			faction = tostring(row.faction or ""),
			branch = tostring(row.branch or ""),
			unit = (not IsNull(row.unit) and row.unit ~= "") and tostring(row.unit) or nil,
			rank = tostring(row.rank_id or ""),
			specialties = {},
			status = C.STATUS[status] and status or "active",
			createdAt = tonumber(row.created_at) or 0,
			lastSeenAt = tonumber(row.last_seen_at) or 0,
		}
	end
--//

--\\ Lookup
	local function State(ply)
		if not IsValid(ply) or not ply:IsPlayer() then return nil end
		return C.Players[ply:SteamID64() or ""]
	end

	function C.IsLoaded(ply)
		local st = State(ply)
		return st ~= nil and st.loaded == true
	end

	function C.GetActive(ply)
		local st = State(ply)
		if not st or not st.loaded or not st.activeId then return nil end
		return st.chars[st.activeId]
	end

	-- Sorted by slot. nil while not loaded (never an empty list in that case).
	function C.GetAll(ply)
		local st = State(ply)
		if not st or not st.loaded then return nil end

		local list = {}
		for _, char in pairs(st.chars) do list[#list + 1] = char end
		table.sort(list, function(a, b) return a.slot < b.slot end)

		return list
	end

	-- The online owner of a cached character: ply, state, char.
	function C.FindOnline(charId)
		for sid, st in pairs(C.Players) do
			local char = st.loaded and st.chars[charId]
			if char then
				return player.GetBySteamID64(sid) or nil, st, char
			end
		end
	end

	-- cb(char | nil): the cached character, else the live row from the database (with specialties).
	function C.Fetch(charId, cb)
		cb = cb or noop

		local _, _, cached = C.FindOnline(charId)
		if cached then cb(cached) return end

		if not C.IsReady() then cb(nil) return end

		hg.db.Query("SELECT * FROM `mrp_characters` WHERE `id` = ? AND `deleted_at` IS NULL", {charId}, function(rows)
			local char = istable(rows) and rows[1] and RowToChar(rows[1])
			if not char then cb(nil) return end

			hg.db.Query("SELECT `specialty` FROM `mrp_char_specialties` WHERE `char_id` = ?", {charId}, function(specRows)
				for _, row in ipairs(istable(specRows) and specRows or {}) do
					if isstring(row.specialty) then char.specialties[row.specialty] = true end
				end

				-- loaded meanwhile (owner joined): prefer the cache
				local _, _, now = C.FindOnline(charId)
				cb(now or char)
			end, function() cb(nil) end)
		end, function() cb(nil) end)
	end
--//

--\\ Public (networked) fields and the client state
	local function ApplyNW(ply, char)
		ply:SetNWString(C.NW_NAME, char and char.name or "")
		ply:SetNWString(C.NW_FACTION, char and char.faction or "")
		ply:SetNWString(C.NW_BRANCH, char and char.branch or "")
		ply:SetNWString(C.NW_RANK, char and char.rank or "")
		ply:SetNWString(C.NW_UNIT, char and char.unit or "")
	end

	-- Overridden by sv_characters_net.lua; kept as a no-op so this file works alone.
	C.PushState = C.PushState or noop
--//

--\\ Whitelist and creation rights
	local function WhitelistKey(factionId, branchId)
		return factionId .. "|" .. (branchId or "")
	end

	function C.IsWhitelisted(ply, factionId, branchId)
		local st = State(ply)
		if not st or not st.loaded then return false end

		return st.whitelist[WhitelistKey(factionId, "")] == true or st.whitelist[WhitelistKey(factionId, branchId)] == true
	end

	-- May this player create a character in faction/branch? -> bool, reasonKey
	function C.CanUseBranch(ply, factionId, branchId)
		if not C.Registry() then return false, "milrp.char_err_registry" end
		if not C.GetFaction(factionId) then return false, "milrp.char_err_faction" end
		if not C.GetBranch(factionId, branchId) then return false, "milrp.char_err_branch" end

		if C.IsWhitelistOnly(factionId, branchId) and not C.IsWhitelisted(ply, factionId, branchId)
			and not (IsValid(ply) and ply:IsSuperAdmin()) then
			return false, "milrp.char_err_whitelist"
		end

		return true
	end
--//

--\\ Spawn hold (persistent mode only)
	-- A player without an active character waits as a spectator. The milrp mode already never spawns
	-- TEAM_SPECTATOR (MODE:CanSpawn and GM:PlayerDeathThink), so no change to the mode is needed.
	function C.Hold(ply)
		if not IsValid(ply) or ply:IsBot() then return end

		ply.MRP_CharHeld = true

		if ply:Team() ~= TEAM_SPECTATOR then ply:SetTeam(TEAM_SPECTATOR) end
		if ply:Alive() then ply:KillSilent() end
		ply:Spectate(OBS_MODE_ROAMING)

		if ply.ChatPrintL then
			ply:ChatPrintL("milrp.char_hold_hint")
		end
	end

	local function Release(ply, switched)
		if ply.MRP_CharHeld then
			ply.MRP_CharHeld = nil
			ply:SetTeam(0)
			if not ply:Alive() then ply:Spawn() end
			return
		end

		-- switching while alive: die quietly and come back through the mode's normal respawn delay,
		-- so switching cannot be used to skip a wound or the respawn wait
		if switched and ply:Alive() then
			ply:KillSilent()
		end
	end

	hook.Add("PlayerSpawn", "hg_mrp_char_hold", function(ply)
		if OverrideSpawn or not IsPersistent() then return end
		if not IsValid(ply) or ply:IsBot() then return end

		timer.Simple(0, function()
			if not IsValid(ply) or not ply:Alive() or OverrideSpawn then return end
			if not IsPersistent() or C.GetActive(ply) then return end

			C.Hold(ply)
		end)
	end)
--//

--\\ Loading
	local function NewState()
		return {loaded = false, loading = false, chars = {}, whitelist = {}, nextSwitch = 0}
	end

	local function FinishLoad(ply, st)
		st.loaded = true
		st.loading = false

		Log(string.format("Loaded %d character(s) of %s.", table.Count(st.chars), ply:SteamID64()))

		C.PushState(ply)
		hook.Run("HG_MRP_CharactersLoaded", ply, C.GetAll(ply))

		if cvAutoSelect:GetBool() and not st.activeId then
			local best
			for _, char in pairs(st.chars) do
				if char.status == "active" and (not best or char.lastSeenAt > best.lastSeenAt) then best = char end
			end

			if best then C.Select(ply, best.id) end
		end
	end

	function C.Load(ply)
		if not IsValid(ply) or not ply:IsPlayer() or ply:IsBot() or not C.IsReady() then return end

		local sid = ply:SteamID64()
		if not sid then return end

		local st = C.Players[sid]
		if not st then
			st = NewState()
			C.Players[sid] = st
		end

		if st.loaded or st.loading then return end
		st.loading = true

		-- every callback checks that this exact state is still the player's (they may have left and rejoined)
		local function Current()
			return IsValid(ply) and C.Players[sid] == st
		end

		local function Failed(errorText)
			if C.Players[sid] ~= st then return end
			st.loading = false
			ErrorNoHalt("[milrp characters] Could not load characters of " .. sid .. ", retrying in 30 s: " .. tostring(errorText) .. "\n")

			timer.Simple(30, function()
				if IsValid(ply) and C.Players[sid] == st and not st.loaded then C.Load(ply) end
			end)
		end

		hg.db.Query("SELECT * FROM `mrp_characters` WHERE `steamid64` = ? AND `deleted_at` IS NULL", {sid}, function(rows)
			if not Current() then return end

			local chars = {}
			for _, row in ipairs(istable(rows) and rows or {}) do
				local char = RowToChar(row)
				if char then chars[char.id] = char end
			end

			hg.db.Query("SELECT s.`char_id`, s.`specialty` FROM `mrp_char_specialties` s INNER JOIN `mrp_characters` c ON c.`id` = s.`char_id` WHERE c.`steamid64` = ? AND c.`deleted_at` IS NULL", {sid}, function(specRows)
				if not Current() then return end

				for _, row in ipairs(istable(specRows) and specRows or {}) do
					local char = chars[tonumber(row.char_id)]
					if char and isstring(row.specialty) then char.specialties[row.specialty] = true end
				end

				hg.db.Query("SELECT `faction`, `branch` FROM `mrp_whitelists` WHERE `steamid64` = ?", {sid}, function(wlRows)
					if not Current() then return end

					local whitelist = {}
					for _, row in ipairs(istable(wlRows) and wlRows or {}) do
						if isstring(row.faction) then
							whitelist[WhitelistKey(row.faction, IsNull(row.branch) and "" or tostring(row.branch))] = true
						end
					end

					st.chars = chars
					st.whitelist = whitelist
					FinishLoad(ply, st)
				end, Failed)
			end, Failed)
		end, Failed)
	end

	local function LoadEveryone()
		for _, ply in player.Iterator() do C.Load(ply) end
	end

	hook.Add("PlayerInitialSpawn", "hg_mrp_char_load", function(ply)
		C.Load(ply)
	end)

	-- tables exist only after the migrations ran; players who joined earlier are loaded here
	hook.Add("HG_DatabaseMigrated", "hg_mrp_char_load", function(version)
		if (tonumber(version) or 0) < C.SCHEMA_VERSION then
			ErrorNoHalt("[milrp characters] Schema version " .. tostring(version) .. " < " .. C.SCHEMA_VERSION .. ": characters are disabled.\n")
			return
		end

		LoadEveryone()
	end)

	hook.Add("PlayerDisconnected", "hg_mrp_char_unload", function(ply)
		local sid = ply:SteamID64()
		local st = sid and C.Players[sid]
		if not st then return end

		C.Players[sid] = nil

		local char = st.loaded and st.activeId and st.chars[st.activeId]
		if not char then return end

		hook.Run("HG_MRP_CharacterUnloaded", ply, char)
		hg.db.Query("UPDATE `mrp_characters` SET `last_seen_at` = ? WHERE `id` = ?", {os.time(), char.id})
	end)

	hook.Add("ShutDown", "hg_mrp_char_unload", function()
		if not C.IsReady() then return end

		for _, st in pairs(C.Players) do
			if st.loaded and st.activeId then
				hg.db.Query("UPDATE `mrp_characters` SET `last_seen_at` = ? WHERE `id` = ?", {os.time(), st.activeId})
			end
		end
	end)

	-- lua refresh
	if C.IsReady() then timer.Simple(0, LoadEveryone) end
--//

--\\ Create / select / delete (requests of the owner)
	-- data = { name = string, faction = id, branch = id }; cb(true, char) | cb(false, reasonKey)
	function C.Create(ply, data, cb)
		cb = cb or noop

		local st = State(ply)
		if not st or not st.loaded then cb(false, "milrp.char_err_not_loaded") return end
		if not C.IsReady() then cb(false, "milrp.char_err_db") return end
		if st.creating then cb(false, "milrp.char_err_busy") return end
		if not istable(data) then cb(false, "milrp.char_err_name_chars") return end

		local factionId, branchId = data.faction, data.branch
		if not Rules.IsId(factionId) then cb(false, "milrp.char_err_faction") return end
		if not Rules.IsId(branchId) then cb(false, "milrp.char_err_branch") return end

		local okName, name, nameKey = Rules.CheckName(data.name, C.GetNameLimits())
		if not okName then cb(false, name) return end

		local okBranch, reason = C.CanUseBranch(ply, factionId, branchId)
		if not okBranch then cb(false, reason) return end

		local rankId = C.GetStartRank(factionId, branchId)
		if not rankId then cb(false, "milrp.char_err_no_ladder") return end

		local used, count = {}, 0
		for _, char in pairs(st.chars) do
			used[char.slot] = true
			count = count + 1
		end

		local slot
		for i = 1, C.GetSlots() do
			if not used[i] then slot = i break end
		end

		if count >= C.GetSlots() or not slot then cb(false, "milrp.char_err_slots_full") return end

		local sid = ply:SteamID64()
		st.creating = true

		local function Done(ok, result)
			if C.Players[sid] == st then st.creating = nil end
			cb(ok, result)
		end

		hg.db.Query("SELECT `id` FROM `mrp_characters` WHERE `faction` = ? AND `name_key` = ?", {factionId, nameKey}, function(rows)
			if istable(rows) and rows[1] then Done(false, "milrp.char_err_name_taken") return end
			if not IsValid(ply) or C.Players[sid] ~= st then Done(false, "milrp.char_err_not_loaded") return end

			local now = os.time()
			local detail = {name = name, faction = factionId, branch = branchId, rank = rankId, slot = slot}
			local ownerQuery = " FROM `mrp_characters` WHERE `steamid64` = ? AND `slot` = ? AND `deleted_at` IS NULL"

			hg.db.Transaction(function(tx)
				tx:Query("INSERT INTO `mrp_characters` (`steamid64`, `slot`, `name`, `name_key`, `faction`, `branch`, `rank_id`, `status`, `created_at`, `last_seen_at`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
					{sid, slot, name, nameKey, factionId, branchId, rankId, "active", now, now})
				-- the new id is not known inside the transaction: take it from the row just inserted
				tx:Query("INSERT INTO `mrp_service_record` (`char_id`, `event`, `detail`, `actor`, `created_at`) SELECT `id`, ?, ?, ?, ?" .. ownerQuery,
					{"created", JSON(detail), ActorId(ply), now, sid, slot})
				tx:Query("INSERT INTO `mrp_audit_log` (`actor`, `actor_name`, `action`, `target_steamid64`, `char_id`, `detail`, `created_at`) SELECT ?, ?, ?, ?, `id`, ?, ?" .. ownerQuery,
					{ActorId(ply), ActorName(ply), "char_create", sid, JSON(detail), now, sid, slot})
			end, function(ok, errorText)
				-- a unique key failed: same name created at the same moment, or the slot was taken
				if not ok then Done(false, "milrp.char_err_db") return end

				hg.db.Query("SELECT *" .. ownerQuery, {sid, slot}, function(newRows)
					local char = istable(newRows) and newRows[1] and RowToChar(newRows[1])
					if not char then Done(false, "milrp.char_err_db") return end

					if C.Players[sid] == st then
						st.chars[char.id] = char
						if IsValid(ply) then C.PushState(ply) end
					end

					Log(string.format("%s created character #%d \"%s\" (%s/%s).", sid, char.id, char.name, factionId, branchId))
					Done(true, char)
				end, function() Done(false, "milrp.char_err_db") end)
			end)
		end, function() Done(false, "milrp.char_err_db") end)
	end

	-- cb(true) | cb(false, reasonKey)
	function C.Select(ply, charId, cb)
		cb = cb or noop

		local st = State(ply)
		if not st or not st.loaded then cb(false, "milrp.char_err_not_loaded") return end

		local char = st.chars[charId]
		if not char then cb(false, "milrp.char_err_not_found") return end
		if char.status ~= "active" then cb(false, "milrp.char_err_not_active") return end

		if st.activeId == charId then
			if IsPersistent() and ply.MRP_CharHeld then Release(ply, false) end
			cb(true)
			return
		end

		if st.activeId and CurTime() < (st.nextSwitch or 0) and not ply:IsSuperAdmin() then
			cb(false, "milrp.char_err_cooldown")
			return
		end

		local old = st.activeId and st.chars[st.activeId]

		st.activeId = charId
		st.nextSwitch = CurTime() + cvSwitchCooldown:GetFloat()
		char.lastSeenAt = os.time()

		if old then hook.Run("HG_MRP_CharacterUnloaded", ply, old) end

		ApplyNW(ply, char)

		hg.db.Transaction(function(tx)
			tx:Query("UPDATE `mrp_characters` SET `last_seen_at` = ? WHERE `id` = ?", {char.lastSeenAt, charId})
			TxAudit(tx, ply, "char_select", ply:SteamID64(), charId, old and {from = old.id} or nil)
		end)

		hook.Run("HG_MRP_CharacterLoaded", ply, char)

		if IsPersistent() then Release(ply, old ~= nil) end

		C.PushState(ply)
		cb(true)
	end

	-- Soft delete by the owner. cb(true) | cb(false, reasonKey)
	function C.Delete(ply, charId, cb)
		cb = cb or noop

		local st = State(ply)
		if not st or not st.loaded then cb(false, "milrp.char_err_not_loaded") return end
		if not C.IsReady() then cb(false, "milrp.char_err_db") return end

		local char = st.chars[charId]
		if not char then cb(false, "milrp.char_err_not_found") return end
		if C.Locks[charId] then cb(false, "milrp.char_err_busy") return end

		C.Locks[charId] = true

		local sid = ply:SteamID64()
		local detail = {name = char.name, slot = char.slot, faction = char.faction, branch = char.branch, rank = char.rank}

		hg.db.Transaction(function(tx)
			tx:Query("UPDATE `mrp_characters` SET `deleted_at` = ?, `slot` = ?, `name_key` = NULL WHERE `id` = ? AND `steamid64` = ? AND `deleted_at` IS NULL",
				{os.time(), -charId, charId, sid})
			TxRecord(tx, charId, "deleted", detail, ply)
			TxAudit(tx, ply, "char_delete", sid, charId, detail)
		end, function(ok)
			C.Locks[charId] = nil
			if not ok then cb(false, "milrp.char_err_db") return end

			if C.Players[sid] == st then
				st.chars[charId] = nil

				if st.activeId == charId then
					st.activeId = nil

					if IsValid(ply) then
						ApplyNW(ply, nil)
						hook.Run("HG_MRP_CharacterUnloaded", ply, char)
						if IsPersistent() then C.Hold(ply) end
					end
				end

				if IsValid(ply) then C.PushState(ply) end
			end

			Log(string.format("%s deleted character #%d \"%s\".", sid, charId, char.name))
			cb(true)
		end)
	end
--//

--\\ Changes by an actor (Player or "console"). These do NOT check rights: call C.Authorize first.
	-- Runs fn(char, release) with the character locked; release(ok, result) unlocks and answers cb.
	local function WithChar(charId, cb, fn)
		cb = cb or noop
		charId = tonumber(charId)

		if not charId or charId < 1 or charId % 1 ~= 0 then cb(false, "milrp.char_err_not_found") return end
		if not C.IsReady() then cb(false, "milrp.char_err_db") return end
		if C.Locks[charId] then cb(false, "milrp.char_err_busy") return end

		C.Locks[charId] = true

		local function Finish(ok, result)
			C.Locks[charId] = nil
			cb(ok, result)
		end

		C.Fetch(charId, function(char)
			if not char then Finish(false, "milrp.char_err_not_found") return end
			fn(char, Finish)
		end)
	end

	-- After a successful write: update the cached copy of an online owner and tell everyone who listens.
	local function Changed(charId, field, apply)
		local ply, st, char = C.FindOnline(charId)
		if not char then return end

		local old, new = apply(char)

		if IsValid(ply) then
			if st.activeId == charId then ApplyNW(ply, char) end
			hook.Run("HG_MRP_CharacterChanged", ply, char, field, old, new)
			C.PushState(ply)
		end
	end

	function C.SetRank(charId, rankId, actor, cb)
		WithChar(charId, cb, function(char, done)
			local reg = C.Registry()
			local branch = C.GetBranch(char.faction, char.branch)
			if not reg or not branch or not isstring(branch.rankLadder) then done(false, "milrp.char_err_no_ladder") return end

			local ladder = branch.rankLadder
			local okGet, def = pcall(reg.Ranks.Get, ladder, rankId)
			if not Rules.IsId(rankId) or not okGet or not istable(def) then done(false, "milrp.char_err_rank") return end
			if rankId == char.rank then done(false, "milrp.char_err_same") return end

			local okCmp, cmp = pcall(reg.Ranks.Compare, ladder, rankId, char.rank)
			local event = (okCmp and cmp == -1) and "demotion" or "promotion"
			local old = char.rank
			local detail = {from = old, to = rankId}

			hg.db.Transaction(function(tx)
				tx:Query("UPDATE `mrp_characters` SET `rank_id` = ? WHERE `id` = ?", {rankId, char.id})
				TxRecord(tx, char.id, event, detail, actor)
				TxAudit(tx, actor, "char_rank", char.steamid64, char.id, detail)
			end, function(ok)
				if not ok then done(false, "milrp.char_err_db") return end

				Changed(char.id, "rank", function(c)
					local prev = c.rank
					c.rank = rankId
					return prev, rankId
				end)

				done(true)
			end)
		end)
	end

	-- unitId nil or "" removes the character from their unit.
	function C.SetUnit(charId, unitId, actor, cb)
		WithChar(charId, cb, function(char, done)
			if unitId == "" then unitId = nil end

			if unitId ~= nil then
				local reg = C.Registry()
				if not Rules.IsId(unitId) or not reg or not reg.Units then done(false, "milrp.char_err_unit") return end

				local okGet, def = pcall(reg.Units.Get, char.faction, unitId)
				if not okGet or not istable(def) then done(false, "milrp.char_err_unit") return end
				-- a unit that names its branch only takes characters of that branch
				if isstring(def.branch) and def.branch ~= char.branch then done(false, "milrp.char_err_unit") return end
			end

			if unitId == char.unit then done(false, "milrp.char_err_same") return end

			local detail = {from = char.unit, to = unitId}

			hg.db.Transaction(function(tx)
				tx:Query("UPDATE `mrp_characters` SET `unit` = ? WHERE `id` = ?", {unitId or mysql.NULL, char.id})
				TxRecord(tx, char.id, "unit_change", detail, actor)
				TxAudit(tx, actor, "char_unit", char.steamid64, char.id, detail)
			end, function(ok)
				if not ok then done(false, "milrp.char_err_db") return end

				Changed(char.id, "unit", function(c)
					local prev = c.unit
					c.unit = unitId
					return prev, unitId
				end)

				done(true)
			end)
		end)
	end

	local function ChangeSpecialty(charId, specialtyId, actor, cb, grant)
		WithChar(charId, cb, function(char, done)
			local reg = C.Registry()
			if not Rules.IsId(specialtyId) or not reg or not reg.Specialties then done(false, "milrp.char_err_specialty") return end

			if grant then
				local okGet, def = pcall(reg.Specialties.Get, specialtyId)
				if not okGet or not istable(def) then done(false, "milrp.char_err_specialty") return end

				-- a branch that lists its specialties only allows those
				local branch = C.GetBranch(char.faction, char.branch)
				if branch and istable(branch.specialties) and #branch.specialties > 0 then
					local allowed = false
					for _, id in ipairs(branch.specialties) do
						if id == specialtyId then allowed = true break end
					end
					if not allowed then done(false, "milrp.char_err_specialty") return end
				end

				if char.specialties[specialtyId] then done(false, "milrp.char_err_same") return end
			elseif not char.specialties[specialtyId] then
				done(false, "milrp.char_err_same")
				return
			end

			local detail = {specialty = specialtyId}

			hg.db.Transaction(function(tx)
				if grant then
					tx:Query("INSERT INTO `mrp_char_specialties` (`char_id`, `specialty`, `granted_by`, `granted_at`) VALUES (?, ?, ?, ?)",
						{char.id, specialtyId, ActorId(actor), os.time()})
				else
					tx:Query("DELETE FROM `mrp_char_specialties` WHERE `char_id` = ? AND `specialty` = ?", {char.id, specialtyId})
				end

				TxRecord(tx, char.id, grant and "specialty_grant" or "specialty_revoke", detail, actor)
				TxAudit(tx, actor, grant and "char_specialty_grant" or "char_specialty_revoke", char.steamid64, char.id, detail)
			end, function(ok)
				if not ok then done(false, "milrp.char_err_db") return end

				Changed(char.id, "specialties", function(c)
					local prev = table.Copy(c.specialties)
					c.specialties[specialtyId] = grant or nil
					return prev, table.Copy(c.specialties)
				end)

				done(true)
			end)
		end)
	end

	function C.GrantSpecialty(charId, specialtyId, actor, cb)
		ChangeSpecialty(charId, specialtyId, actor, cb, true)
	end

	function C.RevokeSpecialty(charId, specialtyId, actor, cb)
		ChangeSpecialty(charId, specialtyId, actor, cb, false)
	end

	-- Staff tools: live characters whose name contains pattern (case-folded), online or not. cb(list of char, max 50)
	function C.FindByName(pattern, cb)
		cb = cb or noop
		if not isstring(pattern) or not C.IsReady() then cb({}) return end

		local key = Rules.Fold(string.Trim(pattern))
		if #key < 2 or #key > Rules.MAX_NAME_BYTES then cb({}) return end

		key = key:gsub("!", "!!"):gsub("%%", "!%%"):gsub("_", "!_")

		hg.db.Query("SELECT * FROM `mrp_characters` WHERE `deleted_at` IS NULL AND `name_key` LIKE ? ESCAPE '!' ORDER BY `name_key` LIMIT 50", {"%" .. key .. "%"}, function(rows)
			local list = {}
			for _, row in ipairs(istable(rows) and rows or {}) do
				local char = RowToChar(row)
				if char then
					local _, _, cached = C.FindOnline(char.id)
					list[#list + 1] = cached or char
				end
			end

			cb(list)
		end, function() cb({}) end)
	end

	-- Who may change what: console and superadmins always; anyone else through hg.MRP.Permissions with
	-- their own active character. kind: "rank" | "unit" | "specialty". -> bool, reasonKey
	function C.Authorize(actor, kind, targetChar, value)
		if actor == "console" or (IsValid(actor) and actor:IsPlayer() and actor:IsSuperAdmin()) then return true end
		if not IsValid(actor) or not actor:IsPlayer() then return false, "milrp.char_err_denied" end

		local actorChar = C.GetActive(actor)
		local perms = hg.MRP and hg.MRP.Permissions
		if not actorChar or not perms or not istable(targetChar) then return false, "milrp.char_err_denied" end

		local fn = (kind == "rank" and perms.CanPromote) or (kind == "unit" and perms.CanAssignUnit)
			or (kind == "specialty" and perms.CanGrantSpecialty)
		if not isfunction(fn) then return false, "milrp.char_err_denied" end

		local ok, allowed, reason = pcall(fn, actorChar, targetChar, value)
		if not ok then return false, "milrp.char_err_denied" end
		if allowed then return true end

		return false, isstring(reason) and reason or "milrp.char_err_denied"
	end
--//

--\\ Whitelist entries (staff). branchId nil or "" = the whole faction. cb(true) | cb(false, reasonKey)
	local function ChangeWhitelist(steamid64, factionId, branchId, actor, cb, add)
		cb = cb or noop
		branchId = branchId or ""

		if not isstring(steamid64) or not steamid64:find("^%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d$") then cb(false, "milrp.char_err_steamid") return end
		if not C.IsReady() then cb(false, "milrp.char_err_db") return end
		if not C.Registry() then cb(false, "milrp.char_err_registry") return end
		if not Rules.IsId(factionId) or not C.GetFaction(factionId) then cb(false, "milrp.char_err_faction") return end
		if branchId ~= "" and (not Rules.IsId(branchId) or not C.GetBranch(factionId, branchId)) then cb(false, "milrp.char_err_branch") return end

		hg.db.Query("SELECT `id` FROM `mrp_whitelists` WHERE `steamid64` = ? AND `faction` = ? AND `branch` = ?", {steamid64, factionId, branchId}, function(rows)
			local exists = istable(rows) and rows[1] ~= nil
			if exists == add then cb(false, "milrp.char_err_same") return end

			local detail = {faction = factionId, branch = branchId}

			hg.db.Transaction(function(tx)
				if add then
					tx:Query("INSERT INTO `mrp_whitelists` (`steamid64`, `faction`, `branch`, `added_by`, `added_at`) VALUES (?, ?, ?, ?, ?)",
						{steamid64, factionId, branchId, ActorId(actor), os.time()})
				else
					tx:Query("DELETE FROM `mrp_whitelists` WHERE `steamid64` = ? AND `faction` = ? AND `branch` = ?", {steamid64, factionId, branchId})
				end

				TxAudit(tx, actor, add and "whitelist_add" or "whitelist_remove", steamid64, nil, detail)
			end, function(ok)
				if not ok then cb(false, "milrp.char_err_db") return end

				local st = C.Players[steamid64]
				if st and st.loaded then
					st.whitelist[WhitelistKey(factionId, branchId)] = add or nil

					local ply = player.GetBySteamID64(steamid64)
					if IsValid(ply) then C.PushState(ply) end
				end

				cb(true)
			end)
		end, function() cb(false, "milrp.char_err_db") end)
	end

	function C.WhitelistAdd(steamid64, factionId, branchId, actor, cb)
		ChangeWhitelist(steamid64, factionId, branchId, actor, cb, true)
	end

	function C.WhitelistRemove(steamid64, factionId, branchId, actor, cb)
		ChangeWhitelist(steamid64, factionId, branchId, actor, cb, false)
	end
--//

--\\ Death: a service record entry; the character stays active and respawns (owner's decision)
	hook.Add("PlayerDeath", "hg_mrp_char_death", function(ply, inflictor, attacker)
		if not IsPersistent() or not C.IsReady() then return end

		local char = C.GetActive(ply)
		if not char then return end

		-- at most one entry per 5 s, whatever re-fires the hook
		if (ply.MRP_CharDeathLogged or 0) > CurTime() then return end
		ply.MRP_CharDeathLogged = CurTime() + 5

		local detail = {}
		if IsValid(attacker) and attacker:IsPlayer() then
			detail.attacker = attacker == ply and "self" or attacker:SteamID64()
			local attackerChar = attacker ~= ply and C.GetActive(attacker)
			if attackerChar then detail.attacker_char = attackerChar.id end
		elseif IsValid(attacker) then
			detail.attacker = attacker:GetClass()
		end

		hg.db.Transaction(function(tx)
			TxRecord(tx, char.id, "death", detail, "console")
		end)
	end)
--//
