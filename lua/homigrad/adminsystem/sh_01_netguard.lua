--[[
	hg.NetGuard: small shared helpers for validating client input on the server.

	Usage notes and examples live in docs/security/net-audit.md.

	Rate limiting (server):
		if not hg.NetGuard.Allow(ply, "my_message", 0.5) then return end
		-- token bucket: at most `burst` calls at once, refilled one token every `interval` seconds

	Guarded receiver (server):
		hg.NetGuard.Receive("my_message", function(len, ply) ... end, {
			interval = 0.5,  -- seconds between calls (token refill time), default 0.1
			burst = 2,       -- calls allowed at once, default 1
			maxBytes = 256,  -- drop messages bigger than this
			alive = true,    -- sender must be alive
			admin = true,    -- sender must be ply:IsAdmin()
			superadmin = true,
		})

	Validators (shared):
		hg.NetGuard.IsFinite(n)                  -- number that is not NaN / inf
		hg.NetGuard.ToInt(v, min, max)           -- integer in [min, max] or nil
		hg.NetGuard.ToNumber(v, min, max)        -- finite number in [min, max] or nil
		hg.NetGuard.IsString(s, maxLen)          -- string no longer than maxLen bytes
		hg.NetGuard.IsValidPlayer(ent)
		hg.NetGuard.CanAct(ply)                  -- valid, alive, not unconscious
		hg.NetGuard.InRange(a, b, dist)          -- both valid and within dist units

	Bounded net readers (use inside a net.Receive):
		hg.NetGuard.ReadString(maxLen)           -- nil if longer than maxLen
		hg.NetGuard.ReadFloat(min, max)          -- nil if NaN / inf / out of range
		hg.NetGuard.ReadUInt(bits, min, max)     -- nil if out of range
		hg.NetGuard.ReadInt(bits, min, max)      -- nil if out of range
		hg.NetGuard.ReadPlayer()                 -- valid player entity or nil
--]]

hg = hg or {}
hg.NetGuard = hg.NetGuard or {}

local NG = hg.NetGuard

local isnumber, isstring, IsValid = isnumber, isstring, IsValid
local math_floor, math_huge = math.floor, math.huge

--\\ Validators
	function NG.IsFinite(n)
		return isnumber(n) and n == n and n ~= math_huge and n ~= -math_huge
	end

	function NG.ToNumber(v, min, max)
		v = tonumber(v)
		if not NG.IsFinite(v) then return nil end
		if min and v < min then return nil end
		if max and v > max then return nil end

		return v
	end

	function NG.ToInt(v, min, max)
		v = NG.ToNumber(v, min, max)
		if not v or math_floor(v) ~= v then return nil end

		return v
	end

	function NG.IsString(s, maxLen)
		return isstring(s) and (not maxLen or #s <= maxLen)
	end

	function NG.IsValidPlayer(ent)
		return IsValid(ent) and ent:IsPlayer()
	end

	function NG.CanAct(ply)
		if not NG.IsValidPlayer(ply) or not ply:Alive() then return false end

		local org = ply.organism
		if org and org.otrub then return false end

		return true
	end

	function NG.InRange(a, b, dist)
		if not IsValid(a) or not IsValid(b) then return false end

		return a:GetPos():DistToSqr(b:GetPos()) <= dist * dist
	end
--//

--\\ Bounded readers
	function NG.ReadString(maxLen)
		local s = net.ReadString()
		if maxLen and #s > maxLen then return nil end

		return s
	end

	function NG.ReadFloat(min, max)
		return NG.ToNumber(net.ReadFloat(), min, max)
	end

	function NG.ReadUInt(bits, min, max)
		return NG.ToInt(net.ReadUInt(bits), min, max)
	end

	function NG.ReadInt(bits, min, max)
		return NG.ToInt(net.ReadInt(bits), min, max)
	end

	function NG.ReadPlayer()
		local ent = net.ReadEntity()
		if not NG.IsValidPlayer(ent) then return nil end

		return ent
	end
--//

if not SERVER then return end

--\\ Per-player rate limiter (token bucket)
	-- weak keys: entries go away with the player entity
	NG.Buckets = NG.Buckets or setmetatable({}, {__mode = "k"})
	NG.LastFlag = NG.LastFlag or setmetatable({}, {__mode = "k"})

	local SysTime = SysTime

	function NG.Allow(ply, key, interval, burst)
		if not IsValid(ply) then return false end

		interval = interval or 0.1
		burst = burst or 1

		local now = SysTime()
		local perPly = NG.Buckets[ply]
		if not perPly then
			perPly = {}
			NG.Buckets[ply] = perPly
		end

		local bucket = perPly[key]
		if not bucket then
			bucket = {tokens = burst, last = now}
			perPly[key] = bucket
		end

		local tokens = bucket.tokens + (now - bucket.last) / interval
		if tokens > burst then tokens = burst end
		bucket.last = now

		if tokens < 1 then
			bucket.tokens = tokens
			return false
		end

		bucket.tokens = tokens - 1
		return true
	end

	function NG.Reset(ply, key)
		local perPly = NG.Buckets[ply]
		if not perPly then return end

		if key then
			perPly[key] = nil
		else
			NG.Buckets[ply] = nil
		end
	end

	-- Logs a rejected message to the server console (at most once per 10 seconds per player and reason).
	-- It never kicks or bans: a dropped message is enough, and automatic punishment risks false positives.
	function NG.Flag(ply, name, reason)
		if not IsValid(ply) then return end

		local key = tostring(name) .. ":" .. tostring(reason)
		local perPly = NG.LastFlag[ply]
		if not perPly then
			perPly = {}
			NG.LastFlag[ply] = perPly
		end

		local now = SysTime()
		if (perPly[key] or 0) > now then return end
		perPly[key] = now + 10

		ServerLog(string.format("[NetGuard] %s (%s) rejected %s: %s\n", ply:Nick(), ply:SteamID(), tostring(name), tostring(reason)))
	end

	hook.Add("PlayerDisconnected", "hg_NetGuard_Cleanup", function(ply)
		NG.Buckets[ply] = nil
		NG.LastFlag[ply] = nil
	end)
--//

--\\ Guarded net.Receive
	function NG.Receive(name, func, opts)
		opts = opts or {}

		local interval = opts.interval or 0.1
		local burst = opts.burst or 1
		local maxBits = opts.maxBytes and opts.maxBytes * 8
		local key = "net:" .. name

		net.Receive(name, function(len, ply)
			if not NG.IsValidPlayer(ply) then return end

			if maxBits and len > maxBits then
				NG.Flag(ply, name, "oversized message")
				return
			end

			if opts.superadmin and not ply:IsSuperAdmin() then
				NG.Flag(ply, name, "not a superadmin")
				return
			end

			if opts.admin and not ply:IsAdmin() then
				NG.Flag(ply, name, "not an admin")
				return
			end

			if opts.alive and not ply:Alive() then return end

			if not NG.Allow(ply, key, interval, burst) then
				NG.Flag(ply, name, "rate limited")
				return
			end

			return func(len, ply)
		end)
	end
--//
