util.AddNetworkString("NI_SelectWeapon")

net.Receive("NI_SelectWeapon", function(len, ply)
	if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return end
	if not GetGlobalBool("RadialInventory", false) or not ply.organism or ply.organism.otrub then return end
	if len < 1 or len > 32 or (ply.nextRadialSelect or 0) > CurTime() then return end
	ply.nextRadialSelect = CurTime() + 0.05

	local wep = net.ReadEntity()
	if not IsValid(wep) or not wep:IsWeapon() or wep:GetOwner() ~= ply then return end
	if ply:GetActiveWeapon() == wep or ply:GetWeapon(wep:GetClass()) ~= wep then return end
	ply:SelectWeapon(wep:GetClass())
end)

local enableNewInv = CreateConVar("hg_radialinventory", 0, FCVAR_SERVER_CAN_EXECUTE, "Toggle radial (NMRIH-like) inventory", 0, 1)
cvars.AddChangeCallback("hg_radialinventory", function(convar_name, value_old, value_new)
	SetGlobalBool("RadialInventory", enableNewInv:GetBool())
end)