local MODE = MODE

MODE.start_time = 8
MODE.end_time = 10
MODE.ROUND_TIME = 420

MODE.GuiltDisabled = true
MODE.randomSpawns = true
MODE.LootSpawn = false
MODE.ForBigMaps = false
MODE.Chance = 0.06

MODE.MinPlayers = 3
MODE.PlayersPerPotato = 5
MODE.MaxPotatoes = 4

-- Seconds. The real fuse is random and is never sent to the clients.
MODE.FuseMin, MODE.FuseMax = 12, 28
MODE.FinalFuseMin, MODE.FinalFuseMax = 8, 18 -- three players or fewer
MODE.FirstPotatoDelay = 4
MODE.NextPotatoDelay = 3

local THINK_DELAY = 0.05
local TOUCH_DISTANCE = 52
local TOUCH_HEIGHT = 64
local PASS_DELAY = 0.8 -- how long a new holder has to keep the potato
local RETURN_DELAY = 3 -- how long the potato can't go back to the previous holder
local LAST_CHANCE = 1.2 -- a potato never blows up sooner than this after being passed...
local LAST_CHANCE_LIMIT = 4 -- ...but passing can't delay the explosion longer than this
local BLAST_RADIUS = 260
local BLAST_SPEED = 550
local REGEN = 5

util.AddNetworkString("patates_start")
util.AddNetworkString("patates_end")

-- Everything that belongs to one round lives in MODE.saved, the round system empties it before Intermission.
local function State()
	return MODE.saved
end

local function Playing(ply)
	return ply:Team() ~= TEAM_SPECTATOR
end

local function AlivePlayers()
	local alive = {}

	for _, ply in player.Iterator() do
		if Playing(ply) and ply:Alive() then alive[#alive + 1] = ply end
	end

	return alive
end

local function GetCenter(ply)
	return hg.GetCurrentCharacter(ply):WorldSpaceCenter()
end

local function TellEveryone(key, ...)
	for _, ply in player.Iterator() do
		ply:ChatPrintL(key, ...)
	end
end

function MODE:CanLaunch()
	local count = 0

	for _, ply in player.Iterator() do
		if Playing(ply) then count = count + 1 end
	end

	return count >= self.MinPlayers
end

--\\ Round flow
-- Everybody starts in the same part of the map, chasing people across a big map is no fun.
local function SpawnTogether(players)
	local points = zb.TranslatePointsToVectors(zb.GetMapPoints("RandomSpawns") or {})

	if #points == 0 then points = {zb:GetRandomSpawn()} end
	if #points == 0 then return end

	local center = points[math.random(#points)]

	table.sort(points, function(a, b)
		return a:DistToSqr(center) < b:DistToSqr(center)
	end)

	local used = math.min(#points, 8)

	for i, ply in ipairs(players) do
		hg.tpPlayer(points[(i - 1) % used + 1], ply, math.floor((i - 1) / used) + 1, 0)
	end
end

function MODE:Intermission()
	game.CleanUpMap()

	local state = State()
	state.potatoes = {}
	state.given = {}

	local players = {}

	for _, ply in player.Iterator() do
		ply:SetNWBool("patates_holder", false)

		if Playing(ply) then
			ApplyAppearance(ply)
			ply:SetupTeam(0)
			players[#players + 1] = ply
		end
	end

	table.Shuffle(players)
	SpawnTogether(players)

	net.Start("patates_start")
	net.Broadcast()
end

function MODE:CanSpawn()
end

function MODE:GiveEquipment()
end

-- One toy each. All of them slow people down, none of them wins the round on its own.
local gadgets = {
	"weapon_hg_smokenade_tpik",
	"weapon_hg_flashbang_tpik",
	"weapon_taser",
	"weapon_pan"
}

function MODE:RoundStart()
	for _, ply in ipairs(AlivePlayers()) do
		ply:SetSuppressPickupNotices(true)
		ply.noSound = true

		ply:Give("weapon_hands_sh")
		ply:Give(gadgets[math.random(#gadgets)])
		ply:SelectWeapon("weapon_hands_sh")

		-- Lets everyone grab and throw each other and turns off broken bones, bleeding and pain.
		if ply.organism then ply.organism.superfighter = true end

		zb.GiveRole(ply, "Contestant", Color(230, 160, 40))
		ply:SetSuppressPickupNotices(false)

		timer.Simple(0.1, function()
			if IsValid(ply) then ply.noSound = false end
		end)
	end

	State().nextPotato = CurTime() + self.FirstPotatoDelay
end

function MODE:RoundThink()
	-- Only the potato is supposed to kill, so punches and falls heal quickly.
	for _, ply in ipairs(AlivePlayers()) do
		if ply:Health() < 100 then ply:SetHealth(math.min(ply:Health() + REGEN, 100)) end
	end
end

function MODE:ShouldRoundEnd()
	if #AlivePlayers() <= 1 then return true end
end

function MODE:EndRound()
	local alive = AlivePlayers()
	local winner = #alive == 1 and alive[1] or NULL

	State().potatoes = {}

	for _, ply in player.Iterator() do
		ply:SetNWBool("patates_holder", false)
	end

	if IsValid(winner) then
		winner:GiveExp(math.random(100, 150))
		winner:GiveSkill(math.Rand(0.15, 0.25))
	end

	timer.Simple(2, function()
		net.Start("patates_end")
			net.WriteEntity(IsValid(winner) and winner or NULL)
		net.Broadcast()
	end)
end
--//

--\\ Potatoes
local function SetHolder(potato, ply)
	local now = CurTime()
	local previous = potato.holder

	if IsValid(previous) then previous:SetNWBool("patates_holder", false) end

	potato.holder = ply
	potato.previous = previous
	potato.returnAt = now + RETURN_DELAY
	potato.passAt = now + PASS_DELAY
	potato.explodeAt = math.min(math.max(potato.explodeAt, now + LAST_CHANCE), potato.limit)

	ply:SetNWBool("patates_holder", true)
	ply:EmitSound("buttons/blip1.wav", 80, 140)
	ply:Notify(hg.LPhrase("patates.got_it"), 2, "patates_got_it")
end

local function LightPotato(state, alive)
	local pool, fewest = {}

	for _, ply in ipairs(alive) do
		if not MODE.HasPotato(ply) then
			local times = state.given[ply] or 0

			if not fewest or times < fewest then
				pool, fewest = {}, times
			end

			if times == fewest then pool[#pool + 1] = ply end
		end
	end

	if #pool == 0 then return end

	local ply = pool[math.random(#pool)]
	local now = CurTime()
	local final = #alive <= 3
	local fuse = math.Rand(final and MODE.FinalFuseMin or MODE.FuseMin, final and MODE.FinalFuseMax or MODE.FuseMax)
	local potato = {
		litAt = now,
		explodeAt = now + fuse,
		limit = now + fuse + LAST_CHANCE_LIMIT,
		beepAt = now
	}

	state.given[ply] = (state.given[ply] or 0) + 1
	state.potatoes[#state.potatoes + 1] = potato
	SetHolder(potato, ply)
end

local function PushRagdoll(ragdoll, velocity)
	if not IsValid(ragdoll) then return end

	for i = 0, ragdoll:GetPhysicsObjectCount() - 1 do
		local phys = ragdoll:GetPhysicsObjectNum(i)

		if IsValid(phys) then
			phys:Wake()
			phys:SetVelocity(velocity)
		end
	end
end

local function Explode(state, potato)
	local victim = potato.holder
	local pos = GetCenter(victim)

	table.RemoveByValue(state.potatoes, potato)
	victim:SetNWBool("patates_holder", false)
	state.nextPotato = CurTime() + MODE.NextPotatoDelay

	local effect = EffectData()
	effect:SetOrigin(pos)
	util.Effect("Explosion", effect, true, true)
	util.ScreenShake(pos, 12, 40, 1, 900)

	-- The blast only throws people around, it hurts nobody but the holder.
	for _, ply in ipairs(AlivePlayers()) do
		if ply ~= victim and not ply:InVehicle() then
			local offset = GetCenter(ply) - pos

			if offset:Length() <= BLAST_RADIUS then
				hg.LightStunPlayer(ply, 2)

				timer.Simple(0, function()
					if not IsValid(ply) then return end

					PushRagdoll(ply.FakeRagdoll, (offset:GetNormalized() + vector_up) * BLAST_SPEED * 0.6)
				end)
			end
		end
	end

	TellEveryone("patates.exploded_" .. math.random(4), victim:Name())

	hg.ExplodeHead(hg.GetCurrentCharacter(victim))
	if victim:Alive() then victim:Kill() end

	timer.Simple(0, function()
		if IsValid(victim) then PushRagdoll(victim.RagdollDeath, vector_up * BLAST_SPEED) end
	end)
end

local function IsTouching(a, b)
	local from, to = GetCenter(a), GetCenter(b)
	local offset = to - from

	if math.abs(offset.z) > TOUCH_HEIGHT or offset:Length2D() > TOUCH_DISTANCE then return false end

	-- Not through walls.
	return not util.TraceLine({start = from, endpos = to, mask = MASK_SOLID_BRUSHONLY}).Hit
end

local function FindTouched(potato, alive)
	local holder = potato.holder
	local now = CurTime()

	for _, ply in ipairs(alive) do
		local justPassed = ply == potato.previous and now < potato.returnAt

		if ply ~= holder and not justPassed and not MODE.HasPotato(ply) and IsTouching(holder, ply) then
			return ply
		end
	end
end

function MODE:Think()
	local state = State()
	local now = CurTime()

	if zb.ROUND_STATE ~= 1 or not state.potatoes or (state.nextThink or 0) > now then return end

	state.nextThink = now + THINK_DELAY

	local exploding

	for i = #state.potatoes, 1, -1 do
		local potato = state.potatoes[i]
		local holder = potato.holder

		if not IsValid(holder) or not holder:Alive() or not Playing(holder) then
			-- Left, died some other way or went to spectate: the potato is gone, another one gets lit.
			if IsValid(holder) then holder:SetNWBool("patates_holder", false) end

			table.remove(state.potatoes, i)
			state.nextPotato = now + self.NextPotatoDelay
		elseif now >= potato.explodeAt then
			exploding = potato
		else
			if now >= potato.beepAt then
				-- Speeds up with the age of the potato, which hints at danger without giving the moment away.
				local age = math.Clamp((now - potato.litAt) / self.FuseMax, 0, 1)

				potato.beepAt = now + Lerp(age, 1, 0.2)
				hg.GetCurrentCharacter(holder):EmitSound("buttons/blip1.wav", 75, 90 + age * 60)
			end

			if now >= potato.passAt then
				local touched = FindTouched(potato, AlivePlayers())

				if touched then SetHolder(potato, touched) end
			end
		end
	end

	-- One at a time, so two potatoes can't kill the last two players in the same tick.
	if exploding then Explode(state, exploding) end

	local alive = AlivePlayers()
	local wanted = math.Clamp(math.ceil(#alive / self.PlayersPerPotato), 1, self.MaxPotatoes)

	if #alive > 1 and #state.potatoes < wanted and now >= (state.nextPotato or 0) then
		state.nextPotato = now + 1
		LightPotato(state, alive)
	end
end

-- Keeps the holders networked to everyone, so the markers on the HUD also work behind walls.
function MODE:SetupPlayerVisibility(ply)
	if zb.ROUND_STATE ~= 1 then return end

	for _, potato in ipairs(State().potatoes or {}) do
		if IsValid(potato.holder) and potato.holder ~= ply then AddOriginToPVS(GetCenter(potato.holder)) end
	end

	if not MODE.HasPotato(ply) or not ply:Alive() then return end

	local pos = GetCenter(ply)
	local nearest, nearestDist

	for _, target in ipairs(AlivePlayers()) do
		if target ~= ply and not MODE.HasPotato(target) then
			local dist = GetCenter(target):DistToSqr(pos)

			if not nearestDist or dist < nearestDist then nearest, nearestDist = target, dist end
		end
	end

	if nearest then AddOriginToPVS(GetCenter(nearest)) end
end
--//
