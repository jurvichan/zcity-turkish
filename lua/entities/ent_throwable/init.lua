AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
include("shared.lua")

function ENT:Initialize()
	self:SetModel(self.WorldModel)
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)
	self:SetCollisionGroup(COLLISION_GROUP_NONE)
	self:SetUseType(USE_TOGGLE)
	self:DrawShadow(true)
	self:SetModelScale(self.modelscale or 1)
	local phys = self:GetPhysicsObject()
	if IsValid(phys) then
		phys:SetMass(2)
		phys:Wake()
		phys:EnableMotion(true)
	end
	self.created = CurTime()

	timer.Simple(0, function()
		if not IsValid(self) then return end

		self:SetModelScale(self.modelscale or 1)
	end)

	timer.Simple(0.5,function()
		if not IsValid(self) then return end
		
		self:SetOwner()
	end)
end

function ENT:Think()
	local phys = self:GetPhysicsObject()
	if self.constrained or not IsValid(phys) then return end
	local speed = phys:GetVelocity():LengthSqr()
	if self.AeroDrag then
		AeroDrag(self, self:GetAngles():Forward(), 10)
	end
	self:SetCollisionGroup(speed < 220000 and COLLISION_GROUP_WEAPON or COLLISION_GROUP_NONE)
end

function ENT:PhysicsCollide(data, phys)
	if data.Speed < 400 then return end
	if self.removed or not IsValid(data.HitEntity) then return end
	
	self.Penetration = self.penetration or 1
	local dmginfo = DamageInfo()
	dmginfo:SetAttacker(IsValid(self.owner) and self.owner or self)
	dmginfo:SetInflictor(self)
	dmginfo:SetDamage((self.damage or 20) * math.Clamp((data.Speed / self.MaxSpeed), 0, 1))
	dmginfo:SetDamageForce(data.OurOldVelocity)
	dmginfo:SetDamageType(self.DamageType or DMG_SLASH)
	dmginfo:SetDamagePosition(data.HitPos)
	data.HitEntity:TakeDamageInfo(dmginfo)
	if not IsValid(self) or not IsValid(data.HitEntity) then return end

	if data.HitEntity.organism then
		self:EmitSound(self.AttackHitFlesh, 65)
	end

	if (data.HitEntity.organism) and ((self.DamageType or DMG_SLASH) == DMG_SLASH) and !self.shouldntlodge then

		local pos, ang = self:GetPos(), self:GetAngles()

		local hitent = data.HitEntity

		local tr = {}
		tr.start = pos
		tr.endpos = pos + data.OurOldVelocity
		tr.filter = self
		local tr = util.TraceLine(tr)
		local bone = tr.PhysicsBone
		local modelBone = hitent:TranslatePhysBoneToBone(bone)
		if not modelBone or modelBone < 0 then return end
		local mat = hitent:GetBoneMatrix(modelBone)
		if not mat then return end

		local lpos, lang = WorldToLocal(tr.HitPos, ang, mat:GetTranslation(), mat:GetAngles())

		local org = hitent.organism
		org.LodgedEntities = org.LodgedEntities or {}
		org.LodgedEntities[#org.LodgedEntities + 1] = {
			PhysBoneID = bone,
			OffsetPos = lpos,
			OffsetAng = lang,
			model = self:GetModel(),
			takeent = self.wep,
		}

		net.Start("organism_send")

		local tbl = {}
		tbl.LodgedEntities = org.LodgedEntities
		tbl.owner = org.owner
	
		net.WriteTable(tbl)
		net.WriteBool(true)
		net.WriteBool(false)
		net.WriteBool(false)
		net.WriteBool(true)
		net.Broadcast()

		self.removed = true
		self:Remove()
	end
end

function ENT:Use(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	if self.created + 0.5 > CurTime() then return end
	if self.removed then return end
	if self.wep then
		local wep = ents.Create(self.wep)
		if not IsValid(wep) then return end
		wep:Spawn()
		if not IsValid(wep) then return end
		wep:SetPos(self:GetPos())
		wep:SetAngles(self:GetAngles())
		wep.poisoned2 = self.poisoned2
		self.removed = true

		local tbl = constraint.FindConstraint(self, "Weld")
		if tbl and IsValid(tbl.Ent2) then
			if tbl.Ent2:IsPlayer() or tbl.Ent2:IsRagdoll() then
				local dmginfo = DamageInfo()
				dmginfo:SetAttacker(IsValid(self.owner) and self.owner or self)
				dmginfo:SetInflictor(self)
				dmginfo:SetDamage(self.returndamage or 10)
				dmginfo:SetDamagePosition(self:GetPos())
				dmginfo:SetDamageType(DMG_SLASH)
				self.PainMultiplier = 0.5
				tbl.Ent2:TakeDamageInfo(dmginfo)
				if IsValid(tbl.Ent2) and tbl.Ent2.organism then
					hg.organism.AddWoundManual(tbl.Ent2,self.returnblood or 10,vector_origin,angle_zero,tbl["Bone2"] or 0,CurTime())
				end
			end
		end

		if IsValid(self) then self:Remove() end
		if not IsValid(ply) or not IsValid(wep) then return end
		if not hook.Run("PlayerCanPickupWeapon",ply,wep) then wep.IsSpawned = true wep.init = true return end

		ply:PickupWeapon(wep)
	end
end
