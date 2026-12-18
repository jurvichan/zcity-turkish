if SERVER then
    util.AddNetworkString("ZB_GiveRole")

    function zb.GiveRole(ply, name, color)
        hook.Run( "ZB_GettingRole", ply, name )
        net.Start("ZB_GiveRole")
            net.WriteTable({
                name = name or "WHO ARE YOU?",
                color = color or color_white
            })
        net.Send(ply)
    end
else
    net.Receive("ZB_GiveRole",function()
        LocalPlayer().role = net.ReadTable() or false
    end)    
end

if CLIENT then
    -- Display name only: lply.role.name keeps the original value used by hooks and comparisons.
    local roleCache = {}

    function zb.RoleDisplayName(name)
        if not isstring(name) then return "" end
        local cached = roleCache[name]
        if cached then return cached end

        local result = name
        if hg and hg.L then
            local key = "gm-core.role_" .. string.lower(name):gsub("[^%w]+", "_")
            local txt = hg.L(key)
            if txt ~= key then result = txt end
        end

        roleCache[name] = result
        return result
    end

    hook.Add("HG_LanguageChanged", "ZB_RoleDisplayNameCache", function()
        roleCache = {}
    end)
end
