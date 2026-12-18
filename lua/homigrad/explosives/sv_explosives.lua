--
util.AddNetworkString("hg_booom")
hg = hg or {}

function hg.FindOtherExplosive(inflictor,pos,radius)

end

function hg.MakeCombinedExplosion()

end

local DebrisSounds = {
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave01.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave010.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave02.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave03.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave04.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave05.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave06.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave07.wav",
    "explosion_debris/interior/explosion_debris_sprinkle_interior_wave09.wav"
}

local hg, util, ParticleEffect, IsValid, timer, coroutine, Vector = hg, util, ParticleEffect, IsValid, timer, coroutine, Vector

local vecCone = Vector(5, 5, 0)
-- Start immediately and defer cleanup until the next tick, even for short bursts.
function hg.RunShrapnel(ent, co, onFinish)
	if not IsValid(ent) then return end
	local name = "GrenadeCheck_" .. ent:EntIndex()
	local function advance()
		if not co or coroutine.status(co) == "dead" then return end
		local ok, err = coroutine.resume(co)
		if not ok then ErrorNoHalt("Shrapnel: " .. tostring(err) .. "\n") end
	end

	advance()
	timer.Create(name, 0, 0, function()
		if not IsValid(ent) then
			timer.Remove(name)
			return
		end

		advance()
		if not IsValid(ent) or not co or coroutine.status(co) == "dead" or ent.ShrapnelDone then
			timer.Remove(name)
			if not IsValid(ent) then return end
			if onFinish then onFinish() end
			SafeRemoveEntity(ent)
		end
	end)
end

local ExpTypes = {
    Fire = function(Ent, Force, Mass)
		local multi = math.min(Mass / 10,20)
		Force = Force * multi
        local SelfPos, Owner = Ent:LocalToWorld(Ent:OBBCenter()), (IsValid(Ent.owner) and Ent.owner or Ent)
		local rad = (Force / 8)
        util.BlastDamage(Ent, Owner, SelfPos, rad / 0.01905, Force * 2)
		--hgWreckBuildings(Ent, SelfPos, Force / 50)
		hgBlastDoors(Ent, SelfPos, Force / 50, Force / 15)
		--ParticleEffect("pcf_jack_incendiary_ground_sm2",SelfPos + vector_up * 1,vector_up:Angle())
		hg.ExplosionEffect(SelfPos, Force / 0.2, 80)

        net.Start("hg_booom")
            net.WriteVector(SelfPos)
            net.WriteString("Fire")
        net.Broadcast()

		if not IsValid(Ent) then return end
		local multi = math.min(Mass / 5, 20)
		
		local Tr = util.QuickTrace(SelfPos, -vector_up*500, {Ent})
		local fire = CreateVFire(game.GetWorld(), Tr.HitPos, Tr.HitNormal, 150 / 7 * multi, Ent)
		if IsValid(fire) then
			fire:ChangeLife(150)
		end
		for i = 1, multi / 2 do
			local randvec = VectorRand(-1000,1000)--VectorRand(-1,1) * math.random(1000)
			randvec[3] = math.random(100,1000)
			CreateVFireBall(20, 50, SelfPos + vector_up * 10, randvec)
		end

		local dis = rad / 0.01900
		local entsCount = 0
		for i, enta in ipairs(ents.FindInSphere(SelfPos, dis)) do
			local tracePos = enta:IsPlayer() and (enta:GetPos() + enta:OBBCenter()) or enta:GetPos()
			local tr = hg.ExplosionTrace(SelfPos, tracePos, {Ent})
			local phys = enta:GetPhysicsObject()
			if IsValid(phys) then
				entsCount = entsCount + 1
			end
			
			local force = (enta:GetPos() - SelfPos)
			local len = force:Length()
			if len > 0 then force:Div(len) end
			local frac = math.Clamp((dis - len) / dis, 0.5, 1)
			local forceadd = force * frac * 50000

			if enta.organism then
				local behindwall = tr.Entity != enta and tr.MatType != MAT_GLASS
				if IsValid(enta.organism.owner) and enta.organism.owner:IsPlayer() then
					hg.ExplosionDisorientation(enta, 5 * frac / (behindwall and 3 or 1), 6 * frac / (behindwall and 3 or 1))
					hg.RunZManipAnim(enta.organism.owner, "shieldexplosion")
				end
			end

			if tr.Entity != enta then forceadd = forceadd / 5 continue end

			if enta:IsPlayer() then
				hg.AddForceRag(enta, 0, forceadd * 0.5, 0.5)
				hg.AddForceRag(enta, 1, forceadd * 0.5, 0.5)

				timer.Simple(0, function()
					if IsValid(enta) and enta:Alive() and enta.organism then hg.LightStunPlayer(enta) end
				end)
			end

			if not IsValid(phys) then continue end
			phys:ApplyForceCenter(forceadd)
		end

		if entsCount > 10 then
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
		end

		local bullet = {}
		bullet.Src = SelfPos
		bullet.Spread = vecCone
		bullet.Force = 0.01
		bullet.Damage = Force
		bullet.AmmoType = "Metal Debris"
		bullet.Attacker = Owner
		bullet.Distance = 15000
		bullet.DisableLagComp = true
		bullet.Filter = {Ent}
		table.Add(bullet.Filter, hg.drums2)
		local multi = math.min(Mass/5,20)

		local co = coroutine.create(function()
			local LastShrapnel = SysTime()
			for i = 1, multi*3 do
				LastShrapnel = SysTime()
				if not IsValid(Ent) then return end
				bullet.Dir = Ent:GetAngles():Forward() * math.random(-1,1)
				bullet.Spread = vecCone * (i / Mass/5)
				bullet.Attacker = IsValid(Owner) and Owner or Ent
				Ent:FireLuaBullets(bullet, true)
				LastShrapnel = SysTime() - LastShrapnel
				if LastShrapnel > 0.001 then
					coroutine.yield()
				end
			end
			Ent.ShrapnelDone = true
		end)

        util.ScreenShake(SelfPos,100,900,1,5000)

		hg.RunShrapnel(Ent, co)
    end,

    Sharpnel = function(Ent,Force,Mass)
		local rad = (Force / 8)
        local SelfPos, Owner = Ent:LocalToWorld(Ent:OBBCenter()), (IsValid(Ent.owner) and Ent.owner or Ent)
        util.BlastDamage(Ent, Owner, SelfPos, (Force/7.5) / 0.01905, Force * 1)
		--hgWreckBuildings(Ent, SelfPos, Force / 50)
		hgBlastDoors(Ent, SelfPos, Force / 50)

        --ParticleEffect("pcf_jack_groundsplode_medium",SelfPos + vector_up * 1,vector_up:Angle())
		hg.ExplosionEffect(SelfPos, Force / 0.2, 80)

        net.Start("hg_booom")
            net.WriteVector(SelfPos)
            net.WriteString("Sharpnel")
        net.Broadcast()

		local dis = rad / 0.01900
		local entsCount = 0
		for i, enta in ipairs(ents.FindInSphere(SelfPos, dis)) do
			local tracePos = enta:IsPlayer() and (enta:GetPos() + enta:OBBCenter()) or enta:GetPos()
			local tr = hg.ExplosionTrace(SelfPos, tracePos, {Ent})
			local phys = enta:GetPhysicsObject()
			if IsValid(phys) then
				entsCount = entsCount + 1
			end
			
			local force = (enta:GetPos() - SelfPos)
			local len = force:Length()
			if len > 0 then force:Div(len) end
			local frac = math.Clamp((dis - len) / dis, 0.5, 1)
			local forceadd = force * frac * 50000

			if enta.organism then
				local behindwall = tr.Entity != enta and tr.MatType != MAT_GLASS
				if IsValid(enta.organism.owner) and enta.organism.owner:IsPlayer() and not behindwall then
					hg.ExplosionDisorientation(enta, 5 * frac, 6 * frac)
					hg.RunZManipAnim(enta.organism.owner, "shieldexplosion")
				end
			end

			if tr.Entity != enta then forceadd = forceadd / 5 continue end


			if enta:IsPlayer() then
				hg.AddForceRag(enta, 0, forceadd * 0.5, 0.5)
				hg.AddForceRag(enta, 1, forceadd * 0.5, 0.5)

				timer.Simple(0, function()
					if IsValid(enta) and enta:Alive() and enta.organism then hg.LightStunPlayer(enta) end
				end)
			end

			if not IsValid(phys) then continue end
			phys:ApplyForceCenter(forceadd)
		end

		if entsCount > 10 then
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
		end

		local bullet = {}
		bullet.Src = SelfPos
		bullet.Spread = vecCone
		bullet.Force = 0.01
		bullet.Damage = Force
		bullet.AmmoType = "Metal Debris"
		bullet.Attacker = Owner
		bullet.Distance = 15000
		bullet.DisableLagComp = true
		bullet.Filter = {Ent}
		table.Add(bullet.Filter, hg.drums2)
		local multi = math.min(Mass/5,20)

		local co = coroutine.create(function()
			local LastShrapnel = SysTime()
			for i = 1, multi*5 do
				LastShrapnel = SysTime()
				if not IsValid(Ent) then return end
				bullet.Dir = Ent:GetAngles():Forward() * math.random(-1,1)
				bullet.Spread = vecCone * (i / Mass/5)
				bullet.Attacker = IsValid(Owner) and Owner or Ent
				Ent:FireLuaBullets(bullet, true)
				LastShrapnel = SysTime() - LastShrapnel
				if LastShrapnel > 0.001 then
					coroutine.yield()
				end
			end
			Ent.ShrapnelDone = true
		end)

         util.ScreenShake(SelfPos,100,900,1,5000)

		hg.RunShrapnel(Ent, co)
    end,
    Normal = function(Ent,Force)
		local rad = (Force / 8)
        local SelfPos, Owner = Ent:LocalToWorld(Ent:OBBCenter()), (IsValid(Ent.owner) and Ent.owner or Ent)
        util.BlastDamage(Ent, Owner, SelfPos, (Force / 7.5) / 0.01905, Force * 1)
		--hgWreckBuildings(Ent, SelfPos, Force / 50)
		hgBlastDoors(Ent, SelfPos, Force / 50)

        --ParticleEffect("pcf_jack_groundsplode_small",SelfPos + vector_up * 1,vector_up:Angle())
		hg.ExplosionEffect(SelfPos, Force / 0.2, 80)

        net.Start("hg_booom")
            net.WriteVector(SelfPos)
            net.WriteString("Normal")
        net.Broadcast()

		local dis = rad / 0.01900
		local entsCount = 0
		for i, enta in ipairs(ents.FindInSphere(SelfPos, dis)) do
			local tracePos = enta:IsPlayer() and (enta:GetPos() + enta:OBBCenter()) or enta:GetPos()
			local tr = hg.ExplosionTrace(SelfPos, tracePos, {Ent})
			local phys = enta:GetPhysicsObject()
			if IsValid(phys) then
				entsCount = entsCount + 1
			end
			
			local force = (enta:GetPos() - SelfPos)
			local len = force:Length()
			if len > 0 then force:Div(len) end
			local frac = math.Clamp((dis - len) / dis, 0.5, 1)
			local forceadd = force * frac * 50000

			if enta.organism then
				local behindwall = tr.Entity != enta and tr.MatType != MAT_GLASS
				if IsValid(enta.organism.owner) and enta.organism.owner:IsPlayer() and not behindwall then
					hg.ExplosionDisorientation(enta, 5 * frac, 6 * frac)
					hg.RunZManipAnim(enta.organism.owner, "shieldexplosion")
				end
			end

			if tr.Entity != enta then forceadd = forceadd / 5 continue end


			if enta:IsPlayer() then
				hg.AddForceRag(enta, 0, forceadd * 0.5, 0.5)
				hg.AddForceRag(enta, 1, forceadd * 0.5, 0.5)

				timer.Simple(0, function()
					if IsValid(enta) and enta:Alive() and enta.organism then hg.LightStunPlayer(enta) end
				end)
			end

			if not IsValid(phys) then continue end
			phys:ApplyForceCenter(forceadd)
		end

		if entsCount > 10 then
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
			EmitSound(DebrisSounds[math.random(#DebrisSounds)], Ent:GetPos(), Ent:EntIndex(), CHAN_AUTO, 1, 80)
		end

		if not IsValid(Ent) then return end
		 util.ScreenShake(SelfPos,100,900,1,2000)
		SafeRemoveEntity(Ent)
    end,
}

function hg.PropExplosion(Ent, ExpType, Force, Mass)
	if Ent.HasExploded then return end
	Ent.HasExploded = true
	
    ExpTypes[ExpType](Ent,Force, Mass)
end

local expItems = {
    ["models/props_c17/oildrum001_explosive.mdl"] = {ExpType = "Fire", Force = 75},
    ["models/props_junk/gascan001a.mdl"] = {ExpType = "Fire", Force = 40},
    ["models/props_junk/propane_tank001a.mdl"] = {ExpType = "Sharpnel", Force = 30},
    ["models/props_junk/metalgascan.mdl"] = {ExpType = "Fire", Force = 40},
    ["models/props_junk/PropaneCanister001a.mdl"] = {ExpType = "Sharpnel", Force = 40},
    ["models/props_c17/canister01a.mdl"] = {ExpType = "Sharpnel", Force = 45},
    ["models/props_c17/canister02a.mdl"] = {ExpType = "Sharpnel", Force = 45},
    ["models/props_c17/canister_propane01a.mdl"] = {ExpType = "Fire", Force = 50}
}

hg.expItems = expItems

hook.Add("EntityTakeDamage", "ExplosiveDamage", function( target, dmginfo )
	if IsValid(target) and expItems[target:GetModel()] then
		hook.Run("ExplosivesTakeDamage", target, dmginfo)

		local rnd = CurrentRound and CurrentRound()
		if (rnd and rnd.name == "coop" and dmginfo:IsDamageType(DMG_BLAST_SURFACE + DMG_BLAST + DMG_BURN + DMG_BULLET + DMG_BUCKSHOT + DMG_AIRBOAT) or dmginfo:IsDamageType(DMG_BLAST_SURFACE + DMG_BLAST + DMG_BURN)) and not target.babahnut then
			target.hp = target.hp or 50
			target.hp = target.hp - (dmginfo:GetDamage() / (dmginfo:IsDamageType(DMG_BURN) and 12.5 or 0.5))
			if target.hp <= 0 and ( !target.Volume or target.Volume > 0 ) and not target.babahnut then
				local tbl = expItems[target:GetModel()]
				target.babahnut = true
				
				hg.PropExplosion( target, tbl.ExpType, (target.Volume or tbl.Force) * 2, target:GetPhysicsObject():GetMass() )
			end
		end

		--dmginfo:SetDamageType(DMG_ACID)
		dmginfo:ScaleDamage(0)

		return true
	end
end)
