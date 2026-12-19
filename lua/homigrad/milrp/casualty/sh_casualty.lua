-- Military RP casualty data (shared part). Contract: docs/milrp/contracts/casualty.md
-- Logic only: the HUD that shows this lives in lua/homigrad/milrp/casualty/view/ (another lane).
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Casualty = hg.MRP.Casualty or {}

local Casualty = hg.MRP.Casualty

Casualty.NetMessage = "hg_mrp_casualty"
Casualty.UpdateInterval = 0.5 -- seconds between server updates (max 2 per second per downed player)
Casualty.MetresPerUnit = 0.01905 -- 1 Hammer unit = 1 inch
Casualty.MaxDistance = 65535 -- metres, wire limit (16 bits)

local hg_mrp_casualty = CreateConVar("hg_mrp_casualty", "0", {FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY}, "Send downed players the nearest medic and their distance even when zb_persistent is off (1 = on).", 0, 1)

-- True when the casualty data runs: in persistent mode, or when hg_mrp_casualty is 1 (for testing on a normal round).
function Casualty.IsEnabled()
	if hg_mrp_casualty:GetBool() then return true end
	return (zb and zb.IsPersistent and zb.IsPersistent()) and true or false
end
