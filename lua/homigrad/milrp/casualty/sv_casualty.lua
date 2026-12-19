-- Military RP casualty data (server part). Contract: docs/milrp/contracts/casualty.md
-- Every UpdateInterval seconds: find downed players, find the nearest living, conscious medic for each,
-- and send the result to that downed player only. Costs nothing while nobody is down.
hg = hg or {}
hg.MRP = hg.MRP or {}
hg.MRP.Casualty = hg.MRP.Casualty or {}

local Casualty = hg.MRP.Casualty
local NET = "hg_mrp_casualty" -- same as Casualty.NetMessage (sh_casualty.lua)
local METRES_PER_UNIT = 0.01905
local APPROACH_EPSILON = 0.25 -- metres the distance must shrink between samples to count as approaching

util.AddNetworkString(NET)

-- Weapons that make a player count as a medic by default. Bandages and tourniquets are left out on purpose:
-- every soldier may carry them, and then everyone would be a "medic".
Casualty.MedicItems = Casualty.MedicItems or {
	weapon_medkit_sh = true,
}

-- Down: alive, organism alive, and either unconscious (org.otrub; org.incapacitated implies it),
-- in cardiac arrest (org.heartstop), or ragdolled and unable to get up (spine damage, org.critical,
-- or blood below the 2700 ml that forces the ragdoll in sv_organism.lua).
function Casualty.IsDown(ply)
	if not IsValid(ply) or not ply:Alive() then return false end
	local org = ply.organism
	if not org or org.alive == false then return false end
	if org.otrub or org.heartstop then return true end
	if IsValid(ply.FakeRagdoll) and (org.canmove == false or org.critical or (org.blood or 5000) < 2700) then return true end
	return false
end

function Casualty.DefaultIsMedic(ply)
	if ply.Profession == "doctor" then return true end
	for class in pairs(Casualty.MedicItems) do
		if ply:HasWeapon(class) then return true end
	end
	return false
end

-- hook HG_MRP_IsMedic(ply): return true/false to decide, nil to use Casualty.DefaultIsMedic.
function Casualty.IsMedic(ply)
	local result = hook.Run("HG_MRP_IsMedic", ply)
	if result ~= nil then return result and true or false end
	return Casualty.DefaultIsMedic(ply)
end

-- A medic who can come and help: alive, conscious, not down themselves.
local function canHelp(ply)
	if not ply:Alive() then return false end
	local org = ply.organism
	if not org or org.otrub then return false end
	if Casualty.IsDown(ply) then return false end
	return Casualty.IsMedic(ply)
end

local function displayName(ply)
	local name = ply:GetNWString("PlayerName", "")
	if name == "" then name = ply:Nick() end
	return name
end

local function estimateTimeLeft(ply)
	local estimate = hg.organism and hg.organism.EstimateTimeToBrainDeath
	if not estimate then return nil end
	local t = estimate(ply.organism)
	if not t or t ~= t then return nil end
	return math.Clamp(math.ceil(t), 0, 65535)
end

local sent = {} -- [ply] = last state sent to that player (only while down)

local function writeAndSend(ply, st)
	net.Start(NET)
	net.WriteBool(st.down)
	if st.down then
		net.WriteBool(st.medicDistance ~= nil)
		if st.medicDistance ~= nil then
			net.WriteUInt(st.medicDistance, 16)
			net.WriteString(st.medicName or "")
			net.WriteBool(st.medicApproaching)
		end
		net.WriteBool(st.timeLeft ~= nil)
		if st.timeLeft ~= nil then
			net.WriteUInt(st.timeLeft, 16)
		end
	end
	net.Send(ply)
end

-- Skip a send when nothing the view shows changed. timeLeft counts down on the client, so it is only
-- re-sent when the server estimate drifts 2 s or more from the client's countdown.
local function needsSend(last, st, now)
	if not last then return true end
	if last.medicDistance ~= st.medicDistance or last.medicName ~= st.medicName or last.medicApproaching ~= st.medicApproaching then return true end
	if (last.timeLeft == nil) ~= (st.timeLeft == nil) then return true end
	if st.timeLeft ~= nil and math.abs((last.timeLeft - (now - last.at)) - st.timeLeft) >= 2 then return true end
	return false
end

local function think()
	local enabled = Casualty.IsEnabled()
	local downed, isDowned = {}, {}

	if enabled then
		for _, ply in player.Iterator() do
			if Casualty.IsDown(ply) then
				downed[#downed + 1] = ply
				isDowned[ply] = true
			end
		end
	end

	for ply in pairs(sent) do
		if not IsValid(ply) then
			sent[ply] = nil
		elseif not isDowned[ply] then
			sent[ply] = nil
			writeAndSend(ply, {down = false})
		end
	end

	if #downed == 0 then return end

	local medics = {}
	for _, ply in player.Iterator() do
		if not isDowned[ply] and canHelp(ply) then
			local ent = hg.GetCurrentCharacter(ply)
			medics[#medics + 1] = {ply = ply, pos = (IsValid(ent) and ent or ply):GetPos()}
		end
	end

	local now = CurTime()
	for _, ply in ipairs(downed) do
		local ent = hg.GetCurrentCharacter(ply)
		local pos = (IsValid(ent) and ent or ply):GetPos()
		local best, bestDistSqr

		for _, medic in ipairs(medics) do
			local distSqr = pos:DistToSqr(medic.pos)
			-- hook HG_MRP_MedicVisibleTo(medic, patient): return false to hide this medic from this patient (e.g. other faction).
			if (not bestDistSqr or distSqr < bestDistSqr) and hook.Run("HG_MRP_MedicVisibleTo", medic.ply, ply) ~= false then
				best, bestDistSqr = medic.ply, distSqr
			end
		end

		local last = sent[ply]
		local st = {down = true, at = now, medicApproaching = false}

		if best then
			local metres = math.sqrt(bestDistSqr) * METRES_PER_UNIT
			st.rawDistance = metres
			st.medic = best
			st.medicDistance = math.min(math.Round(metres), 65535)
			st.medicName = displayName(best)
			st.medicApproaching = last ~= nil and last.medic == best and last.rawDistance ~= nil and metres < last.rawDistance - APPROACH_EPSILON
		end

		st.timeLeft = estimateTimeLeft(ply)

		if needsSend(last, st, now) then
			writeAndSend(ply, st)
			sent[ply] = st
		elseif last then
			-- keep the sent fields, but track the medic's movement for the approaching flag
			last.medic, last.rawDistance = st.medic, st.rawDistance
		end
	end
end

timer.Create("hg_mrp_casualty", Casualty.UpdateInterval or 0.5, 0, function()
	local ok, err = pcall(think)
	if not ok then ErrorNoHalt("[hg.MRP.Casualty] " .. tostring(err) .. "\n") end
end)

hook.Add("PlayerDisconnected", "hg_mrp_casualty", function(ply)
	sent[ply] = nil
end)
