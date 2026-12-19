-- Military RP casualty data (client part, data only: no drawing). Contract: docs/milrp/contracts/casualty.md
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Casualty = hg.MRP.Casualty or {}

local Casualty = hg.MRP.Casualty

local state = {
	down = false,
	medicDistance = nil,
	medicName = nil,
	medicApproaching = false,
	timeLeft = nil,
}
local receivedAt = 0

local function copyState()
	return {
		down = state.down,
		medicDistance = state.medicDistance,
		medicName = state.medicName,
		medicApproaching = state.medicApproaching,
		timeLeft = state.timeLeft,
	}
end

-- What the view needs while the local player is down. Returns a new table each call:
-- { down = bool, medicDistance = number|nil (metres), medicName = string|nil,
--   medicApproaching = bool, timeLeft = number|nil (seconds, counts down locally between updates) }
function Casualty.GetViewState()
	local out = copyState()
	if out.timeLeft then
		out.timeLeft = math.max(out.timeLeft - (CurTime() - receivedAt), 0)
	end
	return out
end

local function applyState(new)
	local old = copyState()
	state = new
	receivedAt = CurTime()
	hook.Run("HG_MRP_CasualtyStateChanged", copyState(), old)
end

net.Receive("hg_mrp_casualty", function()
	local new = {down = net.ReadBool(), medicApproaching = false}

	if new.down then
		if net.ReadBool() then
			new.medicDistance = net.ReadUInt(16)
			new.medicName = net.ReadString()
			new.medicApproaching = net.ReadBool()
		end

		if net.ReadBool() then
			new.timeLeft = net.ReadUInt(16)
		end
	end

	applyState(new)
end)
