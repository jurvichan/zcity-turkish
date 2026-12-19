-- Military RP respawn view state (client). Data only: no drawing here.
-- Contract: docs/milrp/contracts/respawn.md
--
-- In the persistent world (zb_persistent 1) a dead player waits for a respawn instead of the next round.
-- The view that shows this lives in lua/homigrad/milrp/respawn/view/ and reads it through:
--   hg.MRP.Respawn.GetViewState() -> { dead = bool, respawnAt = number }
--   hook "HG_MRP_RespawnStateChanged" (state, oldState)

hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Respawn = hg.MRP.Respawn or {}

local Respawn = hg.MRP.Respawn

-- Set by the server's persistent mode on the dead player (CurTime-based); 0 = not scheduled yet.
Respawn.NW_RESPAWN_AT = "mrp_respawn_at"

function Respawn.GetViewState()
	local ply = LocalPlayer()
	if not IsValid(ply) then
		return { dead = false, respawnAt = 0 }
	end

	local dead = not ply:Alive()
	return {
		dead = dead,
		respawnAt = dead and ply:GetNWFloat(Respawn.NW_RESPAWN_AT, 0) or 0,
	}
end

local last
timer.Create("HG_MRP_RespawnState", 0.2, 0, function()
	if not (zb and zb.IsPersistent and zb.IsPersistent()) then
		last = nil
		return
	end

	local state = Respawn.GetViewState()
	if last and last.dead == state.dead and last.respawnAt == state.respawnAt then return end

	local old = last
	last = state
	hook.Run("HG_MRP_RespawnStateChanged", state, old)
end)
