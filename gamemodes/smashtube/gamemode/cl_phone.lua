-- The calibration dummy is drawn in world units. Screen plane is local XY.
local ST = SmashTube
local shell = Color(39, 45, 54)
local rim = Color(118, 130, 138)
local black = Color(12, 14, 19)
local white = Color(245, 248, 250)
local lime = Color(196, 252, 92)
local muted = Color(164, 182, 199)
local dark = Color(23, 30, 41)
local center = TEXT_ALIGN_CENTER

for _, size in ipairs({19, 25, 36, 76}) do
    surface.CreateFont("ST.Screen" .. size, {
        font = "Arial", size = size, weight = 800, antialias = true
    })
end

local function label(value, size, x, y, color, alignment)
    draw.SimpleText(value, "ST.Screen" .. size, x, y, color, alignment, center)
end

local function screen(tilt)
    draw.RoundedBox(16, -150, -311, 300, 622, black)
    draw.RoundedBox(12, -141, -300, 282, 600, dark)
    label("ST", 19, -118, -270, white)
    draw.RoundedBox(6, -23, -276, 46, 11, black)
    for i = 0, 3 do
        surface.SetDrawColor(lime)
        surface.DrawRect(86 + 8 * i, -264 - 3 * i, 5, 6 + 3 * i)
    end
    label("SmashTube", 36, 0, -180, white, center)
    label("GRIP TEST   /   01", 19, 0, -143, muted, center)
    surface.SetDrawColor(53, 68, 80)
    for i = -4, 4 do
        surface.DrawRect(-100, i * 22, 200, 1)
        surface.DrawRect(i * 22, -100, 1, 200)
    end
    local slope = math.sin(math.rad(tilt)) * 84
    surface.SetDrawColor(lime)
    for i = -2, 2 do surface.DrawLine(-99, -slope+i, 99, slope+i) end
    draw.RoundedBox(8, -8, -8, 16, 16, white)
    label(math.Round(tilt) .. "°", 76, 0, 161, white, center)
    label("PITCH", 19, 0, 208, muted, center)
    draw.RoundedBox(3, -48, 278, 96, 6, white)
end

function ST.DrawPhone(pos, ang, pitch, near)
    render.SetColorMaterial()
    render.DrawBox(pos, ang, Vector(-1.53,-3.14,-0.17), Vector(1.53,3.14,0.17), shell)
    render.DrawBox(pos, ang, Vector(1.53,-1.62,-0.06), Vector(1.59,-0.54,0.08), rim)
    render.DrawBox(pos, ang, Vector(-1.59,-1.84,-0.06), Vector(-1.53,-0.2,0.08), rim)
    render.DrawBox(pos, ang, Vector(0.42,-2.93,-0.29), Vector(1.32,-1.12,-0.17), black)
    local normal = ang:Up()
    if (EyePos() - pos):Dot(normal) < 0 then return end
    cam.Start3D2D(pos + normal * 0.18, ang, 0.01)
        if near then
            screen(pitch)
        else
            draw.RoundedBox(8, -147, -305, 294, 610, dark)
            label("ST", 76, 0, 0, lime, center)
        end
    cam.End3D2D()
end
