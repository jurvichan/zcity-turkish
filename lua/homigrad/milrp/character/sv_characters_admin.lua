-- Military RP characters: staff console commands (server). Contract: docs/milrp/contracts/character.md
--   mrp_char_setrank <charId> <rankId>                       rank change (promotion or demotion)
--   mrp_char_setunit <charId> <unitId | none>                unit assignment
--   mrp_char_specialty <grant | revoke> <charId> <id>        specialty
--   mrp_whitelist <add | remove> <steamid64> <faction> [branch]   superadmin / server console only
--   mrp_char_find <part of a name>                           admin / server console only
-- Rank, unit and specialty changes are allowed for the server console and superadmins, and for anyone whose
-- active character hg.MRP.Permissions allows (C.Authorize). Every change goes to mrp_audit_log.
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Characters = hg.MRP.Characters or {}

local C = hg.MRP.Characters
local NG = hg.NetGuard

-- one line in the caller's language: their console, or the server console
local function Reply(ply, key, ...)
	if IsValid(ply) then
		local lang = hg.Lang and hg.Lang.LFor and hg.Lang.Get and hg.Lang.LFor(hg.Lang.Get(ply), key, ...)
		ply:PrintMessage(HUD_PRINTCONSOLE, lang or hg.L(key, ...))
	else
		print(hg.L(key, ...))
	end
end

local function Actor(ply)
	return IsValid(ply) and ply or "console"
end

local function Allowed(ply)
	if not IsValid(ply) then return true end
	return NG.Allow(ply, "mrp_char_admin_cmd", 1, 3)
end

local function Answer(ply)
	return function(ok, reasonKey)
		Reply(ply, ok and "milrp.char_cmd_done" or (reasonKey or "milrp.char_err_db"))
	end
end

-- Looks the character up, asks C.Authorize, then runs change(charId, value, actor, cb).
local function AuthorizedChange(ply, kind, charId, value, change)
	charId = NG.ToInt(charId, 1, 2147483647)
	if not charId then Reply(ply, "milrp.char_err_not_found") return end

	-- decided now: a player who leaves before the lookup returns must never become "console"
	local fromConsole = not IsValid(ply)

	C.Fetch(charId, function(char)
		if not fromConsole and not IsValid(ply) then return end
		if not char then Reply(ply, "milrp.char_err_not_found") return end

		local actor = fromConsole and "console" or ply
		local ok, reasonKey = C.Authorize(actor, kind, char, value)
		if not ok then Reply(ply, reasonKey or "milrp.char_err_denied") return end

		change(charId, value, actor, Answer(ply))
	end)
end

concommand.Add("mrp_char_setrank", function(ply, _, args)
	if not Allowed(ply) then return end
	if not args[1] or not args[2] then Reply(ply, "milrp.char_cmd_usage_setrank") return end

	AuthorizedChange(ply, "rank", args[1], args[2], C.SetRank)
end)

concommand.Add("mrp_char_setunit", function(ply, _, args)
	if not Allowed(ply) then return end
	if not args[1] or not args[2] then Reply(ply, "milrp.char_cmd_usage_setunit") return end

	local unitId = args[2] ~= "none" and args[2] or nil
	AuthorizedChange(ply, "unit", args[1], unitId, C.SetUnit)
end)

concommand.Add("mrp_char_specialty", function(ply, _, args)
	if not Allowed(ply) then return end

	local mode = args[1]
	if (mode ~= "grant" and mode ~= "revoke") or not args[2] or not args[3] then
		Reply(ply, "milrp.char_cmd_usage_specialty")
		return
	end

	AuthorizedChange(ply, "specialty", args[2], args[3], mode == "grant" and C.GrantSpecialty or C.RevokeSpecialty)
end)

concommand.Add("mrp_whitelist", function(ply, _, args)
	if not Allowed(ply) then return end
	if IsValid(ply) and not ply:IsSuperAdmin() then Reply(ply, "milrp.char_err_denied") return end

	local mode = args[1]
	if (mode ~= "add" and mode ~= "remove") or not args[2] or not args[3] then
		Reply(ply, "milrp.char_cmd_usage_whitelist")
		return
	end

	local fn = mode == "add" and C.WhitelistAdd or C.WhitelistRemove
	fn(args[2], args[3], args[4] or "", Actor(ply), Answer(ply))
end)

concommand.Add("mrp_char_find", function(ply, _, args)
	if not Allowed(ply) then return end
	if IsValid(ply) and not ply:IsAdmin() then Reply(ply, "milrp.char_err_denied") return end

	local pattern = table.concat(args, " ")
	if pattern == "" then Reply(ply, "milrp.char_cmd_usage_find") return end

	C.FindByName(pattern, function(list)
		if #list == 0 then Reply(ply, "milrp.char_cmd_find_none") return end

		for _, char in ipairs(list) do
			Reply(ply, "milrp.char_cmd_find_entry", char.id, char.name, char.steamid64, char.faction, char.branch, char.rank, char.unit or "-", char.status)
		end
	end)
end)
