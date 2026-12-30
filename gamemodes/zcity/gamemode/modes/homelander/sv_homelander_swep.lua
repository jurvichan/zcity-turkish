-- Makes the Homelander SWEP [THE BOYS] (3720595282, class weapon_homelander) and its base (3723540354) work with ZCity.
-- Only wraps their public functions from the outside. Without the addons nothing here runs.

-- The game mode sets the limit to 100000 (hook "ffuckk" in homigrad/sv_util.lua). The strong punch pushes bodies and
-- props with 20000-32000 units per second, and at that speed the physics engine crashes the whole server.
local MAX_VELOCITY = 2000 -- the default of Garry's Mod

local normalLimit

-- The limit is only low while somebody has the weapon, afterwards the old one comes back.
local function UpdateLimit()
	local exists = #ents.FindByClass("weapon_homelander") > 0
	if exists == (normalLimit ~= nil) then return end

	local settings = physenv.GetPerformanceSettings()

	if exists then
		normalLimit = settings.MaxVelocity
		settings.MaxVelocity = math.min(normalLimit, MAX_VELOCITY)
	else
		settings.MaxVelocity = normalLimit
		normalLimit = nil
	end

	physenv.SetPerformanceSettings(settings)
end

local function WeaponChanged(ent)
	if ent:GetClass() == "weapon_homelander" then timer.Simple(0, UpdateLimit) end
end

hook.Add("InitPostEntity", "ZB_HomelanderSwep", function()
	local base = theboysbase
	if not (base and base.DealDamage and base.ResolveCharacterTarget) or base.zcityWrapped then return end

	base.zcityWrapped = true

	-- The ragdoll of a player who lies on the ground counts as the player.
	local resolve = base.ResolveCharacterTarget

	function base.ResolveCharacterTarget(ent, options)
		return IsValid(ent) and ent:GetClass() == "prop_ragdoll" and hg.RagdollOwner(ent) or resolve(ent, options)
	end

	-- ZCity ignores every damage that contains DMG_CRUSH.
	local deal = base.DealDamage

	function base.DealDamage(weapon, ent, hit, options)
		if IsValid(ent) and ent:IsPlayer() and hit.damageType then
			hit = setmetatable({damageType = bit.band(hit.damageType, bit.bnot(DMG_CRUSH))}, {__index = hit})
		end

		return deal(weapon, ent, hit, options)
	end

	-- Players on the ground cannot be grabbed, the addon would make a second ragdoll for them.
	hook.Add("TheBoysBase.CanControl", "ZB_HomelanderSwep", function(_, target)
		if IsValid(target) and IsValid(target.FakeRagdoll) then return false end
	end)

	hook.Add("OnEntityCreated", "ZB_HomelanderSwep", WeaponChanged)
	hook.Add("EntityRemoved", "ZB_HomelanderSwep", WeaponChanged)

	-- The mode has its own endurance, bullets have to reach it.
	RunConsoleCommand("homelander_sv_bulletproof", "0")
end)
