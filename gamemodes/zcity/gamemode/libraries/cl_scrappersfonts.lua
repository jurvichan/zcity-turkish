surface.CreateFont("ZB_ScrappersSmall", {
    font = "Bahnschrift",
    size = ScreenScale(4),
    extended = true,
    weight = 400,
    antialias = true
})

surface.CreateFont("ZB_ScrappersMedium", {
    font = "Bahnschrift",
    size = ScreenScale(10),
    extended = true,
    weight = 400,
    antialias = true
})

surface.CreateFont("ZB_ScrappersMediumLarge", {
    font = "Bahnschrift",
    size = ScreenScale(20),
    extended = true,
    weight = 400,
    antialias = true
})

surface.CreateFont("ZB_ScrappersLarge", {
    font = "Bahnschrift",
    size = ScreenScale(30),
    extended = true,
    weight = 400,
    antialias = true
})

surface.CreateFont("ZB_ScrappersHumongous", {
    font = "Bahnschrift",
    size = math.min(255, math.Round(255 * ScrH() / 1080)),
    extended = true,
    weight = 400,
    antialias = true
})