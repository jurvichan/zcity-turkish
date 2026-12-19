-- Default answer for HG_MRP_IsMedic(ply) (asked by milrp/casualty/sv_casualty.lua).
-- With an active character: true if one of its specialties has isMedic, else false.
-- Without one (character lane absent, not loaded, or persistent mode off): nil, so the casualty default applies.

hook.Add("HG_MRP_IsMedic", "hg_mrp_registry_specialty", function(ply)
	local MRP = hg and hg.MRP
	local chars = MRP and MRP.Characters
	if not (chars and chars.GetActive) then return nil end
	local ok, char = pcall(chars.GetActive, ply)
	if not ok or type(char) ~= "table" then return nil end
	return MRP.Permissions.IsMedicChar(char)
end)
