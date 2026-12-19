COMMANDS = COMMANDS or {}

util.AddNetworkString("ZC_PMS_Apply")
util.AddNetworkString("ZC_PMS_Reset")
util.AddNetworkString("ZC_PMS_Open")
util.AddNetworkString("ZC_PMS_Armor")

local function CanUse(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return false end
	if engine.ActiveGamemode() == "sandbox" then return true end
	return ply:IsAdmin()
end

net.Receive("ZC_PMS_Apply", function(len, ply)
	if not CanUse(ply) or len < 32 or len > 4096 * 8 then return end
	if hook.Run("HG_CanChangeAppearance", ply) == false then return end
	if (ply.zc_pms_next or 0) > CurTime() then return end
	ply.zc_pms_next = CurTime() + 0.15
	if not ply:Alive() then ply:ChatPrintL("player-ui.model_alive") return end

	local mdl = net.ReadString()
	local skin = net.ReadUInt(8)
	local groupsStr = net.ReadString()
	local nick = net.ReadString()

	if not isstring(mdl) or not string.StartsWith(mdl, "models/") or not string.EndsWith(mdl, ".mdl") then return end
	if #mdl > 260 or mdl:find("..", 1, true) or mdl:find("\\", 1, true) then return end
	if not groupsStr:match("^[%d ]*$") then return end
	if IsUselessModel(mdl) or not util.IsValidModel(mdl) then return end
	util.PrecacheModel(mdl)

	local Appearance = ply.CurAppearance or hg.Appearance.GetRandomAppearance()
	Appearance.AColthes = ""
	ply:SetNetVar("Accessories", "")
	ply:SetModel(mdl)
	ply:SetBodyGroups("00000000000000000000")
	ply:SetSubMaterial()
	ply:SetPlayerColor(ply:GetNWVector("PlayerColor", vector_origin))

	ply:SetSkin(math.Clamp(skin, 0, math.max(ply:SkinCount() - 1, 0)))

	local groups = string.Explode(" ", groupsStr or "")
	for k = 0, ply:GetNumBodyGroups() - 1 do
		local index = tonumber(groups[k + 1]) or 0
		ply:SetBodygroup(k, math.Clamp(index, 0, math.max(ply:GetBodygroupCount(k) - 1, 0)))
	end

	if nick ~= "" and #nick <= 100 and hg.Appearance and not hg.Appearance.IsInvalidName(nick) then
		ply:SetNWString("PlayerName", nick)
	end
end)

net.Receive("ZC_PMS_Armor", function(len, ply)
	if not CanUse(ply) or len ~= 1 or (ply.nextArmorToggle or 0) > CurTime() then return end
	ply.nextArmorToggle = CurTime() + 0.1
	ply:SetNetVar("HideArmorRender", net.ReadBool())
end)

net.Receive("ZC_PMS_Reset", function(len, ply)
	if not CanUse(ply) or len ~= 0 or not ply:Alive() then return end
	if hook.Run("HG_CanChangeAppearance", ply) == false then return end
	if (ply.nextModelReset or 0) > CurTime() then return end
	ply.nextModelReset = CurTime() + 0.15

	ApplyAppearance(ply, nil, nil, nil, true)
	ply:ChatPrintL("player-ui.model_restored")
end)

local function OpenSelector(ply)
	if not CanUse(ply) then
		if IsValid(ply) then ply:ChatPrintL("player-ui.model_access") end
		return
	end

	net.Start("ZC_PMS_Open")
	net.Send(ply)
end

COMMANDS.models = {function(ply, args)
	OpenSelector(ply)
end, 0}

COMMANDS.pms = COMMANDS.models
COMMANDS.modelselector = COMMANDS.models
