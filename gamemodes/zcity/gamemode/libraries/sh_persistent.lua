-- Persistent world switch (Military RP).
-- zb_persistent 1 turns the round-based gamemode into one endless session running zb_persistent_mode.
-- With zb_persistent 0 (default) nothing here changes any behaviour.
-- Other code must call it defensively: (zb and zb.IsPersistent and zb.IsPersistent())
-- Docs: docs/milrp/persistent-mode.md

zb = zb or {}

local cvPersistent = CreateConVar("zb_persistent", "0", bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED),
	"Persistent world: one endless session in zb_persistent_mode, no rounds, RTV or mode rotation. Restart the map after changing.", 0, 1)

function zb.IsPersistent()
	return cvPersistent:GetBool()
end

if SERVER then
	local cvMode = CreateConVar("zb_persistent_mode", "milrp", FCVAR_ARCHIVE,
		"Mode key that runs forever while zb_persistent is 1")

	local warned

	-- Mode key the persistent world runs, or nil when the session is round-based.
	-- An unknown key falls back to "milrp" (warning once); nil if that is missing too.
	function zb.GetPersistentMode()
		if not cvPersistent:GetBool() then return nil end
		if not (zb.GetMode and zb.modes) then return nil end

		local key = cvMode:GetString()
		if key ~= "" and zb:GetMode(key) then return key end

		if not warned then
			warned = true
			ErrorNoHalt("[zb_persistent] unknown zb_persistent_mode \"" .. tostring(key) .. "\", using \"milrp\"\n")
		end

		if zb:GetMode("milrp") then return "milrp" end
	end
end
