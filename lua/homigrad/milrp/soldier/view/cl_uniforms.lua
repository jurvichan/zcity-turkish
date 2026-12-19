-- The live player, fake and corpse are different render parents. Never hand a
-- model from one to another, even when they have the same uniform key.
local id = "HG_MRP_UniformView"
local uniforms = hg.MRP.Uniforms
local distance = CreateClientConVar("hg_mrp_uniform_distance", "8192", true, false,
	"Maximum distance to draw modular uniform parts, in Source units", 128, 32768)
-- Keep handles reachable across Lua auto-refresh until OnReloaded removes them.
local bodies = hg.MRP.UniformViewBodies or {}
hg.MRP.UniformViewBodies = bodies
local restorePack = {}
local blood = Material(util.DecalMaterial("Blood"))
local thirdPerson = GetConVar("hg_thirdperson")
local firstPersonRag = GetConVar("hg_firstperson_ragdoll")
local firstPersonDeath = GetConVar("hg_firstperson_death")
local goPro = GetConVar("hg_gopro")
-- The pack's base body has a coarse shadow-only mesh (material ".../shadow"). With the camera inside the head it can
-- show up as large dark triangles when looking down, so it is not drawn on the body the viewer is looking out of.
-- Set to 1 to draw it anyway (also the quickest way to check whether an artefact comes from that mesh).
local firstPersonShadowMesh = CreateClientConVar("hg_mrp_uniform_fp_shadowmesh", "0", true, false,
	"Draw the base body's shadow-only mesh on your own first-person body", 0, 1)

local function persistent()
	return zb and zb.IsPersistent and zb.IsPersistent()
end

local function release(ent)
	local body = bodies[ent]
	if not body then return end

	bodies[ent] = nil
	if body.shadowHidden and body.shadowIndex and IsValid(ent) then ent:SetSubMaterial(body.shadowIndex, nil) end
	for _, model in pairs(body.models) do
		if IsValid(model) then model:Remove() end
	end
end

-- Clear both PrePlayerDraw's list and the compatibility legs. The pack can
-- repopulate these asynchronously after spawn, or transfer them to a rag.
-- Its validator only sets "111" if group 1 is zero. Our base already uses 111.
local function suppressPack(ent)
	if not EFTPMS or not (ent.EFTPMS_Parts or ent.EFTPMS_Legs) then return end
	if ent:IsPlayer() then restorePack[ent] = true end
	if ent.EFTPMS_Parts and EFTPMS.ClearParts then
		EFTPMS.ClearParts(ent)
		ent.EFTPMS_Parts = nil
	end
	ent.EFTPMS_Legs = nil
end

local function resolve(ent)
	local key = uniforms.GetKey(ent)
	local body = bodies[ent]
	if body and body.key == key then return body end
	if body then release(ent) end
	if not key then return end

	local uniform = uniforms.GetFor(ent)
	body = {key = key, models = {}}
	bodies[ent] = body
	if uniform and next(uniform.parts) then
		body.uniform = uniform
		local c = uniform.playerColor
		if c then body.color = Vector(c.r / 255, c.g / 255, c.b / 255) end
		suppressPack(ent)
	end
	return body
end

hook.Add("HG_MRP_UniformChanged", id, function(ply, uniform)
	release(ply)
	if uniform and persistent() then resolve(ply) end
end)

hook.Add("EntityRemoved", id, function(ent)
	restorePack[ent] = nil
	release(ent)
end)
hook.Add("NotifyShouldTransmit", id, function(ent, transmitting)
	if not transmitting then release(ent) end
end)

local function clear()
	for ent in pairs(bodies) do release(ent) end
	for ply in pairs(restorePack) do restorePack[ply] = nil end
end

hook.Add("PreCleanupMap", id, clear)
hook.Add("ShutDown", id, clear)
hook.Add("OnReloaded", id, clear)

-- Off-screen bodies may never reach the draw hook again. Drop stale keys
-- here as well, and catch delayed EFT refreshes before PrePlayerDraw.
hook.Add("PreRender", id, function()
	if not next(bodies) and not next(restorePack) then return end
	local active = persistent()
	for ent, body in pairs(bodies) do
		if not active or not IsValid(ent) or ent:IsDormant() or uniforms.GetKey(ent) ~= body.key then
			release(ent)
		elseif body.uniform then
			suppressPack(ent)
		end
	end

	-- A class Off/On pair can arrive in one tick. Only hand control back if the
	-- uniform really went away and the player still uses the pack's base.
	for ply in pairs(restorePack) do
		if not IsValid(ply) then
			restorePack[ply] = nil
		elseif not bodies[ply] and not ply:IsDormant() and (not active or not uniforms.GetKey(ply)) then
			restorePack[ply] = nil
			if EFTPMS and EFTPMS.RefreshPM and EFTPMS.IsActive(ply) then EFTPMS.RefreshPM(ply) end
		end
	end
end)

local function playerColor(model)
	local parent = model:GetParent()
	return model.uniformColor or (IsValid(parent) and parent:GetPlayerColor()) or vector_origin
end

local function attach(model, ent, part)
	model:SetParent(ent)
	model:SetLocalPos(vector_origin)
	model:SetLocalAngles(angle_zero)
	if part.bonemerge ~= false then
		model:AddEffects(EF_BONEMERGE + EF_BONEMERGE_FASTCULL)
	end
end

local function createPart(ent, body, part)
	local model = ClientsideModel(part.model, RENDERGROUP_OPAQUE)
	if not IsValid(model) then return end
	model:SetNoDraw(true)
	-- The EFT base has its own shadow-only mesh. No free-standing part shadows.
	model:DrawShadow(false)
	attach(model, ent, part)
	model.uniformColor = body.color
	model.GetPlayerColor = playerColor
	if part.skin then model:SetSkin(math.Clamp(part.skin, 0, math.max(0, model:SkinCount() - 1))) end
	if part.material then model:SetMaterial(part.material) end
	if part.bodygroups then
		for name, value in pairs(part.bodygroups) do
			local index = isnumber(name) and name or model:FindBodygroupByName(name)
			if index and index >= 0 and index < model:GetNumBodyGroups() then
				model:SetBodygroup(index, math.Clamp(value, 0, math.max(0, model:GetBodygroupCount(index) - 1)))
			end
		end
	end
	return model
end

-- HG_PostRenderBody runs BEFORE sh_render scales the head bone. Mirror the
-- camera choice instead of reading last frame's matrix or changing the parent.
local function hideHead(ent, ply)
	local org = ent.new_organism or ent.organism
	local fountains = GetNetVar("fountains")
	if (org and org.headamputated) or (fountains and fountains[ent]) then return true end
	if ent == follow and firstPersonDeath:GetBool() then return true end

	local viewer = LocalPlayer()
	if not viewer:Alive() and viewer:GetNWEntity("spect") == ply then
		return viewer:GetNWInt("viewmode", viewmode or 0) == 1
	end
	if GetViewEntity() ~= ply then return false end
	if Glide and Glide.Camera and not Glide.Camera.isInFirstPerson and viewer == ply
		and viewer:InVehicle() and hg.NoCameraInCar(viewer:GetVehicle()) then return false end
	if goPro:GetBool() then return false end
	if ent ~= ply and firstPersonRag:GetBool() then return true end
	return not thirdPerson:GetBool() and (ent == ply or not hg.RagdollCombatInUse(ply))
end

-- SnatchModelInstance only transfers decals on the (now blank) base. Project
-- the same bone-local wound snapshots used by cl_main onto each visible mesh.
-- The server replaces and re-sorts the list, so a count isn't a revision.
local function projectWounds(model, ent, marks)
	if not marks then return end
	for i = 1, #marks do
		local mark = marks[i]
		local name = mark[4]
		local bone = name and model:LookupBone(name) and ent:LookupBone(name)
		local matrix = bone and ent:GetBoneMatrix(bone)
		if matrix and mark[2] and mark[3] then
			local pos, ang = LocalToWorld(mark[2], mark[3], matrix:GetTranslation(), matrix:GetAngles())
			util.DecalEx(blood, model, pos, ang:Forward(), color_white, 0.25, 0.25)
		end
	end
end

local function updateWounds(model, ent, wounds, arterial)
	if model.uniformWounds == wounds and model.uniformArterial == arterial then return end
	model.uniformWounds, model.uniformArterial = wounds, arterial
	model:RemoveAllDecals()
	projectWounds(model, ent, wounds)
	projectWounds(model, ent, arterial)
end

hook.Add("HG_PostRenderBody", id, function(ent, ply)
	if not persistent() or not IsValid(ent) or not IsValid(ply) or ent:IsDormant() then return end
	if ent:IsPlayer() and (not ent:Alive() or hg.GetCurrentCharacter(ent) ~= ent) then return end
	local body = resolve(ent)
	local uniform = body and body.uniform
	if not uniform or ent:GetModel() ~= uniform.model then return end
	local limit = distance:GetFloat()
	-- Sample across passes instead of allocating position vectors per draw.
	local now = RealTime()
	if not body.nextRangeCheck or now >= body.nextRangeCheck or body.limit ~= limit then
		body.inRange = ent:GetPos():DistToSqr(EyePos()) <= limit * limit
		body.nextRangeCheck = now + 0.1
		body.limit = limit
	end
	if not body.inRange then return end

	-- Some ragdolls arrive without the player's bodygroups. Correct only the
	-- visual slots specified by the uniform, leaving the shadow group intact.
	if ent:IsRagdoll() then
		for name, value in pairs(uniform.bodygroups) do
			local index = isnumber(name) and name or ent:FindBodygroupByName(name)
			if index and index >= 0 and ent:GetBodygroup(index) ~= value then ent:SetBodygroup(index, value) end
		end
	end

	local hidden = hideHead(ent, ply)

	local hideShadowMesh = hidden and not firstPersonShadowMesh:GetBool()
	if (body.shadowHidden or false) ~= hideShadowMesh then
		if body.shadowIndex == nil then
			body.shadowIndex = false
			local materials = ent:GetMaterials()
			for i = 1, #materials do
				if string.EndsWith(string.lower(materials[i]), "/shadow") then
					body.shadowIndex = i - 1
					break
				end
			end
		end
		if body.shadowIndex then ent:SetSubMaterial(body.shadowIndex, hideShadowMesh and "null" or nil) end
		body.shadowHidden = hideShadowMesh
	end
	local frame = FrameNumber()
	local retry = not body.retryAt or now >= body.retryAt
	for slot, part in pairs(uniform.parts) do
		local model = body.models[slot]
		if not IsValid(model) then
			if retry then
				model = createPart(ent, body, part)
				body.models[slot] = model
				if not IsValid(model) then body.retryAt = now + 1 end
			end
		elseif model:GetParent() ~= ent then
			attach(model, ent, part)
		end
		if IsValid(model) and not (hidden and (slot == "head" or slot == "headgear")) then
			model:SetupBones()
			updateWounds(model, ent, ent.wounds or ply.wounds, ent.arterialwounds or ply.arterialwounds)
			-- Don't deduplicate by frame: projected textures can draw the same body again.
			model:DrawModel()
			model.uniformDrawFrame = frame
		end
	end
end)

local function debugBody(label, ent)
	if not IsValid(ent) then print(id, label, "no entity") return end
	local uniform = uniforms.GetFor(ent)
	local body = bodies[ent]
	print(id, label, ent, uniforms.GetKey(ent), uniform and uniform.model, "actual", ent:GetModel(), "frame", FrameNumber())
	if not uniform then return end
	for slot, part in pairs(uniform.parts) do
		local model = body and body.models[slot]
		print("  ", slot, part.model, "parent", IsValid(model) and model:GetParent() or "-",
			"drawn", IsValid(model) and model.uniformDrawFrame == FrameNumber(), "last", IsValid(model) and model.uniformDrawFrame)
	end
end

concommand.Add("hg_mrp_uniform_debug", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	debugBody("target", ply:GetEyeTrace().Entity)
	debugBody("local", ply)
	local current = hg.GetCurrentCharacter(ply)
	if current ~= ply then debugBody("current", current) end
end)
