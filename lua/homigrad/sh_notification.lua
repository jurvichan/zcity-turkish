local hg_furcity = ConVarExists("hg_furcity") and GetConVar("hg_furcity") or CreateConVar("hg_furcity", 0, bit.bor(FCVAR_REPLICATED, FCVAR_ARCHIVE, FCVAR_LUA_SERVER), "Toggle phrase furryfier :3", 0, 1)

hg.fur = {
	" rawr~",
	" mrrrph~~",
	" meow :3",
	" uwu",
	" >w<",
	" OwO",
	" ^w^",
	" *blushes*",
	" -w-",
	" ~w~",
	" mrrawr~~",
	" mrrp~",
	" mrreow~",
	" mwah~",
	"~",
	"~~"
}

local translateSymbol = {
	["r"] = "w",
	["R"] = "W",
	["l"] = "w",
	["L"] = "W",
	["з"] = "в",
	["З"] = "В",
	["ш"] = "ф",
	["Ш"] = "Ф",
	--["ч"] = "т",
	--["Ч"] = "Т",
	--["у"] = "ю",
	--["У"] = "Ю",
	--["т"] = "в",
	--["Т"] = "В",
}

local repeating = {
	["r"] = true,
	["R"] = true,
	["р"] = true,
	["Р"] = true,
}

// можно сделать чтобы оно просто брало стринг, текущее местоположение буквы и добавляло ещё сверху
//



function hg.FurrifyPhrase(msg)
	local chars = {}
	for _, code in utf8.codes(utf8.force(msg)) do
		chars[#chars + 1] = utf8.char(code)
	end

	-- local lastpos = 0
	-- while lastpos != -1 do
	--     local newpos = string.find(msg, "[rR]", lastpos)

	-- end


	--i нельзя менять
	for i = #chars, 1, -1 do
		if repeating[chars[i]] and math.random(2) == 1 then
			for i2 = 1, math.random(3) do
				table.insert(chars, i, chars[i])
			end
		elseif translateSymbol[chars[i]] and math.random(2) == 1 then
			chars[i] = translateSymbol[chars[i]]
		end
	end--legendary

	msg = table.concat(chars)

	if math.random(4) == 1 then
		msg = msg..hg.fur[math.random(#hg.fur)]
	end

	return msg
end

if CLIENT then
	local hg_old_notificate = ConVarExists("hg_old_notificate") and GetConVar("hg_old_notificate") or CreateConVar("hg_old_notificate",0,{FCVAR_USERINFO,FCVAR_ARCHIVE},"Toggle old notifications (chatprints)",0,1)

	surface.CreateFont("BerserkFont", {
		font = "Who asks Satan",
		size = ScreenScale(25),
		extended = true,
		weight = 400,
		antialias = true,
	})

	surface.CreateFont("HuyFont", {
		font = "BudgetLabel",
		extended = true,
		size = ScreenScale(9),
		weight = 0,
		blursize = 0,
		scanlines = 0,
		antialias = true,
		strikeout = false,
		shadow = false,
		outline = false,
	})

	surface.CreateFont("SmallHuyFont", {
		font = "BudgetLabel",
		extended = true,
		size = ScreenScale(7),
		weight = 0,
		blursize = 0,
		scanlines = 0,
		antialias = true,
		strikeout = false,
		shadow = false,
		outline = false,
	})

	hg.notifications = hg.notifications or {}
	hg.notificationFont = "HuyFont"

	hook.Add("Player_Death","removeNotifications",function(ply)
		if ply != lply then return end

		//hg.currentNotification = nil
		hg.notifications = {}
	end)

	hook.Add("Player Spawn","removeNotificationsa",function(ply)
		if ply != lply then return end

		hg.currentNotification = nil
		hg.notifications = {}
	end)

	hook.Add("HG_OnOtrub","removeNotificationsb",function(ply)
		if ply != lply then return end

		//hg.currentNotification = nil
		hg.notifications = {}
	end)

	local defaultShowTimer = 3

	local function CreateNotification(msg, showTimer, clr)
		if hg_furcity:GetBool() or lply.PlayerClassName == "furry" then
			msg = hg.FurrifyPhrase(msg)
		end

		if lply:IsBerserk() then
			return
		end

		table.insert(hg.notifications, {msg, (showTimer or defaultShowTimer), clr or Color(255, 255, 255, 255)})
	end

	local function CreateNotificationBerserk(msg, showTimer, clr)
		if hg_furcity:GetBool() or lply.PlayerClassName == "furry" then
			msg = hg.FurrifyPhrase(msg) -- uhhhh... hate to break it to you but-
		end

		local tbl = hg.currentNotification

		local clr = tbl and tbl[4] and IsColor(tbl[4]) and tbl[4] or Color(255, 255, 255, 255)
		if tbl and clr and tbl[1] then
			chat.AddText(Color(clr.r, clr.g, clr.b, 255), (last_message or tbl[1]).."\n")
		end

		hg.currentNotification = nil
		hg.notifications = {}

		table.insert(hg.notifications, {msg, (showTimer or defaultShowTimer), clr or Color(255, 255, 255, 255)})
	end

	local PLAYER = FindMetaTable("Player")

	function PLAYER:Notify(...)
		return CreateNotification(...)
	end

	function PLAYER:NotifyBerserk(...)
		return CreateNotificationBerserk(...)
	end

	net.Receive("HGNotificate",function()
		local msg = net.ReadString()
		local clr = net.ReadColor()

		if msg == "" then return end

		CreateNotification(msg, showtime, clr)
	end)

	net.Receive("HGNotificateBerserk",function()
		local msg = net.ReadString()
		local clr = net.ReadColor()

		if msg == "" then return end

		CreateNotificationBerserk(msg, showtime, clr)
	end)

	-- Server sent a phrase object (hg.LPhrase): translate it into the local language here.
	net.Receive("HGNotificateL", function()
		local phrase = hg.Lang.ReadPhrase()
		local clr = net.ReadColor()
		local berserk = net.ReadBool()
		local garble = net.ReadBool()

		local msg = hg.L(phrase)
		if msg == "" then return end

		-- same brain damage garbling the server applies to plain string notifications
		if garble then
			local chars = {}
			for _, code in utf8.codes(utf8.force(msg)) do
				local char = utf8.char(code)
				if math.random(3) == 1 and char != "?" and char != "." then
					char = math.random(1, 2) > 1 and "m" or "b"
				end
				chars[#chars + 1] = char
			end
			msg = table.concat(chars)
		end

		if berserk then
			CreateNotificationBerserk(msg, showtime, clr)
		else
			CreateNotification(msg, showtime, clr)
		end
	end)

	hg.CreateNotification = CreateNotification
	hg.CreateNotificationBerserk = CreateNotificationBerserk

	local time_spent = CurTime()
	local coloruse = Color(255,255,255,255)
	local function NotificationsThink()
		//if hg.currentNotification or #hg.notifications == 0 then return end
		if #hg.notifications == 0 then return end
		if hg.currentNotification then return end
		if !lply:Alive() then hg.notifications = {} return end
		if lply.organism and lply.organism.otrub then return end
		local tbl = hg.notifications[1]

		if tbl and istable(tbl) and not table.IsEmpty(tbl) then
			local msg = utf8.force(tbl[1])
			local clr = tbl[3] or color_white
			hg.currentNotification = {msg, time_spent, tbl[2], Color(clr.r, clr.g, clr.b), length = utf8.len(msg)}

			table.remove(hg.notifications,1)
		end--показываем только одну нотификацию за раз (остальные держим в уме....)
	end

	local colBrown = Color(40,40,40)
	local oldclick = 0

	sound.Add({
		name = "peepsnd",
		channel = CHAN_AUTO,
		volume = 0.5,
		level = 30,
		pitch = {150, 150},
		sound = "snd_jack_peep.wav"
	})

	local last_message
	local last_time

	local bluewhite = Color(187, 187, 255)
	local shadow = Color(0, 0, 0)
	local glow, halo = Color(0, 0, 0), Color(0, 0, 0)
	local trail = {}
	for hue = 330, 370 do
		trail[hue] = HSVToColor(hue % 360, 0.8, 0.9)
	end

	local transform = Matrix()
	local origin, factor = Vector(), Vector()
	local function PushTextTransform(x, y, scale)
		origin.x, origin.y = x, y
		factor.x, factor.y, factor.z = scale, scale, 1
		transform:Identity()
		transform:SetTranslation(origin)
		transform:SetScale(factor)
		cam.PushModelMatrix(transform, true)
	end

	local function NotificationsDraw()
		time_spent = CurTime()
		lply = LocalPlayer()
		local org = lply.organism
		if not org or not org.pain or not org.brain then return end
		//if org.otrub and !last_message then return end

		//if hg_old_notificate:GetBool() then return end
		local tbl = hg.currentNotification

		if tbl and istable(tbl) and not table.IsEmpty(tbl) then
			local msg, time, timeshow, clr = tbl[1], tbl[2], tbl[3], tbl[4]

			local mul = ((org.brain > 0.1 or org.pulse < 50) and 3 or 1)// * (org.fear > 0 and math.max(1 - org.fear, 0.6) or 1)
			local time_one_symbol = 0.06 * mul//(lply.organism and lply.organism.fear >= 0.5 and 0.5 or 1)
			local length = tbl.length or utf8.len(msg)
			local time_to_read = math.max(1, length) * time_one_symbol
			local wait = math.Clamp(time_to_read / 3 * math.Clamp(1 - #hg.notifications / 1, 0.25, 1), 1, 4) + timeshow

			if (time + time_to_read + wait > time_spent) then
				local part = math.min(1 - (time + time_to_read - time_spent) / time_to_read, 1)
				local part2 = (wait + math.min(time + time_to_read - time_spent, 0)) / wait

				local click = math.max(0, math.ceil(part * length))
				if tbl.click ~= click then
					tbl.click = click
					tbl.prefix = click > 0 and utf8.sub(msg, 1, click) or ""
				end
				local txt = tbl.prefix
				if not last_message and length != click and txt:EndsWith(".") then
					tbl[2] = tbl[2] + FrameTime() / 1.5
				end

				if click != oldclick and not last_message then
					sound.Play("peepsnd", render.GetViewSetup().origin - vector_up * 10)
					//surface.PlaySound("peepsnd")
					oldclick = click
				end

				coloruse.r = clr.r
				coloruse.g = math.min(math.Clamp(((90 - org.pain) / 90) * 255, 0, 255), clr.g)
				coloruse.b = math.min(math.Clamp(((90 - org.pain) / 90) * 255, 0, 255), clr.g)

				if (org.otrub or !lply:Alive()) then
					if not last_message then
						last_message = txt:gsub(" $", "") .. (click != length and "-" or "")
						last_time = time_spent
						clr.r, clr.g, clr.b = coloruse.r, coloruse.g, coloruse.b
					end
				else
					last_message = nil
					last_time = nil
				end

				local furry = not hg.underberserk2 and lply.PlayerClassName == "furry"
				local font = furry and "ZB_ProotOSMedium" or hg.notificationFont
				if tbl.font ~= font or tbl.width ~= ScrW() then
					tbl.font, tbl.width = font, ScrW()
					surface.SetFont(font)
					-- Fit the complete message once so the typewriter stays at a stable size.
					local textWidth = surface.GetTextSize(msg)
					tbl.maxScale = tbl.width * 0.9 / math.max(1, textWidth)
				end
				txt = last_message or txt
				local col = coloruse
				col.a = 255 * (last_time and (last_time + 2 - time_spent) or part2)
				colBrown.a = col.a
				local x, y = ScrW() / 2, ScrH() * 5 / 6

				if hg.underberserk2 then
					local intensity = hg.berserkIntensity or 0
					local scale = math.min(1 + intensity / 4, tbl.maxScale)
					local rand = org.berserk * 2 * (col.a / 255)
					PushTextTransform(x + math.Rand(-rand, rand), y + math.Rand(-rand, rand), scale)
					render.PushFilterMag(TEXFILTER.ANISOTROPIC)
					local previous = DisableClipping(true)
					local dx, dy = -math.sin(RealTime() * 7) * intensity / 2, -math.cos(RealTime() * 7) * intensity / 2
					local tint
					for i = 1, 40 do
						local hue = math.Round(350 + math.sin(SysTime() + i / 50) * 10 * intensity)
						tint = trail[math.Clamp(hue, 330, 370)]
						tint.a = math.max(0, col.a - i * 5)
						draw.SimpleText(txt, font, dx * i, dy * i, tint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					end
					tint.a = col.a
					glow.r, glow.g, glow.b, glow.a = tint.r, tint.g, tint.b, math.min(col.a, 50)
					halo.r, halo.g, halo.b, halo.a = tint.r, tint.g, tint.b, math.min(col.a, 10)
					draw.GlowingText(txt, font, 0, 0, tint, glow, halo, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					DisableClipping(previous)
					render.PopFilterMag()
					cam.PopModelMatrix()
				else
					local pain = org.pain > 10 and org.pain / 10 or 0
					local jitter = (255 - clr.g) / 255 * 2
					x = x + math.Rand(0, pain) + math.Rand(0, jitter)
					y = y + math.Rand(0, pain) + math.Rand(0, jitter)
					if tbl.maxScale < 1 then
						PushTextTransform(x, y, tbl.maxScale)
						x, y = 0, 0
					end
					if furry then
						shadow.a, bluewhite.a = col.a, col.a
						draw.SimpleText(txt, font, x + 2, y + 2, shadow, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
						draw.SimpleText(txt, font, x, y, bluewhite, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					else
						draw.SimpleTextOutlined(txt, font, x, y, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1.5, colBrown)
					end
					if tbl.maxScale < 1 then cam.PopModelMatrix() end
				end
			else
				chat.AddText(clr, (last_message or msg) .. "\n")

				last_message = nil
				last_time = nil

				hg.currentNotification = nil
			end
		end
	end

	hook.Add("DrawOverlay", "HGNotificationsThink", NotificationsDraw)
	hook.Add("Think", "HGNotificationsThink", NotificationsThink)
else
	concommand.Add("hg_notify", function(ply, cmd, args)
		if not ply:IsAdmin() then return end
		for i, ply in pairs(player.GetListByName(args[1])) do
			//(ply, msg, delay, msgKey, showTime, func, clr)
			ply:Notify(args[2], 6, nil, 0, nil, Color(args[3] or 255, args[4] or 255, args[5] or 255))
		end
	end)
end
