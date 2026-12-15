local ST = SmashTube
local show = CreateClientConVar("st_hints", "1", true, false, "Show prototype controls")
local hide = {CHudHealth=true, CHudBattery=true, CHudAmmo=true, CHudSecondaryAmmo=true,
              CHudCrosshair=true, CHudSuitPower=true, CHudWeaponSelection=true}
hook.Add("HUDShouldDraw", "ST.HideDefault", function(name)
    if hide[name] then return false end
end)

surface.CreateFont("ST.Name", {font="Segoe UI", weight=800, size=21, extended=true})
surface.CreateFont("ST.Key", {font="Segoe UI", weight=600, size=16, extended=true})
local ink, lime, muted = Color(14,19,25,224), Color(196,252,92), Color(188,199,210)

hook.Add("HUDPaint", "ST.GripHints", function()
    if not show:GetBool() or not ST.Active(LocalPlayer()) then return end
    local edit = ST.Editing()
    local x, y = 24, ScrH()-114
    draw.RoundedBox(8, x, y, 305, 90, ink)
    draw.SimpleText("SmashTube", "ST.Name", x+15, y+10, color_white)
    draw.SimpleText("PROTOTYPE   " .. ST.Version, "ST.Key", x+290, y+14, muted, TEXT_ALIGN_RIGHT)
    draw.SimpleText(edit and "КИСТЬ   /   Мышь — движение" or "ОБЗОР   /   Зажми левый Alt", "ST.Key", x+15, y+40, lime)
    draw.SimpleText(edit and "ПКМ + мышь — поворот   ·   Колесо — вылет"
        or "Отпусти Alt, чтобы вернуть руку", "ST.Key", x+15, y+61, muted)
end)
