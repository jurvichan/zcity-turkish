-- The tape of every mode, see cl_board.lua. The keys are the theme names from cl_mode_themes.lua.
local boards = zb.Boards

-- How the recorded view looks. color: 0 is black and white
local function Grade(color, contrast)
	return {
		["$pp_colour_addr"] = 0,
		["$pp_colour_addg"] = 0,
		["$pp_colour_addb"] = 0,
		["$pp_colour_brightness"] = -0.03,
		["$pp_colour_contrast"] = contrast,
		["$pp_colour_colour"] = color,
		["$pp_colour_mulr"] = 0,
		["$pp_colour_mulg"] = 0,
		["$pp_colour_mulb"] = 0,
	}
end

local blood, rust, ice = Color(206, 26, 20), Color(212, 104, 34), Color(122, 158, 196)

boards.default = {layout = "list", side = "left", grade = Grade(0.15, 0.7)}

-- Homicide
boards.hmcd_standard = {layout = "list", side = "left", picture = "victim", author = "maestro", color = blood}
boards.hmcd_soe = {layout = "list", side = "left", picture = "night", color = Color(214, 150, 40)}
boards.hmcd_suicidelunatic = {layout = "list", side = "left", picture = "fire", color = rust, damage = 1.6}
boards.hmcd_wildwest = {layout = "credits", film = true, grade = Grade(0, 0.75), light = Color(255, 226, 176), color = Color(214, 184, 136)}
boards.hmcd_gunfreezone = {layout = "list", side = "right", grade = Grade(0.05, 0.75), light = Color(214, 232, 255), color = Color(156, 182, 198)}
boards.hmcd_supermario = {layout = "credits", grade = Grade(0.6, 0.65), color = Color(216, 172, 48)}

-- Teams
boards.tdm = {layout = "teams", picture = "squad", author = "hillaro", teams = {blood, ice}, swap = true}
boards.cstrike = {layout = "teams", picture = "entry", author = "hillaro", teams = {Color(206, 148, 52), ice}}
boards.riot = {layout = "teams", picture = "riot", author = "anapa", teams = {blood, Color(96, 134, 208)}}
boards.gwars = {layout = "teams", picture = "cellar", teams = {blood, Color(92, 158, 84)}, extra = {2, "gm-core.role_swat", Color(150, 160, 176)}}
boards.hl2dm = {layout = "teams", picture = "gunship", author = "hillaro", teams = {rust, Color(96, 170, 178)}}
boards.criresp = {layout = "list", side = "right", picture = "block", color = blood}

-- Everybody against everybody
boards.dm = {layout = "list", side = "right", picture = "hands", author = "maestro", color = blood}
boards.superfighters = {layout = "credits", grade = Grade(0.35, 0.8), color = Color(214, 192, 70), damage = 1.4}
boards.scugarena = {layout = "list", side = "left", grade = Grade(0.2, 0.7), light = Color(206, 255, 236), color = Color(122, 172, 152)}
boards.patates = {layout = "credits", grade = Grade(0.2, 0.7), light = Color(255, 226, 196), color = rust}
boards.event = {layout = "list", side = "right", grade = Grade(0.3, 0.7), color = Color(178, 144, 204)}

-- Together
boards.coop = {layout = "list", side = "left", picture = "airboat", author = "hillaro", color = rust}
boards.defense = {layout = "list", side = "left", grade = Grade(0, 0.8), light = Color(150, 255, 136), color = Color(126, 180, 92)}
boards.pathowogen = {layout = "list", side = "right", grade = Grade(0.1, 0.75), light = Color(255, 176, 212), color = Color(204, 98, 142), damage = 1.6}
