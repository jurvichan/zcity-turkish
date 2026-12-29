-- The tape of every mode, see cl_board.lua. The keys are the theme names from cl_mode_themes.lua.
local boards = zb.Boards

local blood, rust, ice = Color(206, 26, 20), Color(212, 104, 34), Color(122, 158, 196)

-- Modes without a picture show what the player sees at the moment, dark and nearly without colour.
boards.default = {layout = "list", side = "left", grade = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = -0.03,
	["$pp_colour_contrast"] = 0.7,
	["$pp_colour_colour"] = 0.15,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0,
}}

-- Homicide
boards.hmcd_standard = {layout = "list", side = "left", picture = "standard", color = blood}
boards.hmcd_soe = {layout = "list", side = "left", picture = "soe", color = Color(214, 150, 40)}
boards.hmcd_suicidelunatic = {layout = "list", side = "left", picture = "suicidelunatic", color = rust, damage = 1.6}
boards.hmcd_wildwest = {layout = "credits", picture = "wildwest", film = true, light = Color(255, 226, 176), color = Color(214, 184, 136)}
boards.hmcd_gunfreezone = {layout = "list", side = "right", picture = "gunfreezone", light = Color(214, 232, 255), color = Color(156, 182, 198)}
boards.hmcd_supermario = {layout = "credits", picture = "supermario", color = Color(216, 172, 48)}

-- Teams
boards.tdm = {layout = "teams", picture = "tdm", teams = {blood, ice}, swap = true}
boards.cstrike = {layout = "teams", picture = "cstrike", teams = {Color(206, 148, 52), ice}}
boards.riot = {layout = "teams", picture = "riot", teams = {blood, Color(96, 134, 208)}}
boards.gwars = {layout = "teams", picture = "gwars", teams = {blood, Color(92, 158, 84)}, extra = {2, "gm-core.role_swat", Color(150, 160, 176)}}
boards.hl2dm = {layout = "teams", picture = "hl2dm", teams = {rust, Color(96, 170, 178)}}
boards.criresp = {layout = "list", side = "right", picture = "criresp", color = blood}

-- Everybody against everybody
boards.dm = {layout = "list", side = "right", picture = "dm", color = blood}
boards.superfighters = {layout = "credits", picture = "superfighters", color = Color(214, 192, 70), damage = 1.4}
boards.scugarena = {layout = "list", side = "left", picture = "scugarena", color = Color(122, 172, 152)}
boards.funye = {layout = "credits", picture = "funye", color = rust}
boards.event = {layout = "list", side = "right", picture = "event", color = Color(178, 144, 204)}

-- Together
boards.coop = {layout = "list", side = "left", picture = "coop", color = rust}
boards.gorunmeyen = {layout = "list", side = "right", grade = boards.default.grade, color = Color(150, 172, 186)}
boards.defense = {layout = "list", side = "left", picture = "defense", color = Color(126, 180, 92)}
boards.pathowogen = {layout = "list", side = "right", picture = "pathowogen", color = Color(204, 98, 142), damage = 1.6}
boards.salgin = {layout = "list", side = "left", grade = boards.default.grade, color = Color(158, 176, 96)}
