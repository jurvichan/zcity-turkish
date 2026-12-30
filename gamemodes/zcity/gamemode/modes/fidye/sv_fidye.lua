local MODE = MODE

MODE.start_time = 8
MODE.end_time = 10
MODE.ROUND_TIME = 480

MODE.randomSpawns = true -- only until Intermission puts every side in its place
MODE.LootSpawn = false
MODE.ForBigMaps = false
MODE.Chance = 0.05

MODE.MinPlayers = 3

local THINK_DELAY = 0.25
local OVERTIME = 120 -- a ransom that is on its way can keep the round open this much longer
local ANSWER_DELAY = 15 -- seconds until they refuse to pay more than the VIP is worth
local SUPPLY_DELAY = 10
local PAYMENT_TRACE = 40 -- while the ransom is on its way, SWAT gets the position of the VIP this often
local PHONE_TRACE = 45 -- the same for a VIP with a hidden phone
local EXIT_RADIUS = 220
local EXIT_HEIGHT = 120
local EXIT_MIN_DISTANCE = 700 -- both sides start too close to each other for an exit

util.AddNetworkString("fidye_start")
util.AddNetworkString("fidye_demand")
util.AddNetworkString("fidye_event")
util.AddNetworkString("fidye_trace")
util.AddNetworkString("fidye_end")

-- Everything that belongs to one round lives in MODE.saved, the round system empties it before Intermission.
local function State()
	return MODE.saved
end

local lastVIP -- nobody is the VIP twice in a row

local function Playing(ply)
	return ply:Team() ~= TEAM_SPECTATOR
end

local function GetPlayers()
	local players = {}

	for _, ply in player.Iterator() do
		if Playing(ply) then players[#players + 1] = ply end
	end

	return players
end

-- Can still do something for the own side
local function IsActive(ply)
	if not ply:Alive() or ply:GetNetVar("handcuffed", false) then return false end

	return not (ply.organism and ply.organism.incapacitated)
end

local function GetActive(team)
	local active = {}

	for _, ply in player.Iterator() do
		if ply:Team() == team and IsActive(ply) then active[#active + 1] = ply end
	end

	return active
end

local function GetCenter(ply)
	return hg.GetCurrentCharacter(ply):WorldSpaceCenter()
end

local function SendEvent(name, amount)
	net.Start("fidye_event")
		net.WriteString(name)
		net.WriteUInt(amount or 0, 32)
	net.Broadcast()
end

-- Shows SWAT where the VIP is at this moment.
local function Trace(vip)
	local swat = {}

	for _, ply in player.Iterator() do
		if ply:Team() == MODE.SWAT then swat[#swat + 1] = ply end
	end

	if #swat == 0 then return end

	net.Start("fidye_trace")
		net.WriteVector(GetCenter(vip))
	net.Send(swat)
end

function MODE:CanLaunch()
	return #GetPlayers() >= self.MinPlayers
end

function MODE.GuiltCheck(Attacker, Victim, add, harm, amt)
	return 1, true -- like in the other team modes
end

--\\ Where both sides start
local function Points(name)
	return zb.TranslatePointsToVectors(zb.GetMapPoints(name) or {})
end

-- Maps without points for teams: a random place for the kidnappers and one of the farthest places for SWAT.
local function FarApart()
	local points = Points("RandomSpawns")

	for _ = 1, #points < 2 and 24 or 0 do
		points[#points + 1] = zb:GetRandomSpawn()
	end

	local hideout = points[math.random(math.max(#points, 1))]
	if not hideout then return end

	table.sort(points, function(a, b)
		return a:DistToSqr(hideout) > b:DistToSqr(hideout)
	end)

	return hideout, points[math.random(math.max(math.floor(#points / 8), 1))]
end

local function PickPlaces()
	for _, names in ipairs({{"HMCD_CRI_T", "HMCD_CRI_CT"}, {"HMCD_TDM_T", "HMCD_TDM_CT"}}) do
		local hideout, entry = Points(names[1]), Points(names[2])

		if #hideout > 0 and #entry > 0 then
			return hideout[math.random(#hideout)], entry[math.random(#entry)]
		end
	end

	return FarApart()
end

local function Place(state, ply)
	local pos = ply:Team() == MODE.SWAT and state.entry or state.hideout
	if not pos then return end

	state.placed[pos] = (state.placed[pos] or 0) + 1
	hg.tpPlayer(pos, ply, state.placed[pos], 0)
end
--//

--\\ Clothes and equipment
local function DressVIP(ply, person)
	ApplyAppearance(ply, nil, nil, nil, true)
	if not ply.CurAppearance then return end

	local appearance = table.Copy(ply.CurAppearance)
	appearance.AClothes = {main = person.clothes, pants = person.clothes, boots = person.clothes}
	hg.Appearance.ForceApplyAppearance(ply, appearance)
end

-- Puts somebody on his side: place, clothes and role
local function Prepare(state, ply)
	local team = ply:Team()
	state.ready[ply] = true
	Place(state, ply)

	if team == MODE.VIP then
		DressVIP(ply, MODE.GetPerson())
		zb.GiveRole(ply, "VIP", Color(200, 170, 80))
	elseif team == MODE.SWAT then
		ply:SetPlayerClass("swat")
		zb.GiveRole(ply, "SWAT", Color(0, 0, 190))
	else
		ply:SetPlayerClass("terrorist")
		zb.GiveRole(ply, "Kidnapper", Color(190, 0, 0))
	end
end

local guns = {
	[MODE.KIDNAPPER] = {
		{"weapon_akm"},
		{"weapon_ak74"},
		{"weapon_ak74u"},
		{"weapon_uzi"},
		{"weapon_mac11"},
		{"weapon_skorpion"},
		{"weapon_remington870"},
		{"weapon_doublebarrel_short"},
	},
	[MODE.SWAT] = {
		{"weapon_m4a1", {"holo15", "grip3", "laser4"}},
		{"weapon_hk416", {"holo15", "grip3", "laser4"}},
		{"weapon_mp7", {"holo14"}},
		{"weapon_p90", {"holo16"}},
	},
}

local pistols = {
	[MODE.KIDNAPPER] = {"weapon_makarov", "weapon_tokarev", "weapon_cz75", "weapon_hk_usp"},
	[MODE.SWAT] = {"weapon_glock17"},
}

local tools = {
	[MODE.KIDNAPPER] = {"weapon_handcuffs", "weapon_bandage_sh", "weapon_painkillers", "weapon_ducttape"},
	[MODE.SWAT] = {"weapon_handcuffs_key", "weapon_handcuffs", "weapon_medkit_sh", "weapon_tourniquet", "weapon_walkie_talkie", "weapon_hg_flashbang_tpik", "weapon_taser"},
}

local function GiveGun(ply, class, magazines, attachments)
	local gun = ply:Give(class)
	if not IsValid(gun) or not gun.GetMaxClip1 then return end

	if attachments then hg.AddAttachmentForce(ply, gun, attachments) end
	ply:GiveAmmo(gun:GetMaxClip1() * magazines, gun:GetPrimaryAmmoType(), true)
end

local function Cuff(ply)
	ply:SelectWeapon("weapon_hands_sh")
	ply:SetNetVar("handcuffed", true)

	if ply.organism then ply.organism.handcuffed = true end
end

local function Equip(state, ply)
	local team = ply:Team()

	ply:SetSuppressPickupNotices(true)
	ply.noSound = true
	ply:Give("weapon_hands_sh")

	if team == MODE.VIP then
		local person = MODE.GetPerson()

		for _, class in ipairs(person.items or {}) do ply:Give(class) end

		if person.armor then hg.AddArmor(ply, person.armor) end

		Cuff(ply)
	else
		local inventory = ply:GetNetVar("Inventory", {})
		inventory["Weapons"] = inventory["Weapons"] or {}
		inventory["Weapons"]["hg_sling"] = true
		ply:SetNetVar("Inventory", inventory)

		local gun = guns[team][math.random(#guns[team])]
		GiveGun(ply, gun[1], team == MODE.SWAT and 5 or 3, gun[2])
		GiveGun(ply, pistols[team][math.random(#pistols[team])], 2)

		for _, class in ipairs(tools[team]) do ply:Give(class) end

		if team == MODE.SWAT then
			hg.AddArmor(ply, {"ent_armor_vest8", "ent_armor_helmet6"})

			-- The uniform already has a vest. This is a setting of the player, EndRound puts it back.
			state.armorHidden[ply] = ply:GetNetVar("HideArmorRender", false)
			ply:SetNetVar("HideArmorRender", true)
		end

		ply:SelectWeapon("weapon_hands_sh")
	end

	ply:SetSuppressPickupNotices(false)

	timer.Simple(0.1, function()
		if IsValid(ply) then ply.noSound = false end
	end)
end
--//

--\\ Round flow
function MODE:Intermission()
	game.CleanUpMap()

	local state = State()
	state.placed = {}
	state.ready = {}
	state.asked = {}
	state.armorHidden = {}

	SetGlobalEntity("fidye_vip", NULL)
	SetGlobalInt("fidye_person", 0)
	SetGlobalInt("fidye_money", 0)
	SetGlobalInt("fidye_bought", 0)
	SetGlobalInt("fidye_demand", 0)
	SetGlobalFloat("fidye_paid_at", 0)
	SetGlobalFloat("fidye_left", 0)
	SetGlobalBool("fidye_refused", false)
	SetGlobalBool("fidye_has_exit", false)

	local players = GetPlayers()
	table.Shuffle(players)

	-- An admin can also start the mode with too few players.
	local enough = #players >= self.MinPlayers
	if enough and players[1] == lastVIP then players[1], players[2] = players[2], players[1] end

	local vip = enough and players[1] or nil
	local swat = math.floor((#players - 1) / 2)
	lastVIP = vip

	if vip then
		local index = math.random(#self.People)
		state.vip = vip
		SetGlobalEntity("fidye_vip", vip)
		SetGlobalInt("fidye_person", index)
		SetGlobalInt("fidye_money", self.People[index].value)
	else
		state.result = "few"
	end

	state.hideout, state.entry = PickPlaces()

	if state.hideout and state.entry and state.hideout:Distance(state.entry) >= EXIT_MIN_DISTANCE then
		SetGlobalVector("fidye_exit", state.entry)
		SetGlobalBool("fidye_has_exit", true)
	end

	for i, ply in ipairs(players) do
		local team = ply == vip and self.VIP or i <= swat + 1 and self.SWAT or self.KIDNAPPER

		ply:SetupTeam(team)
		Prepare(state, ply)
	end

	net.Start("fidye_start")
	net.Broadcast()
end

function MODE:CanSpawn()
end

function MODE:GiveEquipment()
end

function MODE:RoundStart()
	local state = State()

	for _, ply in ipairs(GetPlayers()) do
		if ply:Alive() then
			-- Joined during the intermission
			if not state.ready[ply] then Prepare(state, ply) end

			Equip(state, ply)
		end
	end

	if state.vip then state.nextPhone = CurTime() + PHONE_TRACE end
end

function MODE:RoundThink()
end

-- Which side hurt the VIP more. nil if it was nobody or both the same
local function GetGuilty(vip)
	local harm = {[MODE.KIDNAPPER] = 0, [MODE.SWAT] = 0}

	for attacker, amount in pairs(zb.HarmDone and zb.HarmDone[vip] or {}) do
		if IsValid(attacker) and attacker:IsPlayer() and harm[attacker:Team()] then
			harm[attacker:Team()] = harm[attacker:Team()] + amount
		end
	end

	if harm[MODE.KIDNAPPER] == harm[MODE.SWAT] then return end

	return harm[MODE.KIDNAPPER] > harm[MODE.SWAT] and MODE.KIDNAPPER or MODE.SWAT
end

-- The side that wins with every way a round can end. No entry: nobody wins
local winners = {
	paid = MODE.KIDNAPPER,
	swat_down = MODE.KIDNAPPER,
	killed_by_swat = MODE.KIDNAPPER,
	rescued = MODE.SWAT,
	kidnappers_down = MODE.SWAT,
	killed_by_kidnappers = MODE.SWAT,
	time = MODE.SWAT,
}

local function FindResult(state)
	local vip = state.vip

	if not IsValid(vip) or not Playing(vip) then return "vip_left" end

	if not vip:Alive() then
		local guilty = GetGuilty(vip)

		return guilty == MODE.SWAT and "killed_by_swat" or guilty == MODE.KIDNAPPER and "killed_by_kidnappers" or "vip_dead"
	end

	if #GetActive(MODE.KIDNAPPER) == 0 then return "kidnappers_down" end
	if #GetActive(MODE.SWAT) == 0 then return "swat_down" end

	if GetGlobalBool("fidye_has_exit", false) then
		local offset = GetCenter(vip) - state.entry

		if offset:Length2D() <= EXIT_RADIUS and math.abs(offset.z) <= EXIT_HEIGHT then return "rescued" end
	end
end

function MODE:ShouldRoundEnd()
	local state = State()

	if state.result then return true end

	local now, over = CurTime(), zb.ROUND_START + zb.ROUND_TIME

	if state.payment and now >= over and now < over + OVERTIME then return false end
end

function MODE:EndRound()
	local state = State()
	local timeOver = CurTime() >= zb.ROUND_START + zb.ROUND_TIME
	local result = state.result or timeOver and state.vip and "time" or "stopped"
	local winner = winners[result]
	local person = MODE.GetPerson()
	local amount = 0

	if result == "paid" then
		amount = state.payment.amount
	elseif person and winner == MODE.SWAT then
		amount = person.value
	end

	state.result = result

	-- From 0 to 1, a famous VIP and a high ransom are worth more.
	local bonus = math.Clamp(amount / 4000000, 0, 1)

	for _, ply in ipairs(winner and GetPlayers() or {}) do
		local team = ply:Team()

		if team == winner then
			ply:GiveExp(math.random(20, 30) + math.Round(bonus * 30))
			ply:GiveSkill(math.Rand(0.1, 0.15))
		elseif team == MODE.VIP then
			-- Only has to survive, the freedom counts more than a paid ransom.
			if ply:Alive() then ply:GiveExp(winner == MODE.SWAT and 40 or 20) end
		else
			ply:GiveSkill(-math.Rand(0.05, 0.1))
		end
	end

	for ply, hidden in pairs(state.armorHidden or {}) do
		if IsValid(ply) then ply:SetNetVar("HideArmorRender", hidden) end
	end

	SetGlobalInt("fidye_demand", 0)
	state.payment = nil

	timer.Simple(2, function()
		net.Start("fidye_end")
			net.WriteString(result)
			net.WriteUInt(winner or 3, 2)
			net.WriteUInt(amount, 32)
		net.Broadcast()
	end)
end
--//

--\\ Demands
local function IsNearVIP(ply, vip)
	return GetCenter(ply):Distance(GetCenter(vip)) <= MODE.TalkDistance
end

local function StartPayment(state, demand)
	local amount = MODE.GetAmount(demand)
	local wait = MODE.GetWait(demand)
	local money = GetGlobalInt("fidye_money", 0)

	state.payment = {
		amount = amount,
		left = wait,
		money = money,
		refuseAt = demand.risk and math.Rand(0, 1) < demand.risk and CurTime() + ANSWER_DELAY or nil,
		traceAt = CurTime() + PAYMENT_TRACE,
	}

	SetGlobalInt("fidye_money", math.max(money - amount, 0))
	SetGlobalInt("fidye_demand", amount)
	SetGlobalFloat("fidye_paid_at", CurTime() + wait)
	SetGlobalFloat("fidye_left", 0)
	SendEvent("demand", amount)
end

local function BuySupply(state, index)
	SetGlobalInt("fidye_money", GetGlobalInt("fidye_money", 0) - MODE.Supplies[index].price)
	SetGlobalInt("fidye_bought", bit.bor(GetGlobalInt("fidye_bought", 0), bit.lshift(1, index - 1)))

	state.supplies = state.supplies or {}
	table.insert(state.supplies, {key = MODE.Supplies[index].key, at = CurTime() + SUPPLY_DELAY})
	SendEvent("supply_" .. MODE.Supplies[index].key, MODE.Supplies[index].price)
end

-- kind: false asks for money (index in MODE.Demands), true for supplies (index in MODE.Supplies)
net.Receive("fidye_demand", function(len, ply)
	local supply = net.ReadBool()
	local index = net.ReadUInt(2)
	local state = State()

	if zb.CROUND ~= "fidye" or zb.ROUND_STATE ~= 1 or state.result then return end
	if ply:Team() ~= MODE.KIDNAPPER or not IsActive(ply) then return end
	if ply.organism and ply.organism.otrub then return end
	if (state.asked[ply] or 0) > CurTime() then return end

	state.asked[ply] = CurTime() + 1

	local vip = state.vip
	if not IsValid(vip) or not vip:Alive() then return end

	-- They want to hear the VIP before they agree to anything.
	if not IsNearVIP(ply, vip) then
		ply:Notify(hg.LPhrase("fidye.need_vip"), 2, "fidye_need_vip")

		return
	end

	if supply then
		local item = MODE.Supplies[index]
		if not item or MODE.IsBought(index) or GetGlobalInt("fidye_money", 0) < item.price then return end

		BuySupply(state, index)
	else
		local demand = MODE.Demands[index]
		if not demand or state.payment or MODE.GetAmount(demand) <= 0 then return end
		if demand.risk and GetGlobalBool("fidye_refused", false) then return end

		StartPayment(state, demand)
	end

	-- The price of every call
	Trace(vip)
end)

local supplies = {
	medical = function(ply)
		ply:Give("weapon_medkit_sh")
		ply:Give("weapon_tourniquet")
		ply:Give("weapon_morphine")
	end,
	ammo = function(ply)
		for _, gun in ipairs(ply:GetWeapons()) do
			local clip = gun.GetMaxClip1 and gun:GetMaxClip1() or 0

			if ishgweapon(gun) and clip > 0 then ply:GiveAmmo(clip * 3, gun:GetPrimaryAmmoType(), true) end
		end
	end,
	armor = function(ply)
		hg.AddArmor(ply, {"ent_armor_vest3", "ent_armor_helmet2"})
	end,
}

local function Deliver(state, now)
	for i = #(state.supplies or {}), 1, -1 do
		local supply = state.supplies[i]

		if now >= supply.at then
			table.remove(state.supplies, i)

			for _, ply in ipairs(GetActive(MODE.KIDNAPPER)) do
				supplies[supply.key](ply)
				ply:EmitSound("items/ammo_pickup.wav", 60)
				ply:Notify(hg.LPhrase("fidye.got_" .. supply.key), 1, "fidye_got_" .. supply.key)
			end
		end
	end
end

-- The money only comes while a kidnapper is with the VIP.
local function IsHeld(vip)
	for _, ply in ipairs(GetActive(MODE.KIDNAPPER)) do
		if IsNearVIP(ply, vip) then return true end
	end

	return false
end

local function Pay(state, now, passed)
	local payment = state.payment

	if payment.refuseAt and now >= payment.refuseAt then
		state.payment = nil
		SetGlobalInt("fidye_demand", 0)
		SetGlobalInt("fidye_money", payment.money)
		SetGlobalBool("fidye_refused", true)
		SendEvent("refused", payment.amount)

		return
	end

	local held = IsHeld(state.vip)

	if held then payment.left = payment.left - passed end

	if held == (payment.stopped or false) then
		payment.stopped = not held
		SetGlobalFloat("fidye_left", held and 0 or math.max(payment.left, 0.1))
		SetGlobalFloat("fidye_paid_at", now + payment.left)
	end

	if now >= payment.traceAt then
		payment.traceAt = now + PAYMENT_TRACE
		Trace(state.vip)
	end

	if payment.left <= 0 then state.result = "paid" end
end

function MODE:Think()
	if zb.ROUND_STATE ~= 1 then return end

	local state = State()
	local now = CurTime()

	if state.result or not state.vip or (state.nextThink or 0) > now then return end

	local passed = math.min(now - (state.lastThink or now), 1)
	state.lastThink, state.nextThink = now, now + THINK_DELAY

	state.result = FindResult(state)
	if state.result then return end

	if not state.released and now >= zb.ROUND_BEGIN + self.SwatDelay then
		state.released = true
		SendEvent("released")
		Trace(state.vip)
	end

	if self.GetPerson().tracked and state.released and now >= state.nextPhone then
		state.nextPhone = now + PHONE_TRACE
		Trace(state.vip)
	end

	Deliver(state, now)
	if state.payment then Pay(state, now, passed) end
end

-- Keeps the VIP networked to the kidnappers, so their marker also works behind walls.
function MODE:SetupPlayerVisibility(ply)
	local vip = State().vip

	if zb.ROUND_STATE ~= 1 or ply:Team() ~= MODE.KIDNAPPER or not ply:Alive() then return end
	if IsValid(vip) and vip:Alive() then AddOriginToPVS(GetCenter(vip)) end
end
--//
