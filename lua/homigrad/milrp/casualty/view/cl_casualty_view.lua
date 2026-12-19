-- Client-only casualty and persistent respawn line. Both getters allocate snapshots,
-- so keep them out of HUDPaint and count down from CurTime deadlines locally.
local id = "HG_MRP_CasualtyView"
local demo = CreateClientConVar("hg_mrp_casualty_view_demo", "0", false, false, "Preview the casualty HUD", 0, 1)
local down, medic, distance, approaching, expires
local dead, respawnAt

local function onCasualty(state)
	down = state.down
	medic, distance, approaching = state.medicName, state.medicDistance, state.medicApproaching
	expires = state.timeLeft and CurTime() + state.timeLeft
end

hook.Add("HG_MRP_CasualtyStateChanged", id, onCasualty)
local casualty = hg and hg.MRP and hg.MRP.Casualty
if casualty and casualty.GetViewState then onCasualty(casualty.GetViewState()) end

-- Match the respawn contract's sampling interval, including mode changes.
timer.Create(id, 0.2, 0, function()
	local respawn = hg and hg.MRP and hg.MRP.Respawn
	if not (respawn and respawn.GetViewState and zb and zb.IsPersistent and zb.IsPersistent()) then
		dead, respawnAt = false, nil
		return
	end

	local state = respawn.GetViewState()
	dead = state.dead
	respawnAt = state.respawnAt > 0 and state.respawnAt or nil
end)

local font, clockFont = "MRP_Casualty", "MRP_CasualtyClock"
local background = Color(15, 18, 22)
local scale, pad, margin, height, stroke
local label, labelW, labelH, clock, clockW, clockH
local lastName, shortName, lastMetres, lastApproach, lastSeconds, lastDead
local dirty = true

local function resize()
	scale = math.max(0.7, ScrH() / 1080)
	pad, margin = math.Round(16 * scale), math.Round(36 * scale)
	height, stroke = 2 * math.Round(24 * scale), math.Round(4 * scale)
	surface.CreateFont(font, {font = "Bahnschrift", size = math.Round(20 * scale), weight = 500, extended = true})
	surface.CreateFont(clockFont, {font = "Bahnschrift", size = math.Round(21 * scale), weight = 700, extended = true})
	dirty = true
end

resize()
hook.Add("OnScreenSizeChanged", id, resize)
hook.Add("HG_LanguageChanged", id, function() dirty = true end)

-- Reserve room for both translated phrases, even when a long nickname is supplied.
local function fitName(name)
	name = utf8.force(name):gsub("%c", " ")
	surface.SetFont(clockFont)
	local available = ScrW() - 2 * margin - 5 * pad - 3 * stroke - surface.GetTextSize(hg.L("milrp.casualty_time_left", 1088, 58))
	surface.SetFont(font)
	available = math.min(220 * scale, available - surface.GetTextSize(hg.L("milrp.casualty_medic_approaching", "", 65535)))
	if surface.GetTextSize(name) <= available then return name end

	local lo, hi = 0, utf8.len(name)
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if surface.GetTextSize(utf8.sub(name, 1, mid) .. "…") <= available then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return utf8.sub(name, 1, lo) .. "…"
end

local function updateText(isDead, name, metres, moving, seconds)
	if dirty or isDead ~= lastDead or name ~= lastName or metres ~= lastMetres or moving ~= lastApproach then
		if isDead then
			label = hg.L("milrp.casualty_dead")
		elseif name and metres then
			if dirty or name ~= lastName then shortName = fitName(name) end
			local key = moving and "milrp.casualty_medic_approaching" or "milrp.casualty_medic"
			label = hg.L(key, shortName, metres)
		else
			label = hg.L("milrp.casualty_no_medic")
		end
		surface.SetFont(font)
		labelW, labelH = surface.GetTextSize(label)
		lastName, lastMetres, lastApproach = name, metres, moving
	end

	if dirty or isDead ~= lastDead or seconds ~= lastSeconds then
		clock, clockW = nil, 0
		if seconds then
			local key = isDead and "milrp.casualty_respawn" or "milrp.casualty_time_left"
			clock = hg.L(key, math.floor(seconds / 60), seconds % 60)
			surface.SetFont(clockFont)
			clockW, clockH = surface.GetTextSize(clock)
		end
		lastSeconds = seconds
	end
	lastDead, dirty = isDead, false
end

local function ease(elapsed, duration)
	local t = math.min(elapsed / duration, 1)
	return t * (2 - t)
end

local from, target, started, shown
local function smoothMetres(now, name, metres)
	if not metres or name ~= lastName or not shown then
		from, target, started = metres, metres, now
	elseif metres ~= target then
		from, target, started = shown, metres, now
	end
	shown = metres and Lerp(ease(now - started, 0.22), from, target)
	return shown and math.Round(shown)
end

local function preview(t)
	if t < 2 then return true, false, nil, nil, false, 36 - t end
	if t < 16 then return true, false, "Çağrı", 45 - math.floor((t - 2) * 3), true, 36 - t end
	if t < 18 then return true, false, "Çağrı", 3, false, 36 - t end
	if t < 26 then return true, true, nil, nil, false, 26 - t end
	return false
end

local demoStart, visible, fadeStart, fadeFrom, opacity = nil, false, 0, 0, 0
hook.Add("HUDPaint", id, function()
	local testing = demo:GetBool()
	if not (testing or down or dead or visible or opacity > 0) then
		demoStart = nil
		return
	end

	local now = RealTime()
	local active, isDead, name, metres, moving, remaining
	if testing then
		demoStart = demoStart or now
		active, isDead, name, metres, moving, remaining = preview((now - demoStart) % 27)
	else
		demoStart = nil
		active, isDead = dead or down, dead
		if dead then
			remaining = respawnAt and respawnAt - CurTime()
		elseif down then
			name, metres, moving = medic, distance, approaching
			remaining = expires and expires - CurTime()
		end
	end

	if active ~= visible then
		visible, fadeFrom, fadeStart = active, opacity, now
		shown = nil
	end
	opacity = Lerp(ease(now - fadeStart, 0.18), fadeFrom, visible and 1 or 0)
	if opacity <= 0 then return end

	-- Hold the last complete line through the exit animation.
	if visible then
		local seconds = remaining and math.max(0, math.ceil(remaining))
		updateText(isDead, name, smoothMetres(now, name, metres), moving, seconds)
	end

	local alpha = math.Round(255 * opacity)
	local right = ScrW() - margin
	local y = ScrH() - margin - height + math.Round((1 - opacity) * pad)
	local center = y + height / 2
	local width = pad * 3 + stroke * 3 + labelW + (clock and clockW + pad * 2 or 0)
	local x = right - width
	background.a = math.Round(218 * opacity)
	draw.RoundedBox(math.Round(4 * scale), x, y, width, height, background)

	-- A quiet dash for death, a medical cross that turns ice blue on approach.
	x = x + pad
	if lastApproach then
		surface.SetDrawColor(143, 211, 255, alpha)
	else
		surface.SetDrawColor(190, 199, 207, alpha)
	end
	local top = center - math.floor(stroke / 2)
	surface.DrawRect(x, top, 3 * stroke, stroke)
	if not lastDead then surface.DrawRect(x + stroke, top - stroke, stroke, 3 * stroke) end
	surface.SetFont(font)
	surface.SetTextColor(244, 247, 250, alpha)
	surface.SetTextPos(x + 3 * stroke + pad, center - math.floor(labelH / 2))
	surface.DrawText(label)

	if not clock then return end
	local clockX = right - pad - clockW
	surface.SetDrawColor(190, 199, 207, math.Round(90 * opacity))
	surface.DrawRect(clockX - pad, center - math.floor(labelH / 2), math.max(1, math.floor(scale)), labelH)
	surface.SetFont(clockFont)
	if not lastDead and lastSeconds <= 30 then
		surface.SetTextColor(255, 119, 119, alpha)
	else
		surface.SetTextColor(143, 211, 255, alpha)
	end
	surface.SetTextPos(clockX, center - math.floor(clockH / 2))
	surface.DrawText(clock)
end)
