-- Military RP personnel roster. Snapshots are read-only. Only the preview owns its records.
local id = "HG_MRP_CharacterView"
local demo = CreateClientConVar("hg_mrp_character_view_demo", "0", false, false, "Preview the character screen", 0, 1)
local screen
local rebuild, update, back, submit

local function api()
	return hg and hg.MRP and hg.MRP.Characters
end

local function persistent()
	return zb and zb.IsPersistent and zb.IsPersistent()
end

local function phrase(key, ...)
	return (hg and hg.L and hg.L(key, ...)) or key
end

local function label(key, ...)
	return phrase("milrp.char_view_" .. key, ...)
end

local function registryName(registry, a, b)
	local def = registry and registry.Get and registry.Get(a, b)
	return def and def.nameKey and phrase(def.nameKey) or b or a or "—"
end

local function details(char)
	local mrp = hg and hg.MRP
	if not mrp then return char.rank, char.branch, char.unit or "—" end
	local branches = mrp.Branches
	local ladder = branches and branches.GetLadderId and branches.GetLadderId(char.faction, char.branch)
	local rank = registryName(mrp.Ranks, ladder, char.rank)
	local branch = registryName(branches, char.faction, char.branch)
	local unit = char.unit and registryName(mrp.Units, char.faction, char.unit) or label("unassigned")
	return rank, branch, unit
end

-- Local preview never calls a request function, even when toggled during a timer.
local function preview()
	local now = os.time()
	local state = {
		loaded = true, ready = true, slots = 3, freeSlots = 1, nameMin = 5, nameMax = 32,
		characters = {
			{id = 1, slot = 1, name = "Çağrı Öztürk", faction = "tsk", branch = "kara", rank = "cavus",
				unit = "kara_1_boluk", status = "active", lastSeenAt = now - 3600},
			{id = 2, slot = 2, name = "İpek Şahin", faction = "tsk", branch = "hava", rank = "tegmen",
				unit = "hava_1_filo", status = "active", lastSeenAt = now - 92000},
		},
		options = {},
	}
	for i, branch in ipairs({"kara", "hava", "jandarma", "ozel_kuvvetler"}) do
		state.options[i] = {faction = "tsk", branch = branch, allowed = i ~= 4, whitelistOnly = i == 4,
			reasonKey = i == 4 and "milrp.char_err_whitelist" or nil}
	end
	return state
end

local function simulate(ui, op, data)
	local state = ui.state
	state.pending = {op = op}
	rebuild(ui)
	timer.Simple(0.7, function()
		if screen ~= ui or not demo:GetBool() then return end
		state.pending = nil
		if op == "select" then
			ui:Depart()
			return
		end
		if op == "create" and not ui.rejected then
			ui.rejected = true
			ui.message, ui.error = "milrp.char_err_name_taken", true
		else
			if op == "create" then
				local slot = 1
				while ui.slots[slot] do slot = slot + 1 end
				ui.nextId = (ui.nextId or 2) + 1
				local char = {id = ui.nextId, slot = slot, name = data.name, branch = data.branch,
					faction = data.faction, rank = "er", status = "active", lastSeenAt = os.time()}
				table.insert(state.characters, char)
				ui.slot, ui.name, ui.message = slot, "", "milrp.char_ok_created"
			else
				for i, char in ipairs(state.characters) do
					if char.id == data then table.remove(state.characters, i) break end
				end
				ui.message = "milrp.char_ok_deleted"
			end
			state.freeSlots = state.slots - #state.characters
			ui.page = "select"
		end
		rebuild(ui)
	end)
end

local ink, muted, blue = Color(242, 245, 248), Color(182, 190, 201), Color(143, 211, 255)
local danger, dark = Color(255, 132, 132), Color(14, 18, 23)
local shade, card, selected = Color(8, 11, 15, 218), Color(30, 35, 41, 237), Color(38, 53, 66, 245)
local line, dim, highlight = Color(115, 128, 141, 120), Color(142, 151, 161), Color(255, 255, 255, 0)
local title, nameFont, body, small = "MRP_RosterTitle", "MRP_RosterName", "MRP_RosterBody", "MRP_RosterSmall"
local scale, radius
local function px(n)
	return math.Round(n * scale)
end

local function resize()
	scale = math.min(ScrH() / 1080, ScrW() / 1580)
	radius = px(5)
	for font, size in pairs({[title] = 54, [nameFont] = 30, [body] = 24, [small] = 21}) do
		surface.CreateFont(font, {font = "Bahnschrift", size = px(size), extended = true,
			weight = (font == title or font == nameFont) and 700 or 500})
	end
	if IsValid(screen) then
		screen:SetSize(ScrW(), ScrH())
		rebuild(screen)
	end
end

local function fit(text, font, width)
	surface.SetFont(font)
	if surface.GetTextSize(text) <= px(width) then return text end
	local length = utf8.len(text)
	repeat
		length = length - 1
		local clipped = utf8.sub(text, 1, length) .. "…"
		if surface.GetTextSize(clipped) <= px(width) then return clipped end
	until length <= 1
	return "…"
end

local function write(text, font, x, y, color, align)
	draw.SimpleText(text, font, px(x), px(y), color, align or TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

local function ease(start, duration)
	local t = math.min(1, (RealTime() - start) / duration)
	return t * (2 - t)
end

local function place(panel, x, y, w, h)
	panel:SetPos(px(x), px(y))
	panel:SetSize(px(w), px(h))
end

local function button(ui, x, y, w, h, click)
	local btn = vgui.Create("DButton", ui.content)
	place(btn, x, y, w, h)
	btn:SetText("")
	btn:SetKeyboardInputEnabled(false)
	btn:SetEnabled(not ui.busy)
	btn.DoClick = function(self)
		if not ui.busy and self:IsEnabled() then click() end
	end
	btn.Paint = function(self, width, height)
		local hover = self:IsEnabled() and self:IsHovered()
		if not self.start or self.hover ~= hover then
			self.hover, self.start, self.from = hover, RealTime(), self.amount or 0
		end
		self.amount = Lerp(ease(self.start, 0.16), self.from, hover and 1 or 0)
		local bg, fg = card, ink
		if self.primary and self:IsEnabled() then
			bg, fg = self.destructive and danger or blue, dark
		elseif self.chosen then
			bg = selected
		elseif not self:IsEnabled() then
			fg = dim
		elseif self.destructive then
			fg = danger
		end
		draw.RoundedBox(radius, 0, 0, width, height, bg)
		if self.amount > 0 then
			highlight.a = math.Round(self.amount * (self:IsDown() and 42 or 19))
			draw.RoundedBox(radius, 0, 0, width, height, highlight)
		end
		if self.render then
			self:render(fg)
		else
			draw.SimpleText(self.caption, body, width / 2, height / 2, fg, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end
	return btn
end

-- The same radio mark travels between roster rows and between branch choices.
local function choose(ui, index)
	local row = ui.rows[index]
	if not row or not row:IsEnabled() then return end
	ui.message, ui.error = nil, false
	if ui.page == "create" then
		ui.branch = row.option
	else
		ui.slot = index
	end
	ui.content:RequestFocus()
	update(ui)
end

local function rosterRow(ui, slot, y, height)
	local char = ui.slots[slot]
	local row = button(ui, 0, y, 1400, height, function()
		choose(ui, slot)
		if not char then submit(ui) end
	end)
	local number = string.format("%02d", slot)
	local mid = height / 2
	if not char then
		local create = label("new")
		row:SetEnabled(not ui.busy and ui.state.freeSlots > 0)
		row.render = function(_, fg)
			write(number, body, 34, mid, muted)
			write(create, body, 112, mid, fg)
			surface.SetDrawColor(fg)
			surface.DrawRect(px(1284), px(mid - 1), px(22), px(2))
			surface.DrawRect(px(1294), px(mid - 11), px(2), px(22))
		end
	else
		local rank, branch, unit = details(char)
		local name = fit(char.name, nameFont, 425)
		rank, branch, unit = fit(rank, small, 425), fit(branch, body, 405), fit(unit, small, 405)
		local date = char.lastSeenAt > 0 and os.date("%d.%m.%Y", char.lastSeenAt) or "—"
		local time = char.lastSeenAt > 0 and os.date("%H:%M", char.lastSeenAt) or ""
		local current = ui.state.activeId == char.id
		local status = current and label("current") or phrase("milrp.char_status_" .. char.status)
		row.render = function(self, fg)
			write(number, body, 34, mid, self.chosen and blue or muted)
			write(name, nameFont, 112, mid - 14, fg)
			write(rank, small, 112, mid + 16, muted)
			write(branch, body, 560, mid - 14, fg)
			write(unit, small, 560, mid + 16, muted)
			write(date, body, 994, mid - 14, fg)
			write(time, small, 994, mid + 16, muted)
			write(status, small, 1308, mid, current and blue or muted, TEXT_ALIGN_RIGHT)
		end
	end
	return row
end

local descriptions = {kara = "kara", hava = "hava", jandarma = "jandarma", ozel_kuvvetler = "ozel"}
local function branchRow(ui, option, i, y)
	local row = button(ui, 0, y, 1400, 78, function() choose(ui, i) end)
	row.option = option
	row:SetEnabled(option.allowed and not ui.busy)
	local mrp = hg and hg.MRP
	local branch = registryName(mrp and mrp.Branches, option.faction, option.branch)
	local key = option.faction == "tsk" and descriptions[option.branch]
	local description = key and label(key) or registryName(mrp and mrp.Factions, option.faction)
	local locked = not option.allowed and label(option.whitelistOnly and "locked" or "closed")
	row.reason = locked and option.reasonKey and phrase(option.reasonKey)
	branch = fit(branch, body, 420)
	description = fit(description, small, locked and 620 or 820)
	row.render = function(self, fg)
		write(branch, body, 34, 39, self.chosen and blue or fg)
		write(description, small, 480, 39, muted)
		if locked then write(locked, small, 1334, 39, muted, TEXT_ALIGN_RIGHT) end
	end
	return row
end

local function validate(ui)
	-- Pure shared helper used by the server too. Uniqueness beyond this roster is server-only.
	local characters = api()
	local rules = characters and characters.Rules
	if not (rules and rules.CheckName and rules.Fold) then return nil, "milrp.char_err_not_loaded" end
	local state = ui.state
	local ok, name, folded = rules.CheckName(ui.name, state.nameMin, state.nameMax)
	if not ok then return nil, name end
	if ui.branch then
		for _, char in ipairs(state.characters) do
			if char.faction == ui.branch.faction and rules.Fold(char.name) == folded then
				return nil, "milrp.char_err_name_taken"
			end
		end
	end
	return name
end

local function remaining(state)
	return state.active and math.max(0, math.ceil((state.switchReadyAt or 0) - CurTime())) or 0
end

-- Update cached copy and action availability without disturbing the caret or rebuilding rows.
update = function(ui)
	local state, page, action = ui.state, ui.page, ui.action
	local char = ui.slots[ui.slot]
	local enabled, hint, warning = true, nil, false
	local target
	ui.seconds = remaining(state)
	for i, row in ipairs(ui.rows) do
		row.chosen = (page == "select" and i == ui.slot) or (page == "create" and row.option == ui.branch)
		if row.chosen then target = row:GetY() + row:GetTall() / 2 end
	end
	if target ~= ui.target then
		ui.from, ui.target, ui.started = ui.marker or target, target, RealTime()
	end

	if not state.loaded or ui.syncUntil then
		enabled = ui.timedOut or (state.slots > 0 and not state.ready and not ui.syncUntil)
		hint = enabled and phrase(ui.timedOut and "milrp.char_err_timeout" or "milrp.char_err_db") or phrase("milrp.char_list_loading")
		warning = enabled
		action.caption = label("retry")
	elseif page == "create" then
		local name, reason = validate(ui)
		ui.validName = name
		ui.fieldError = ui.name ~= "" and reason ~= nil
		ui.help = ui.fieldError and phrase(reason) or label("rules", state.nameMin, state.nameMax)
		enabled = name and ui.branch and state.freeSlots > 0
		if not ui.branch then
			local first = state.options[1]
			hint = phrase(first and first.reasonKey or "milrp.char_err_registry")
		elseif state.freeSlots == 0 then
			hint = phrase("milrp.char_err_slots_full")
		else
			hint = label("start_rank")
		end
		action.caption = label("create")
	elseif page == "delete" then
		enabled = ui.confirm == char.name and char.id == ui.deleteId
		hint, warning = label("permanent"), true
		action.caption = label("delete")
	else
		ui.remove:SetVisible(char ~= nil)
		if char then
			local current = char.id == state.activeId
			action.caption = label(current and "resume" or "select")
			if char.status ~= "active" then
				enabled, hint = false, phrase("milrp.char_err_not_active")
			elseif not current and ui.seconds > 0 then
				enabled, hint = false, label("cooldown", ui.seconds)
			end
		else
			enabled = state.freeSlots > 0
			action.caption = label("new")
			if not enabled then hint = phrase("milrp.char_err_slots_full") end
		end
	end
	if ui.message and not (page == "select" and not enabled) then hint, warning = phrase(ui.message), ui.error end
	if state.pending then
		hint, warning = nil, false
		action.caption = label("pending")
	end
	ui.hint = hint and fit(hint, small, 1390)
	ui.hintColor = warning and danger or ui.message and blue or muted
	action:SetEnabled(not ui.busy and enabled and true or false)
end

local function changePage(ui, page)
	ui.page, ui.message, ui.error, ui.confirm = page, nil, false, ""
	ui.transition = RealTime()
	rebuild(ui)
end

back = function(ui)
	if ui.busy then return end
	if ui.page ~= "select" then
		changePage(ui, "select")
	elseif ui.state.active or ui.preview then
		ui:Depart()
	end
end

local function confirmDelete(ui)
	local char = ui.slots[ui.slot]
	if ui.busy or ui.page ~= "select" or not char then return end
	ui.deleteId = char.id
	changePage(ui, "delete")
end

submit = function(ui)
	if ui.busy or not ui.action:IsEnabled() or ui.preview ~= demo:GetBool() then return end
	local c, state = api(), ui.state
	if not ui.preview and not persistent() then return end
	if not state.loaded then
		ui.syncUntil, ui.timedOut = RealTime() + 10, false
		rebuild(ui)
		if c and c.RequestSync then c.RequestSync() end
		return
	end
	local op, data, request = ui.page
	local char = ui.slots[ui.slot]
	if op == "create" then
		if not ui.validName or not ui.branch then return end
		data = {name = ui.validName, faction = ui.branch.faction, branch = ui.branch.branch}
		request = c and c.RequestCreate
	elseif op == "delete" then
		if not char or char.id ~= ui.deleteId or char.name ~= ui.confirm then return end
		data, request = char.id, c and c.RequestDelete
	elseif not char then
		changePage(ui, "create")
		return
	elseif char.id == state.activeId then
		ui:Depart()
		return
	else
		if char.status ~= "active" or remaining(state) > 0 then return end
		data, request = char.id, c and c.RequestSelect
	end
	ui.message, ui.error = nil, false
	if ui.preview then simulate(ui, op, data) return end
	if not request or not request(data) then
		ui.message, ui.error = "milrp.char_err_busy", true
		update(ui)
	end
end

local function navigate(ui, key)
	if ui.busy then return end
	if key == KEY_ENTER or key == KEY_PAD_ENTER or key == KEY_SPACE then
		submit(ui)
	elseif key == KEY_DELETE then
		confirmDelete(ui)
	elseif key == KEY_TAB and ui.entry then
		ui.entry:RequestFocus()
	elseif key == KEY_UP or key == KEY_DOWN or key == KEY_TAB then
		local step = (key == KEY_UP or (key == KEY_TAB and (input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)))) and -1 or 1
		local count, index = #ui.rows, 0
		for i, row in ipairs(ui.rows) do
			if row.chosen then index = i break end
		end
		for _ = 1, count do
			index = (index - 1 + step) % count + 1
			if ui.rows[index]:IsEnabled() then choose(ui, index) break end
		end
	end
end

local function field(ui, y, deleting)
	local entry = vgui.Create("DTextEntry", ui.content)
	ui.entry = entry
	place(entry, 0, y, 1400, 68)
	entry:SetFont(nameFont)
	entry:SetText(deleting and ui.confirm or ui.name)
	entry:SetEditable(not ui.busy)
	entry:SetDrawLanguageID(false)
	entry:SetTextInset(px(24), 0)
	entry.Paint = function(self, w, h)
		draw.RoundedBox(radius, 0, 0, w, h, card)
		if self:HasFocus() or ui.fieldError then
			surface.SetDrawColor(ui.fieldError and danger or blue)
			surface.DrawOutlinedRect(0, 0, w, h, px(2))
		end
		self:DrawTextEntryText(ink, selected, blue)
	end
	entry.OnChange = function(self)
		if deleting then ui.confirm = self:GetValue() else ui.name = self:GetValue() end
		ui.message, ui.error = nil, false
		update(ui)
	end
	local typed = entry.OnKeyCodeTyped
	entry.OnKeyCodeTyped = function(self, key)
		if key == KEY_ENTER or key == KEY_PAD_ENTER then
			submit(ui)
		elseif key == KEY_TAB then
			ui.content:RequestFocus()
		elseif not deleting and (key == KEY_UP or key == KEY_DOWN) then
			navigate(ui, key)
		elseif typed then
			return typed(self, key)
		end
	end
end

local function branchChoices(ui)
	local options = ui.state.options
	local previous, choice = ui.branch
	for _, option in ipairs(options) do
		if option.allowed then
			choice = choice or option
			if previous and previous.faction == option.faction and previous.branch == option.branch then
				choice = option
			end
		end
	end
	ui.branch = choice
	for i, option in ipairs(options) do
		ui.rows[i] = branchRow(ui, option, i, 302 + (i - 1) * 88)
	end
end

local function paintMarker(self)
	if not self.target then return end
	self.marker = Lerp(ease(self.started, 0.18), self.from, self.target)
	local x, y = px(1360), math.Round(self.marker)
	surface.SetDrawColor(blue)
	surface.DrawOutlinedRect(x - px(11), y - px(11), px(22), px(22), px(2))
	surface.DrawRect(x - px(5), y - px(5), px(10), px(10))
end

rebuild = function(ui)
	local state = ui.state
	local focused = ui.entry and ui.entry:HasFocus()
	local caret = focused and ui.entry:GetCaretPos()
	local oldPage = ui.builtPage
	if IsValid(ui.content) then ui.content:Remove() end
	local panel = vgui.Create("EditablePanel", ui)
	ui.content, ui.rows, ui.entry, ui.slots = panel, {}, nil, {}
	ui.busy, ui.fieldError = state.pending ~= nil or ui.syncUntil ~= nil, false
	ui.marker, ui.target = nil, nil
	local count = state.slots
	for _, char in ipairs(state.characters) do
		ui.slots[char.slot] = char
		count = math.max(count, char.slot)
		if ui.createdId == char.id then ui.slot, ui.createdId = char.slot, nil end
	end
	ui.slot = math.Clamp(ui.slot, 1, math.max(count, 1))
	local char = ui.slots[ui.slot]
	local loaded = state.loaded and not ui.syncUntil
	if not loaded or (ui.page == "delete" and (not char or char.id ~= ui.deleteId)) then ui.page = "select" end
	local page = ui.page
	ui.builtPage = page
	local height = count > 6 and 80 or count > 4 and 98 or 120
	local footer = 136
	local heading = label(page == "select" and "roster" or page == "create" and "new" or "delete")
	local subtitle, headers, targetFont
	if loaded and page == "select" then
		footer = 134 + count * (height + 10)
		headers = {label("slot"), label("identity"), label("assignment"), label("seen")}
		for slot = 1, count do
			ui.rows[slot] = rosterRow(ui, slot, 134 + (slot - 1) * (height + 10), height)
		end
	elseif page == "create" then
		footer = 302 + #state.options * 88
		subtitle, headers = label("name"), label("branch")
		field(ui, 135, false)
		branchChoices(ui)
	elseif page == "delete" then
		footer = 357
		subtitle = label("confirm")
		surface.SetFont(title)
		targetFont = surface.GetTextSize(char.name) <= px(1380) and title or nameFont
		field(ui, 260, true)
	end
	ui.top = math.Round((ScrH() - px(footer + 152)) / 2)
	place(panel, 0, 0, 1400, footer + 152)
	panel:SetPos(math.Round((ScrW() - px(1400)) / 2), ui.top)
	if page ~= "select" or state.active or ui.preview then
		local cancel = button(ui, 1190, 4, 210, 54, function() back(ui) end)
		cancel.caption = label(page == "select" and "close" or "back")
	end
	if loaded and page == "select" then
		ui.remove = button(ui, 0, footer + 76, 272, 68, function() confirmDelete(ui) end)
		ui.remove.caption, ui.remove.destructive = label("remove"), true
	end
	ui.action = button(ui, 1050, footer + 76, 350, 68, function() submit(ui) end)
	ui.action.primary, ui.action.destructive = true, page == "delete"
	local keys = loaded and label(page == "select" and "keys" or page == "create" and "edit_keys" or "confirm_keys")
	local demoText = ui.preview and label("demo")
	panel.Paint = function(_, w)
		write(heading, title, 0, 30, ink)
		if demoText then write(demoText, small, 1156, 31, blue, TEXT_ALIGN_RIGHT) end
		surface.SetDrawColor(line)
		surface.DrawRect(0, px(78), w, 1)
		if loaded and page == "select" then
			write(headers[1], small, 34, 107, muted)
			write(headers[2], small, 112, 107, muted)
			write(headers[3], small, 560, 107, muted)
			write(headers[4], small, 994, 107, muted)
		elseif page == "create" then
			write(subtitle, body, 0, 110, ink)
			write(ui.help, small, 0, 228, ui.fieldError and danger or muted)
			write(headers, body, 0, 276, ink)
		elseif page == "delete" then
			write(char.name, targetFont, 0, 146, ink)
			write(subtitle, body, 0, 225, muted)
		end
		local hint = ui.hint
		if page == "create" and not ui.busy and not ui.message then
			for i = 1, #ui.rows do
				local row = ui.rows[i]
				if row.reason and row:IsHovered() then hint = row.reason break end
			end
		end
		if hint then write(hint, small, 0, footer + 32, ui.hintColor) end
		if keys then
			if page == "select" and char then
				write(keys, small, 656, footer + 110, muted, TEXT_ALIGN_CENTER)
			else
				write(keys, small, 0, footer + 110, muted)
			end
		end
	end
	panel.PaintOver = function() paintMarker(ui) end
	panel.OnKeyCodePressed = function(_, key)
		navigate(ui, key)
		return true
	end
	update(ui)
	if ui.entry and not ui.busy and (focused or oldPage ~= page or ui.error) then
		ui.entry:RequestFocus()
		ui.entry:SetCaretPos(caret or utf8.len(ui.entry:GetValue()))
	else
		panel:RequestFocus()
	end
end

local function think(ui)
	local now = RealTime()
	if ui.closing then
		local t = ease(ui.closing, 0.2)
		ui:SetAlpha(math.Round(255 * (1 - t)))
		if t >= 1 then ui:Remove() end
		return
	end
	if ui.transition then
		local t = ease(ui.transition, 0.18)
		ui.content:SetY(ui.top + px(18 * (1 - t)))
		ui.content:SetAlpha(math.Round(255 * t))
		if t >= 1 then ui.transition = nil end
	end
	if ui.syncUntil and now >= ui.syncUntil then
		ui.syncUntil, ui.timedOut = nil, true
		rebuild(ui)
	elseif remaining(ui.state) ~= ui.seconds then
		update(ui)
	end
end

local function depart(ui)
	if ui.closing then return end
	ui.busy, ui.closing = true, RealTime()
	ui:SetMouseInputEnabled(false)
	ui:SetKeyboardInputEnabled(false)
end

local function open(state, testing)
	if IsValid(screen) then return end
	local ui = vgui.Create("EditablePanel")
	screen = ui
	ui.preview, ui.state, ui.page = testing, state, "select"
	ui.slot = state.active and state.active.slot or state.characters[1] and state.characters[1].slot or 1
	ui.name, ui.confirm, ui.transition = "", "", RealTime()
	if not state.loaded and (state.slots == 0 or state.ready) then ui.syncUntil = RealTime() + 10 end
	ui:SetSize(ScrW(), ScrH())
	ui:MakePopup()
	ui.Paint = function(_, w, h)
		surface.SetDrawColor(shade)
		surface.DrawRect(0, 0, w, h)
	end
	ui.Think, ui.Depart = think, depart
	ui.OnKeyCodePressed = function(_, key)
		if not (ui.entry and ui.entry:HasFocus()) then navigate(ui, key) end
	end
	rebuild(ui)
end

local function receive(state)
	if demo:GetBool() or not persistent() then return end
	local ui = screen
	if not IsValid(ui) then
		if not state.active then open(state, false) end
		return
	end
	if ui.preview or ui.closing then return end
	local old = ui.state
	ui.state, ui.timedOut = state, false
	if state.active and state.activeId ~= old.activeId then
		ui:Depart()
		return
	end
	if state.loaded or not state.ready then
		ui.syncUntil = nil
	else
		ui.syncUntil = ui.syncUntil or RealTime() + 10
	end

	-- PushState can arrive before the operation result. A pending request still owns the form.
	local result = state.lastResult
	if old.pending and not state.pending and result then
		ui.message, ui.error = result.reasonKey, not result.ok
		if result.ok then
			if result.op == "select" and state.active then ui:Depart() return end
			if result.op == "create" then ui.createdId, ui.name = result.charId, "" end
			ui.page, ui.confirm, ui.transition = "select", "", RealTime()
		end
	end
	rebuild(ui)
end

resize()
hook.Add("OnScreenSizeChanged", id, resize)
hook.Add("HG_LanguageChanged", id, function()
	if IsValid(screen) then rebuild(screen) end
end)
hook.Add("HG_MRP_CharacterViewStateChanged", id, receive)

-- Use Z-City's pause interception so Escape doesn't also open the pause menu.
hook.Add("OnShowZCityPause", id, function()
	if not IsValid(screen) then return end
	if screen.page == "select" and not screen.preview and not screen.state.active then return end
	back(screen)
	return false
end)

local function show(force)
	local testing = demo:GetBool()
	if IsValid(screen) then
		if screen.preview == testing and (testing or persistent()) then return end
		screen:Remove()
		screen = nil
	end
	if testing then
		open(preview(), true)
	elseif persistent() then
		local c = api()
		if not (c and c.GetViewState) then return end
		local state = c.GetViewState()
		if force or not state.active then open(state, false) end
	end
end

concommand.Add("mrp_characters", function() show(true) end)
-- The replicated mode may arrive after the character snapshot. Sample only the mode flags.
local mode, testing
timer.Create(id, 0.25, 0, function()
	local active = persistent() or false
	if active == mode and testing == demo:GetBool() then return end
	mode, testing = active, demo:GetBool()
	show(false)
end)
