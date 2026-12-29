local MODE = MODE

MODE.name = "funye"

local colorBomb = Color(230, 160, 40)
local colorDanger = Color(255, 60, 40)
local colorTarget = Color(120, 220, 120)
local colorIntro = Color(230, 160, 40)
local colorWinner, colorWinnerUp = Color(217, 201, 99), Color(207, 181, 59)
local colorOut, colorOutUp = Color(85, 85, 85), Color(75, 75, 75)

local winner = NULL

net.Receive("funye_start", function()
	winner = NULL
	surface.PlaySound("snd_jack_hmcd_deathmatch.mp3")
	zb.RemoveFade()
end)

local function GetCenter(ply)
	return hg.GetCurrentCharacter(ply):WorldSpaceCenter()
end

local function IsPlaying(ply)
	return ply:Alive() and ply:Team() ~= TEAM_SPECTATOR
end

--\\ The bomb strapped to the holder's chest
local bombModel
local bombLight = Material("sprites/light_glow02_add")

-- On Spine2 +X runs up the spine and +Y out of the chest, so this lays the flat side of the bomb on the chest.
local chestPos, chestAng = Vector(2, 7, 0), Angle(0, 0, -90)
local lightOffset = Vector(0, 0, 7)

local function GetBomb()
	if IsValid(bombModel) then return bombModel end

	-- The Counter-Strike mode's bomb, at the same size.
	local path, scale = "models/jmod/explosives/bombs/c4/w_c4_planted.mdl", 0.5

	if not file.Exists(path, "GAME") then
		path, scale = "models/weapons/w_slam.mdl", 1
	end

	bombModel = ClientsideModel(path, RENDERGROUP_OPAQUE)
	if not IsValid(bombModel) then return end

	bombModel:SetNoDraw(true)
	bombModel:SetModelScale(scale, 0)

	return bombModel
end

function MODE:PostDrawTranslucentRenderables(bDepth, bSkybox, isDraw3DSkybox)
	if bDepth or bSkybox or isDraw3DSkybox or zb.ROUND_STATE ~= 1 then return end

	for _, ply in player.Iterator() do
		-- Your own bomb would only block your view, the HUD tells you about it.
		local hidden = ply == LocalPlayer() and GetViewEntity() == ply

		if not hidden and MODE.HasBomb(ply) and ply:Alive() and not ply:IsDormant() then
			local model = GetBomb()
			if not model then return end

			local character = hg.GetCurrentCharacter(ply)
			local bone = character:LookupBone("ValveBiped.Bip01_Spine2")
			local matrix = bone and character:GetBoneMatrix(bone)
			local pos, ang = character:WorldSpaceCenter(), character:GetAngles()

			if matrix then
				pos, ang = LocalToWorld(chestPos, chestAng, matrix:GetTranslation(), matrix:GetAngles())
			end

			model:SetPos(pos)
			model:SetAngles(ang)
			model:SetupBones()
			model:DrawModel()

			-- Blinks at a constant rate, it says nothing about the time left.
			if CurTime() % 0.5 < 0.25 then
				render.SetMaterial(bombLight)
				render.DrawSprite(LocalToWorld(lightOffset, angle_zero, pos, ang), 24, 24, colorDanger)
			end
		end
	end
end
--//

--\\ HUD
function MODE:RenderScreenspaceEffects()
	if zb.ROUND_START + 7.5 < CurTime() then return end

	local fade = math.Clamp(zb.ROUND_START + 7.5 - CurTime(), 0, 1)

	surface.SetDrawColor(0, 0, 0, 255 * fade)
	surface.DrawRect(-1, -1, ScrW() + 1, ScrH() + 1)
end

local function DrawMarker(ply, key, color)
	local pos = GetCenter(ply)
	local screen = (pos + Vector(0, 0, 60)):ToScreen()

	if not screen.visible then return end

	local meters = math.Round(pos:Distance(EyePos()) * 0.0254)

	draw.SimpleTextOutlined(hg.L(key, ply:Name(), meters), "ZB_InterfaceMedium", screen.x, screen.y, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
end

local function DrawIntro()
	local fade = math.Clamp(zb.ROUND_START + 8 - CurTime(), 0, 1)

	if fade <= 0 or not lply:Alive() then return end

	zb.RemoveFade()
	colorIntro.a = 255 * fade

	draw.SimpleText(hg.L("funye.title"), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.1, zb.ModeUI.TitleColor(fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	draw.SimpleText(hg.L("funye.intro"), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.5, colorIntro, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	zb.ModeUI.DrawObjective(hg.L("funye.objective"), colorIntro)
end

local function DrawHolderWarning()
	local pulse = math.abs(math.sin(CurTime() * 6))
	local edge = ScreenScale(6)

	surface.SetDrawColor(255, 40, 20, 60 + 120 * pulse)
	surface.DrawRect(0, 0, sw, edge)
	surface.DrawRect(0, sh - edge, sw, edge)
	surface.DrawRect(0, edge, edge, sh - edge * 2)
	surface.DrawRect(sw - edge, edge, edge, sh - edge * 2)

	colorDanger.g = 60 + 120 * pulse
	draw.SimpleTextOutlined(hg.L("funye.you_have"), "ZB_HomicideMediumLarge", sw * 0.5, sh * 0.76, colorDanger, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, color_black)
end

function MODE:HUDPaint()
	DrawIntro()

	if zb.ROUND_STATE ~= 1 then return end

	local isHolder = lply:Alive() and MODE.HasBomb(lply)
	local eyePos = EyePos()
	local alive = 0
	local nearest, nearestDist

	for _, ply in player.Iterator() do
		if IsPlaying(ply) then
			alive = alive + 1

			if ply ~= lply and not ply:IsDormant() then
				if MODE.HasBomb(ply) then
					DrawMarker(ply, "funye.marker_holder", colorBomb)
				elseif isHolder then
					local dist = GetCenter(ply):DistToSqr(eyePos)

					if not nearestDist or dist < nearestDist then nearest, nearestDist = ply, dist end
				end
			end
		end
	end

	if isHolder then
		DrawHolderWarning()

		if nearest then DrawMarker(nearest, "funye.marker_target", colorTarget) end
	end

	draw.SimpleTextOutlined(hg.L("funye.alive", alive), "ZB_InterfaceMedium", sw * 0.5, sh * 0.04, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
end
--//

--\\ Results. hmcdEndMenu is the global every mode uses, so a new round of any mode closes it.
local function CloseEndMenu()
	if IsValid(hmcdEndMenu) then hmcdEndMenu:Remove() end

	hmcdEndMenu = nil
end

local function DrawFrame(panel, w, h)
	hg.DrawBlur(panel)
	surface.SetDrawColor(255, 0, 0, 128)
	surface.DrawOutlinedRect(0, 0, w, h, 2.5)
end

local function AddPlayerRow(scroll, ply)
	local row = vgui.Create("DButton", scroll)
	row:SetTall(math.max(32, ScreenScale(17)))
	row:Dock(TOP)
	row:DockMargin(8, 6, 8, -1)
	row:SetText("")

	row.Paint = function(self, w, h)
		if not IsValid(ply) then return end

		local won = ply == winner

		surface.SetDrawColor(won and colorWinner or colorOut)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(won and colorWinnerUp or colorOutUp)
		surface.DrawRect(0, h / 2, w, h / 2)

		zb.ModeUI.DrawPlayerResult(self, w, h, ply)
	end

	row.DoClick = function()
		if not IsValid(ply) then return end
		if ply:IsBot() then chat.AddText(colorDanger, hg.L("modes-a.bot_profile")) return end

		gui.OpenURL("https://steamcommunity.com/profiles/" .. ply:SteamID64())
	end

	scroll:AddItem(row)
end

local function CreateEndMenu()
	CloseEndMenu()
	surface.PlaySound("ambient/alarms/warningbell1.wav")

	local sizeX, sizeY = ScrW() / 2.5, ScrH() / 1.2

	hmcdEndMenu = vgui.Create("ZFrame")
	hmcdEndMenu:SetPos(ScrW() / 1.3 - sizeX / 2, ScrH() / 2 - sizeY / 2)
	hmcdEndMenu:SetSize(sizeX, sizeY)
	hmcdEndMenu:MakePopup()
	hmcdEndMenu:SetKeyboardInputEnabled(false)
	hmcdEndMenu:ShowCloseButton(false)

	local close = vgui.Create("DButton", hmcdEndMenu)
	close:SetPos(5, 5)
	zb.ModeUI.SetupClose(close)
	close.DoClick = CloseEndMenu

	hmcdEndMenu.Paint = function(self, w, h)
		DrawFrame(self, w, h)

		local text = IsValid(winner) and hg.L("funye.won", winner:Name()) or hg.L("funye.nobody_won")
		text = zb.ModeUI.Fit(text, "ZB_InterfaceMediumLarge", w - 2 * (close:GetWide() + 12))
		draw.SimpleText(text, "ZB_InterfaceMediumLarge", w / 2, ScreenScale(7), color_white, TEXT_ALIGN_CENTER)
	end

	local scroll = vgui.Create("DScrollPanel", hmcdEndMenu)
	scroll:SetPos(10, 80)
	scroll:SetSize(sizeX - 20, sizeY - 90)
	scroll.Paint = DrawFrame

	-- The winner is always the first row.
	if IsValid(winner) then AddPlayerRow(scroll, winner) end

	for _, ply in player.Iterator() do
		if ply:Team() ~= TEAM_SPECTATOR and ply ~= winner then AddPlayerRow(scroll, ply) end
	end
end

net.Receive("funye_end", function()
	winner = net.ReadEntity()
	CreateEndMenu()
end)

function MODE:RoundStart()
	CloseEndMenu()
end
--//
