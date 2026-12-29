-- Colours and background pattern shared by the menus.
-- The gamemode picks a theme for the active game mode (gamemode/libraries/cl_mode_themes.lua).
-- Outside zcity the default theme keeps the original red look.
--
-- Read hg.MenuTheme when you paint. Do not keep it in a file-level local, it changes between rounds.

local function Shade(color, mul, alpha)
	return Color(math.Round(color.r * mul), math.Round(color.g * mul), math.Round(color.b * mul), alpha or 255)
end

-- "accent" is required, the other colours are derived from it unless the theme sets them.
function hg.NewMenuTheme(theme)
	local accent = theme.accent

	theme.title = theme.title or accent -- mode title on the HUD
	theme.background = theme.background or Color(25, 25, 30)
	theme.window = Shade(theme.background, 1, 220) -- small windows
	theme.tint = Shade(theme.background, 1, 150) -- full menus, over the blur
	theme.backdrop = theme.backdrop or Shade(theme.background, 0.6, 235) -- pause menu
	theme.line = Shade(accent, 1, 128)
	theme.frame = Shade(accent, 0.608, 240)
	theme.main = Shade(accent, 0.588)
	theme.fill = Shade(accent, 0.608, 155)
	theme.hover = theme.hover or Shade(accent, 0.7, 110)
	theme.mark = Shade(accent, 1, 45)
	theme.row = theme.row or Shade(accent, 0.45)
	theme.rowUp = theme.rowUp or Shade(theme.row, 1.25)

	return theme
end

local default = hg.NewMenuTheme({
	accent = Color(255, 0, 0),
	backdrop = Color(10, 10, 19, 235),
	hover = Color(176, 40, 40, 100),
	row = Color(130, 10, 10),
	rowUp = Color(160, 30, 30),
})

hg.MenuTheme = hg.MenuTheme or default

function hg.SetMenuTheme(theme)
	hg.MenuTheme = theme or default

	if hg.VGUI then hg.VGUI.MainColor = hg.MenuTheme.main end
end

--\\ Patterns, drawn with plain shapes so they need no extra content
local patterns = {}
local gradientLeft, gradientRight = Material("vgui/gradient-l"), Material("vgui/gradient-r")
local confetti = {Color(255, 90, 90, 90), Color(255, 210, 70, 90), Color(90, 220, 130, 90), Color(90, 170, 255, 90), Color(210, 120, 255, 90)}

-- Every particle keeps its own column and speed, so nothing has to be stored between frames.
local function Particles(count, speed, paint)
	for i = 1, count do
		local column = i * 0.7549 % 1
		local progress = (i * 0.5698 + CurTime() * speed * (0.5 + i * 0.618 % 1)) % 1

		paint(column, progress, i)
	end
end

function patterns.drips(w, h)
	local step = ScreenScale(8)

	for i = 0, math.floor(w / step) do
		local seed = i * 0.618 % 1

		if seed > 0.3 then
			local width = 2 + math.floor(seed * 5)
			local length = h * 0.11 * seed ^ 3

			surface.DrawRect(i * step, 0, width, length)
			surface.DrawRect(i * step - 1, length, width + 2, width + 2)
		end
	end
end

local tapes, tapeWidth, tapeHeight = {}, 0, 0
function patterns.tape(w, h)
	local height = math.Round(ScreenScale(3))

	if tapeWidth ~= w or tapeHeight ~= height then
		tapes, tapeWidth, tapeHeight = {}, w, height

		for x = -height, w, height * 3 do
			tapes[#tapes + 1] = {
				{x = x + height, y = 0},
				{x = x + height * 2.5, y = 0},
				{x = x + height * 1.5, y = height},
				{x = x, y = height},
			}
		end
	end

	draw.NoTexture()
	for _, tape in ipairs(tapes) do surface.DrawPoly(tape) end
end

function patterns.siren(w, h, theme)
	local pulse = math.sin(CurTime() * 1.5) * 0.5 + 0.5
	local left, right = theme.accent, theme.accent2

	surface.SetMaterial(gradientLeft)
	surface.SetDrawColor(left.r, left.g, left.b, 15 + 40 * pulse)
	surface.DrawTexturedRect(0, 0, w * 0.5, h)
	surface.SetMaterial(gradientRight)
	surface.SetDrawColor(right.r, right.g, right.b, 55 - 40 * pulse)
	surface.DrawTexturedRect(w * 0.5, 0, w * 0.5, h)
end

function patterns.grid(w, h, theme)
	local step = ScreenScale(18)
	local shift = CurTime() * 12 % step

	surface.SetDrawColor(theme.accent.r, theme.accent.g, theme.accent.b, 14)
	for x = -shift, w, step do surface.DrawRect(x, 0, 1, h) end
	for y = -shift, h, step do surface.DrawRect(0, y, w, 1) end
end

function patterns.corners(w, h, theme)
	local gap, length, width = ScreenScale(2), ScreenScale(12), ScreenScale(1)
	local right, bottom = w - gap, h - gap

	surface.SetDrawColor(theme.accent)
	surface.DrawRect(gap, gap, length, width)
	surface.DrawRect(gap, gap, width, length)
	surface.DrawRect(right - length, gap, length, width)
	surface.DrawRect(right - width, gap, width, length)
	surface.DrawRect(gap, bottom - width, length, width)
	surface.DrawRect(gap, bottom - length, width, length)
	surface.DrawRect(right - length, bottom - width, length, width)
	surface.DrawRect(right - width, bottom - length, width, length)
end

function patterns.scan(w, h, theme)
	local step = ScreenScale(3)

	surface.SetDrawColor(theme.accent.r, theme.accent.g, theme.accent.b, 10)
	for y = 0, h, step do surface.DrawRect(0, y, w, 1) end
	surface.DrawRect(0, CurTime() * 0.12 % 1 * h, w, ScreenScale(12))
end

function patterns.planks(w, h, theme)
	local height = ScreenScale(20)

	for i = 0, math.floor(h / height) do
		local y = i * height

		surface.SetDrawColor(0, 0, 0, 90)
		surface.DrawRect(0, y, w, 2)
		surface.DrawRect(w * (0.15 + 0.7 * (i * 0.618 % 1)), y, 2, height)
		surface.SetDrawColor(theme.accent.r, theme.accent.g, theme.accent.b, 14)
		surface.DrawRect(0, y + 2, w, 1)
	end
end

function patterns.blocks(w, h)
	local size = ScreenScale(5)

	for row = 0, 3 do
		for column = 0, 3 - row do
			local x, y = column * size, row * size

			surface.DrawRect(x + 1, y + 1, size - 2, size - 2)
			surface.DrawRect(w - x - size + 1, h - y - size + 1, size - 2, size - 2)
		end
	end
end

function patterns.rain(w, h)
	local length = ScreenScale(9)

	Particles(45, 0.9, function(column, progress)
		surface.DrawRect(column * w, progress * (h + length) - length, 1, length)
	end)
end

function patterns.embers(w, h, theme)
	local color = theme.accent

	Particles(35, 0.12, function(column, progress, i)
		local size = 2 + i % 3

		surface.SetDrawColor(color.r, color.g, color.b, 130 * (1 - progress))
		surface.DrawRect(column * w + math.sin(progress * 9 + i) * 8, h * (1 - progress), size, size)
	end)
end

function patterns.confetti(w, h)
	Particles(40, 0.1, function(column, progress, i)
		surface.SetDrawColor(confetti[i % #confetti + 1])
		surface.DrawRect(column * w + math.sin(progress * 12 + i) * 10, progress * h, 5, 3 + math.abs(math.sin(progress * 20 + i)) * 6)
	end)
end
--//

function hg.DrawMenuPattern(w, h)
	local theme = hg.MenuTheme
	local pattern = patterns[theme.pattern]
	if not pattern or hg.ConVars.potatopc:GetBool() then return end

	surface.SetDrawColor(theme.mark)
	pattern(w, h, theme)
end

-- Background of a full menu: blur, theme colour, pattern and outline.
function hg.DrawMenuFrame(panel, w, h)
	local theme = hg.MenuTheme

	hg.DrawBlur(panel)
	surface.SetDrawColor(theme.tint)
	surface.DrawRect(0, 0, w, h)
	hg.DrawMenuPattern(w, h)
	surface.SetDrawColor(theme.line)
	surface.DrawOutlinedRect(0, 0, w, h, 2.5)
end

function hg.DrawMenuOutline(w, h)
	surface.SetDrawColor(hg.MenuTheme.line)
	surface.DrawOutlinedRect(0, 0, w, h, 2.5)
end
