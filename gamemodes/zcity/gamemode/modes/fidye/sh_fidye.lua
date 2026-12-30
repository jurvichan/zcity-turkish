local MODE = MODE

MODE.name = "fidye"
MODE.PrintName = "Ransom"
MODE.Description = "Kidnappers hold a VIP and ask for money. SWAT has to get the VIP out before the ransom is paid."

MODE.KIDNAPPER, MODE.SWAT, MODE.VIP = 0, 1, 2

MODE.SwatDelay = 20 -- seconds SWAT waits at the start of the round, the kidnappers use them to hide the VIP
MODE.TalkDistance = 600 -- the VIP has to be this close to somebody who makes a demand or waits for the money

-- Who the VIP can be. Every round picks one of them.
--   value    what the kidnappers can ask for
--   time     seconds until the full value is paid
--   speed    how fast the VIP walks, cuffed and free
--   clothes  see hg.Appearance.Clothes
--   items, armor, tracked: what only this person has, sv_fidye.lua hands it out
MODE.People = {
	{key = "journalist", value = 300000, time = 110, speed = {0.8, 1}, clothes = "casual", tracked = true},
	{key = "officer", value = 450000, time = 120, speed = {0.85, 1}, clothes = "plaid", items = {"weapon_handcuffs_key"}},
	{key = "surgeon", value = 650000, time = 130, speed = {0.8, 1}, clothes = "formal", items = {"weapon_medkit_sh", "weapon_bandage_sh", "weapon_tourniquet"}},
	{key = "athlete", value = 900000, time = 140, speed = {1, 1.1}, clothes = "young"},
	{key = "banker", value = 1500000, time = 120, speed = {0.75, 0.95}, clothes = "formal"},
	{key = "minister", value = 2500000, time = 165, speed = {0.75, 0.95}, clothes = "formal", armor = "ent_armor_vest3"},
	{key = "tycoon", value = 4000000, time = 180, speed = {0.65, 0.85}, clothes = "formal"},
}

-- share: part of the value that is still left, time: how much longer or shorter it takes, risk: chance that nobody pays
MODE.Demands = {
	{key = "low", share = 0.5, time = 0.6},
	{key = "full", share = 1, time = 1},
	{key = "high", share = 1.5, time = 1.3, risk = 0.5},
}

-- Everything here is paid from the value of the VIP and comes only once per round.
MODE.Supplies = {
	{key = "medical", price = 75000},
	{key = "ammo", price = 100000},
	{key = "armor", price = 150000},
}

-- The state of the round is networked with global variables, somebody who joins later gets it too.
--   fidye_vip, fidye_person   the player and the index in MODE.People
--   fidye_money               what the kidnappers can still ask for
--   fidye_bought              bits of the supplies that are gone
--   fidye_refused             nobody pays more than the value any more
--   fidye_demand              the ransom that is on its way, 0 if there is none
--   fidye_paid_at             when it arrives
--   fidye_left                seconds left while the payment stands still, 0 if it runs
--   fidye_exit, fidye_has_exit where SWAT takes the VIP

function MODE.GetVIP()
	local vip = GetGlobalEntity("fidye_vip", NULL)

	return IsValid(vip) and vip:IsPlayer() and vip or nil
end

function MODE.GetPerson()
	return MODE.People[GetGlobalInt("fidye_person", 0)]
end

function MODE.IsBought(index)
	return bit.band(GetGlobalInt("fidye_bought", 0), bit.lshift(1, index - 1)) ~= 0
end

-- The ransom for one of MODE.Demands
function MODE.GetAmount(demand)
	return math.floor(GetGlobalInt("fidye_money", 0) * demand.share / 5000 + 0.5) * 5000
end

function MODE.GetWait(demand)
	local person = MODE.GetPerson()

	return person and math.Round(person.time * demand.time) or 0
end

local function StandStill(cmd, mv)
	for _, key in ipairs({IN_FORWARD, IN_BACK, IN_MOVELEFT, IN_MOVERIGHT, IN_JUMP}) do
		if cmd then cmd:RemoveKey(key) end
		if mv then mv:RemoveKey(key) end
	end
end

function MODE:HG_MovementCalc_2(mul, ply, cmd, mv)
	local waiting = zb.ROUND_STATE == 0
		or zb.ROUND_STATE == 1 and ply:Team() == MODE.SWAT and (zb.ROUND_BEGIN or 0) + MODE.SwatDelay > CurTime()

	if waiting then
		StandStill(cmd, mv)
		mul[1] = 0

		return
	end

	if ply:Team() ~= MODE.VIP or zb.ROUND_STATE ~= 1 then return end

	local person = MODE.GetPerson()
	if person then mul[1] = mul[1] * person.speed[ply:GetNetVar("handcuffed", false) and 1 or 2] end
end
