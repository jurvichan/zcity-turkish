-- COMMAND_ChatL comes from lua/homigrad/sv_commands.lua; the fallback keeps this file usable on its own
local function ChatL(ply, key, ...)
	if COMMAND_ChatL then return COMMAND_ChatL(ply, key, ...) end
	ply:ChatPrint(hg.L(key, ...))
end

COMMANDS.sendtospawn = {
	function(ply, args)
		if not ply:IsAdmin() then return end
		local plya = #args > 0 and args[1] or ply:Name()
		for i, ply2 in pairs(player.GetListByName(plya)) do
			if ply2:Alive() then
				ply2:Spawn()
				ChatL(ply, "admin.sendtospawn_done", ply2:Name())
			end
		end
	end,
	1
}

COMMANDS.give = {
	function(ply, args)
		if not ply:IsAdmin() then return end
		local plya = #args > 1 and args[1] or ply:Name()
		local wep = #args > 1 and args[2] or args[1]
		if not isstring(wep) or wep == "" then return end
		for i, ply2 in pairs(player.GetListByName(plya)) do
			if ply2:Alive() then
				local ent = ply2:Give( wep )
                if not IsValid(ent) then return end

                ent:Use(ply2)
				ChatL(ply, "admin.give_done", ply2:Name())
			end
		end
	end,
	1
}

COMMANDS.respawn = {
	function(ply, args)
		if not ply:IsAdmin() then return end
		local plya = #args > 0 and args[1] or ply:Name()
		for i, ply2 in pairs(player.GetListByName(plya)) do
			if ply2:Alive() then continue end
			ply2:Spawn()
            ApplyAppearance(ply2, nil, nil, nil, true)

			local hands = ply2:Give("weapon_hands_sh")
			if IsValid(hands) then ply2:SelectWeapon(hands) end
			
			ChatL(ply, "admin.respawn_done", ply2:Name())
		end
	end,
	1
}