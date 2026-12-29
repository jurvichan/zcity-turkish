--
hg = hg or {}
hg.WeaponSelector = hg.WeaponSelector or {}
local WS = hg.WeaponSelector

function WS.GetPrintName( self )
	local class = self:GetClass()
	local phrase = language.GetPhrase(class)
	return phrase ~= class and phrase or self:GetPrintName()
end

WS.Show = 0
WS.Transparent = 0
WS.LastSelectedSlot = 0
WS.LastSelectedSlotPos = 0

WS.SelectedSlot = 0
WS.SelectedSlotPos = 0

local shadow = Color(0, 0, 0)
local foreground = Color(255, 255, 255)

function WS.DrawText(text, font, posX, posY, color, textAlign)
    shadow.a = WS.Transparent * 255
    foreground.r, foreground.g, foreground.b, foreground.a = color.r, color.g, color.b, shadow.a
    draw.DrawText(text, font, posX + 2, posY + 2, shadow, textAlign)
    draw.DrawText(text, font, posX, posY, foreground, textAlign)
end

local function selectedWeapon(weapons)
    local selected = weapons[WS.SelectedSlot]
    local previous = weapons[WS.LastSelectedSlot]
    return selected and selected[WS.SelectedSlotPos] or previous and previous[WS.LastSelectedSlotPos] or weapons[0][0]
end

function WS.GetSelectedWeapon()
    local weapons = WS.GetWeaponTable(LocalPlayer())
    if weapons then return selectedWeapon(weapons) end
end

local function sortWeapons(a, b)
    return (a.SlotPos or 0) > (b.SlotPos or 0)
end

function WS.GetWeaponTable( ply )
    if not IsValid( ply ) or not ply:Alive() then return end
    local WeaponsGet = ply:GetWeapons()
    local FormatedTable = {
        [0] = {}, [1] = {}, [2] = {}, [3] = {}, [4] = {}, [5] = {},
    }

    table.sort(WeaponsGet, sortWeapons)

    for k,wep in ipairs(WeaponsGet) do
        local tTbl = FormatedTable[wep.Slot or 0] or FormatedTable[0]
        local iMinPos = math.Clamp((wep.SlotPos or 1) - 1, 0, #tTbl)
        local iPos = tTbl[ iMinPos ] and #tTbl + 1 or iMinPos
        tTbl[ iPos ] = wep
    end
    return FormatedTable
end

-- PrintName and Instructions may be a phrase of the game, like #GMOD_Physgun
local function Phrase(text)
    return text:sub(1, 1) == "#" and language.GetPhrase(text:sub(2)) or text
end

-- Breaks a text into lines with this many letters
local function Wrap(text, letters)
    local lines = {}

    for part in utf8.force(text):gmatch("[^\n]+") do
        local line = ""

        for word in part:gmatch("%S+") do
            if line ~= "" and utf8.len(line) + utf8.len(word) >= letters then
                lines[#lines + 1] = line
                line = word
            else
                line = line == "" and word or line .. " " .. word
            end
        end

        if line ~= "" then lines[#lines + 1] = line end
    end

    return lines
end

-- Maker and description of a weapon. The controls after the first paragraph always stay. The few descriptions that are longer
-- than this only tell the history of the weapon, so three lines of them are enough.
local infoKey, info
local function GetInfo(wep)
    if wep.DrawWeaponInfoBox == false then return {} end

    local author, text = wep.Author or "", Phrase(wep.Instructions or "")
    local key = author .. "\n" .. text
    if key == infoKey then return info end

    local about, controls = text:match("^(.-)\n%s*\n(.*)$")
    local lines, rest = Wrap(about or text, 42), Wrap(controls or "", 42)

    if #lines > 3 and #lines + #rest > 7 then
        for i = #lines, 4, -1 do lines[i] = nil end
        lines[3] = lines[3]:gsub("%p+$", "") .. "…"
    end

    table.Add(lines, rest)
    if author ~= "" then table.insert(lines, 1, author) end
    infoKey, info = key, lines

    return info
end

-- The list stands on the right side, where the screen sinks into the dark. All sizes are pixels on a 1920x1080 screen.
local top, step, gap = 144, 46, 14 -- upper end of the list, height of a name, space between two slots
local picture, infoStep = 400, 26 -- width of the icon, height of a line below it

-- Places the weapons below each other, a selected one needs more space. Returns the rows and the height of the list.
local function Layout(weapons, selectedWep, lines)
    local rows, tall = {}, 0

    for i = 0, #weapons do
        local slotTbl = weapons[i]
        if not next(slotTbl) then continue end

        local first = true
        for Id = 0, #slotTbl do
            local wep = slotTbl[Id]
            if not wep then continue end

            local selected = wep == selectedWep
            rows[#rows + 1] = {wep = wep, y = tall, number = (first or selected) and i + 1, selected = selected}
            tall = tall + (selected and 58 + picture / 2 + lines * infoStep + 12 or step)
            first = false
        end

        tall = tall + gap
    end

    return rows, tall
end

function WS.WeaponSelectorDraw( ply )
    if not IsValid( ply ) or not ply:Alive() or GetGlobalBool("RadialInventory", false) then return end
    if WS.Show < CurTime() then 
        WS.SelectedSlot = WS.LastSelectedSlot 
        WS.SelectedSlotPos = -1
        
        return 
    end
    local Weapons = WS.GetWeaponTable( ply )
    local SelectedWep = selectedWeapon(Weapons)
    if not IsValid(SelectedWep) then return end
    WS.Transparent = LerpFT( 0.2, WS.Transparent, math.min( WS.Show - CurTime(), 1 ) )

    local tape = hg.Tape
    local about = GetInfo(SelectedWep)
    local rows, tall = Layout(Weapons, SelectedWep, #about)

    -- A full bag gets smaller letters, so that everything fits on the screen.
    local scale = math.min(ScrW() / 1920, ScrH() / 1080)
    local room = ScrH() / scale - top - 80
    if room / tall < 0.8 then
        about = {}
        rows, tall = Layout(Weapons, SelectedWep, 0)
    end

    local fit = math.min(1, room / tall)
    local function S(size) return math.Round(size * scale * fit) end

    local numbers = ScrW() - tape.S(60)
    local names = numbers - tape.S(58)
    local start = tape.S(top)
    local small, big = tape.Letter(42 * fit), tape.Letter(104 * fit)

    surface.SetAlphaMultiplier(WS.Transparent)

    local middle = start + S(tall) / 2
    local half = math.max(tape.S(470), S(tall) / 2 + tape.S(110))
    tape.Dark(true, 0, ScrH(), function(y)
        return tape.S(780), 0.995 * math.exp(-((y - middle) / half) ^ 4)
    end)

    for _, row in ipairs(rows) do
        local y = start + S(row.y)
        local name = Phrase(WS.GetPrintName(row.wep))

        if row.selected then
            local letter = big
            local wide = tape.Wide(name, letter)
            if wide > tape.S(480) then letter = math.max(small, math.floor(letter * tape.S(480) / wide)) end

            local bottom = y + S(90) -- of the letters
            tape.Write(name, letter, names, bottom - tape.Tall(letter), tape.white, TEXT_ALIGN_RIGHT, tape.S(800), true)
            tape.Write(tostring(row.number), tape.Letter(60 * fit), numbers, bottom - tape.Tall(letter) / 2 - tape.Tall(tape.Letter(60 * fit)) / 2, tape.blood, TEXT_ALIGN_RIGHT, nil, true)

            if row.wep.DrawWeaponSelection then
                row.wep:DrawWeaponSelection(names - S(picture), y + S(58), S(picture), S(picture / 2), 255)
            end

            for i, line in ipairs(about) do
                tape.Write(line, tape.Letter(28 * fit), names, y + S(58 + picture / 2 + (i - 1) * infoStep), tape.grey, TEXT_ALIGN_RIGHT, nil, true)
            end
        else
            tape.Write(name, small, names, y, tape.bone, TEXT_ALIGN_RIGHT, tape.S(800), true)
            if row.number then tape.Write(tostring(row.number), small, numbers, y, tape.grey, TEXT_ALIGN_RIGHT, nil, true) end
        end
    end

    surface.SetAlphaMultiplier(1)
end

-- Changer
local tAcceptKeys = {
    ["slot1"] = 1,
    ["slot2"] = 2,
    ["slot3"] = 3,
    ["slot4"] = 4,
    ["slot5"] = 5,
    ["slot6"] = 6,
}

--[[
    Table:
        [1]	=	Weapon [52][weapon_hands_sh]
        [2]	=	Weapon [117][weapon_bigconsumable]
        [3]	=	Weapon [121][weapon_handcuffs_key]
        [4]	=	Weapon [122][weapon_handcuffs]
        [5]	=	Weapon [123][weapon_traitor_poison1]
        [6]	=	Weapon [124][weapon_traitor_suit]
        [7]	=	Weapon [125][weapon_matches]

    TableFormated:
    [0]:
		[0]	=	Weapon [126][weapon_physgun]
		[1]	=	Weapon [52][weapon_hands_sh]
    [1]:
    [2]:
    [3]:
		[1]	=	Weapon [117][weapon_bigconsumable]
		[2]	=	Weapon [121][weapon_handcuffs_key]
		[3]	=	Weapon [122][weapon_handcuffs]
		[4]	=	Weapon [123][weapon_traitor_poison1]
		[5]	=	Weapon [125][weapon_matches]
    [4]:
    [5]:
		[1]	=	Weapon [124][weapon_traitor_suit]
--]]

local function moveSlot(weapons, step)
    local count = #weapons + 1 -- Slots start at zero.
    for offset = 1, count do
        local slot = (WS.SelectedSlot + offset * step) % count
        local pos = step < 0 and #weapons[slot] or 0
        if weapons[slot][pos] then
            WS.SelectedSlot, WS.SelectedSlotPos = slot, pos
            return
        end
    end
end

local LastSelected = 0

local function get_active_tool(ply, tool)
    local activeWep = ply:GetActiveWeapon()
    if not IsValid(activeWep) or activeWep:GetClass() ~= "gmod_tool" or activeWep.Mode ~= tool then return end
    return activeWep:GetToolObject(tool)
end

local function canUseSelector(ply)
    local wep = ply:GetActiveWeapon()
    local tool = get_active_tool(ply, "submaterial")
    if tool and IsValid(ply:GetEyeTraceNoCursor().Entity) then
        return true
    end

    return IsAiming(ply) or (IsValid(wep) and wep:GetClass() == "weapon_physgun" and ply:KeyDown(IN_ATTACK)) or (lply.organism and lply.organism.pain and lply.organism.pain > 100) or GetGlobalBool("RadialInventory", false)
end

function WS.ChangeSelectionWep( ply, key )
    if not IsValid( ply ) or not ply:Alive() or GetGlobalBool("RadialInventory", false) then return end
    if ply.organism and ply.organism.otrub then return end
    if canUseSelector( ply ) then return end
    --print(canUseSelector( ply ))
    --print("Table")
    --PrintTable( WS.GetWeaponTable( ply ) )
    local iPos = tAcceptKeys[ key ]
    if iPos or key == "invnext" or key == "invprev" or key == "lastinv" then

        local Weapons = WS.GetWeaponTable( ply )

        WS.Show = CurTime() + 4
        --print(key)
        surface.PlaySound("arc9_eft_shared/weapon_generic_rifle_spin"..math.random(10)..".ogg")
        if iPos then
            iPos = iPos - 1
            if LastSelected ~= iPos then 
                WS.SelectedSlotPos = -1
            end
            WS.SelectedSlotPos = (Weapons[iPos] and LastSelected == iPos and WS.SelectedSlotPos + 1 > #Weapons[iPos] and 0 or math.min( WS.SelectedSlotPos + 1, #Weapons[iPos] )) or 0
            WS.SelectedSlot = iPos
            LastSelected = iPos
            --print(WS.SelectedSlotPos)
            --print(iPos)
            --print( Weapons[WS.SelectedSlot][WS.SelectedSlotPos] )
        elseif key == "invprev" then
            WS.SelectedSlotPos = WS.SelectedSlotPos - 1
            --print(WS.SelectedSlotPos)
            if not Weapons[WS.SelectedSlot] or WS.SelectedSlotPos < 0 then
                moveSlot(Weapons, -1)
            end
            --WS.SelectedSlot = Weapons[WS.SelectedSlot] and #Weapons[WS.SelectedSlot] > (WS.SelectedSlotPos + 1) and WS.SelectedSlot + 1 or WS.SelectedSlot + 1 > #Weapons - 1 and 0 or 0
        elseif key == "invnext" then
            WS.SelectedSlotPos = WS.SelectedSlotPos + 1
            --print(WS.SelectedSlotPos)
            if not Weapons[WS.SelectedSlot] or not Weapons[WS.SelectedSlot][WS.SelectedSlotPos] then
                moveSlot(Weapons, 1)
            end
        elseif key == "lastinv" and IsValid(WS.LastInv) then
            WS.Show = 0
            WS.LastInv = WS.LastInv or "weapon_hands_sh"
            local oldwep = ply:GetActiveWeapon()
            input.SelectWeapon( WS.LastInv )
            WS.LastInv = oldwep
        end

    end
end

function WS.SetActuallyWeapon( ply, cmd )
    if not IsValid( ply ) or not ply:Alive() or GetGlobalBool("RadialInventory", false) then return end
    if (cmd:KeyDown( IN_ATTACK ) or cmd:KeyDown( IN_ATTACK2 )) and WS.Show > CurTime() then

        if WS.Selected and WS.Selected > CurTime() then 
            cmd:RemoveKey(IN_ATTACK) 
            cmd:RemoveKey(IN_ATTACK2) 
        else
            cmd:RemoveKey(IN_ATTACK)
            cmd:RemoveKey(IN_ATTACK2) 
            --print(WS.GetSelectedWeapon())
            
            local selected = WS.GetSelectedWeapon()
            if IsValid(selected) then
                WS.LastInv = WS.LastInv ~= ply:GetActiveWeapon() and WS.LastInv or ply:GetActiveWeapon()
                input.SelectWeapon(selected)
            end
            cmd:RemoveKey(IN_ATTACK)
            cmd:RemoveKey(IN_ATTACK2) 

            WS.LastSelectedSlot = WS.SelectedSlot
            WS.LastSelectedSlotPos = WS.SelectedSlotPos
            WS.Selected = CurTime() + 0.2
            WS.Show = CurTime() + 0.2
            surface.PlaySound("arc9_eft_shared/weapon_generic_spin"..math.random(1,10)..".ogg")
        end
    end
end

hook.Add( "PlayerBindPress", "WeaponSelector_PlayerBindPress", WS.ChangeSelectionWep )

hook.Add( "HUDPaint", "WeaponSelector_Draw", function()
    WS.WeaponSelectorDraw( LocalPlayer() )
end)

hook.Add( "StartCommand", "WeaponSelector_StartCommand", WS.SetActuallyWeapon )

local tHideElements = {
    ["CHudWeaponSelection"] = true
}

hook.Add("HUDShouldDraw", "WeaponSelector_HUDShouldDraw", function(sElementName)
    if tHideElements[sElementName] then return false end
end)

-- Я ТАК ЗАДОЛБАЛСЯ ПРОСТО УБЕЙТЕ МЕНЯ ХАХАХАХАХАХАХАХАХАХААХАХАХАХАХАХА
-- ПОЛЧАСА Я ПЫТАЛСЯ СДЕЛАТЬ НОРМЛАЬНОЕ ПЕРЕКЛЮЧЕНИЕ ГОВНА!!!
-- ЗАТО ПОЛУЧИЛОСЬ!!!!
-- УЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭЭ
--[[
    /\_/\
    |_ _|
    |   |__
   /_|_____\ -- IT'S SO OVER
--]]