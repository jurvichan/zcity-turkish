-- One menu theme per game mode. Colours and patterns are explained in homigrad/libraries/cl_menu_theme.lua.
-- To theme a new mode, add its MODE.name here and its slogan as "mode-themes.<name>" in lang/en and lang/tr.
--
-- teams: row colour and name of each team, only used on the results screen.
-- crowd: row colour of everyone who is not a traitor on the Homicide results screen.

local function Theme(accent, background, pattern, extra)
	extra = extra or {}
	extra.accent, extra.background, extra.pattern = accent, background, pattern

	return hg.NewMenuTheme(extra)
end

local function Teams(color0, key0, color1, key1)
	return {[0] = {color = color0, key = key0}, [1] = {color = color1, key = key1}}
end

zb.ModeThemes = {
	hmcd_standard = Theme(Color(225, 25, 30), Color(24, 10, 12), "drips", {
		title = Color(235, 225, 215),
		crowd = Color(10, 10, 160),
	}),
	hmcd_soe = Theme(Color(255, 205, 0), Color(24, 22, 10), "tape", {crowd = Color(95, 78, 10)}),
	hmcd_wildwest = Theme(Color(216, 160, 90), Color(38, 26, 15), "planks", {crowd = Color(98, 74, 44)}),
	hmcd_gunfreezone = Theme(Color(120, 205, 255), Color(12, 24, 34), "corners", {crowd = Color(25, 85, 125)}),
	hmcd_suicidelunatic = Theme(Color(255, 120, 40), Color(32, 18, 8), "embers", {crowd = Color(30, 70, 110)}),
	hmcd_supermario = Theme(Color(255, 215, 50), Color(16, 34, 84), "blocks", {
		row = Color(25, 110, 45),
		crowd = Color(25, 110, 45),
	}),

	tdm = Theme(Color(110, 165, 225), Color(14, 20, 30), "corners", {
		teams = Teams(Color(107, 16, 16), "modes-a.terrorists", Color(16, 61, 119), "modes-a.counters"),
	}),
	cstrike = Theme(Color(235, 175, 60), Color(20, 24, 26), "grid", {
		teams = Teams(Color(102, 72, 8), "modes-a.terrorists", Color(8, 66, 97), "modes-a.counters"),
	}),
	riot = Theme(Color(70, 125, 255), Color(12, 14, 28), "siren", {
		accent2 = Color(255, 45, 45),
		teams = Teams(Color(115, 37, 8), "mode-themes.team_rioters", Color(20, 49, 123), "mode-themes.team_police"),
	}),
	gwars = Theme(Color(185, 90, 255), Color(22, 12, 32), "drips", {
		teams = Teams(Color(111, 10, 10), "mode-themes.team_bloodz", Color(12, 82, 20), "mode-themes.team_groove"),
	}),
	hl2dm = Theme(Color(60, 215, 225), Color(8, 24, 28), "scan", {
		teams = Teams(Color(123, 59, 7), "mode-themes.team_resistance", Color(7, 80, 89), "mode-themes.team_combine"),
	}),
	criresp = Theme(Color(235, 35, 40), Color(18, 10, 14), "siren", {accent2 = Color(50, 100, 255)}),
	fidye = Theme(Color(214, 178, 92), Color(20, 17, 12), "grid", {
		teams = {
			[0] = {color = Color(104, 22, 16), key = "mode-themes.team_kidnappers"},
			[1] = {color = Color(20, 52, 104), key = "gm-core.role_swat"},
			[2] = {color = Color(98, 78, 30), key = "gm-core.role_vip"},
		},
	}),

	dm = Theme(Color(255, 70, 90), Color(32, 10, 18), "embers"),
	superfighters = Theme(Color(255, 225, 60), Color(18, 16, 48), "blocks", {row = Color(62, 48, 140)}),
	scugarena = Theme(Color(130, 215, 200), Color(10, 22, 26), "rain"),
	funye = Theme(Color(240, 175, 70), Color(36, 24, 12), "embers"),
	event = Theme(Color(205, 125, 255), Color(24, 14, 38), "confetti"),

	coop = Theme(Color(255, 150, 25), Color(28, 20, 10), "corners"),
	defense = Theme(Color(145, 195, 75), Color(16, 24, 12), "grid"),
	pathowogen = Theme(Color(255, 115, 195), Color(34, 12, 28), "rain"),
}

-- Every Homicide type shares one mode name. "fear" pretends to be a normal Homicide round, so its menus must not give it away.
function zb.GetThemeName()
	local name = zb.CROUND

	if name == "hmcd" or name == "fear" then
		return "hmcd_" .. (zb.modes.hmcd.Type or "standard")
	end

	return name
end

-- Call it after the mode or the Homicide type changes.
function zb.UpdateMenuTheme()
	hg.SetMenuTheme(zb.ModeThemes[zb.GetThemeName()])
end

-- Name of the active mode, nil before the first round.
function zb.GetModeTitle()
	local name = zb.CROUND
	local mode = name and zb.modes[name]
	if not mode then return end

	if name == "hmcd" or name == "fear" then
		local hmcd = zb.modes.hmcd

		return hg.L("modes-a.hm_title", hg.L(hmcd.TypeNames[hmcd.Type] or "modes-a.standard"))
	end

	if name == "event" then
		return GetGlobalString("ZB_EventName", hg.L("ui-modes.event_title"))
	end

	local key = "gm-core.mode_" .. name
	local title = hg.L(key)

	return title ~= key and title or mode.PrintName or name
end

-- Slogan of the active mode, or an empty string.
function zb.GetModeSlogan()
	local name = zb.GetThemeName()

	return zb.ModeThemes[name] and hg.L("mode-themes." .. name) or ""
end
