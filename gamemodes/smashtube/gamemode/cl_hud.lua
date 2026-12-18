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

surface.CreateFont("ST.DeviceName",{font="Segoe UI",size=20,weight=650,extended=true})
surface.CreateFont("ST.Label",{font="Segoe UI",size=16,weight=500,extended=true})
surface.CreateFont("ST.Cap",{font="Segoe UI",size=14,weight=700,extended=true})
local lastRaw,screenState
local cover={"Целое","Трещины","Сколы","Паутина","Разбито"}
local panel={"В норме","Пятна","Полосы","Искажения","Сбой","Погасла"}
local warn,red=Color(255,195,102),Color(255,125,108)
local paper,soft=Color(239,244,251),Color(157,171,187)
local card,keyBG,rule=Color(13,18,24,240),Color(60,70,81,224),Color(255,255,255,32)
local function stateLabel(x,y,label,value,stage)
    local tint=stage==0 and lime or stage<3 and warn or red
    draw.RoundedBox(3,x,y-3,6,6,tint)
    draw.SimpleText(label,"ST.Label",x+12,y,soft,0,1)
    draw.SimpleText(value,"ST.Label",x+82,y,tint,0,1)
end
local function binding(x,y,key,label,active)
    local width=#key>2 and 42 or 24
    draw.RoundedBox(4,x,y-10,width,21,active and lime or keyBG)
    draw.SimpleText(key,"ST.Cap",x+width/2,y,active and ink or paper,1,1)
    draw.SimpleText(label,"ST.Label",x+width+7,y,active and lime or paper,0,1)
end
local checkAt, inRange = 0, false
local fire = Color(255,154,88)
local function text(str,x,y,col)
    draw.SimpleText(str,"ST.Key",x,y,col,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
end

local function trajectory(p,pos,velocity)
    if not pos then return end
    local points,impact=ST.Flight(p,pos,velocity)
    local last
    for i=1,#points do
        local pt=points[i]:ToScreen()
        local pin=impact and i==#points
        local offscreen=pt.x<16 or pt.x>ScrW()-16 or pt.y<16 or pt.y>ScrH()-16
        if pt.visible and pin and offscreen then
            local x=math.Clamp(pt.x,70,ScrW()-70)
            local y=math.Clamp(pt.y,24,ScrH()-24)
            local arrow=pt.y>ScrH()-16 and "▼" or pt.y<16 and "▲" or pt.x<16 and "◀" or "▶"
            draw.RoundedBox(6,x-56,y-14,112,28,ink)
            text(arrow.."  ~ "..math.Round(pos:Distance(points[i])*0.0254,1).." м",x,y,lime)
        elseif pt.visible and not offscreen then
            local x,y=math.Round(pt.x),math.Round(pt.y)
            if impact and i==#points then
                draw.RoundedBox(12,x-12,y-12,24,24,ink)
                draw.RoundedBox(8,x-8,y-8,16,16,lime)
                draw.RoundedBox(4,x-4,y-4,8,8,ink)
                local range=math.Round(pos:Distance(points[i])*0.0254,1)
                local labelX=x>ScrW()-120 and x-65 or x+65
                draw.RoundedBox(5,labelX-44,y-12,88,24,ink)
                text("~ "..range.." м",labelX,y,lime)
            elseif not last or (x-last.x)^2+(y-last.y)^2>=100 then
                draw.RoundedBox(4,x-4,y-4,8,8,ink)
                draw.RoundedBox(3,x-3,y-3,6,6,color_white)
                last=pt
            end
        end
    end
end

hook.Add("HUDPaint", "ST.GripHints", function()
    local p=LocalPlayer()
    if not ST.Active(p) then return end
    local away=p:GetNW2Bool("st.away")
    local device=p:GetNW2Entity("st.device")
    local charge=p:GetNW2Float("st.charge")
    local now=CurTime()
    local hits=p:GetNW2Int("st.hits")
    local streak=p:GetNW2Int("st.streak")
    local x,y=ScrW()/2,ScrH()/2
    local drawBack=p:GetNW2Float("st.drawback")
    local canKick=away and ST.CanKick(p,device)
    if not away and now>=checkAt then
        checkAt=now+0.09
        local _,_,hit=ST.StrikeTrace(p,p:EyePos(),p:EyeAngles(),ST.Rotation)
        inRange=hit~=nil
    end
    local placed=away and p:GetNW2Bool("st.placed")
    local fail=p:GetNW2Float("st.badPlace")
    if ST.Placing or (not away and fail>0 and now-fail<0.92) then
        local ok=ST.Placing and ST.PlacePos
        local tip=ok and "Отпусти H, чтобы положить   ·   ПКМ  отмена"
            or ST.Placing and ST.PlaceAng or "Подойди ближе и выбери ровное место"
        draw.RoundedBox(6,x-174,y+52,348,32,ink)
        text(tip,x,y+68,ok and lime or warn)
        draw.RoundedBox(3,x-3,y-3,6,6,ok and lime or warn)
    elseif placed and IsValid(device) and ST.CanReach(p,device) then
        local aimed=ST.HammerAim(p,device)
        local color=aimed and lime or paper
        draw.RoundedBox(4,x-4,y-4,8,8,ink)
        draw.RoundedBox(2,x-2,y-2,4,4,color)
        if p:GetNW2Float("st.hammerStart")>0 then
            local power=ST.HammerCharge(p)
            local y0=ScrH()-76
            draw.RoundedBox(8,x-112,y0-26,224,53,ink)
            text(aimed and "ЗАМАХ    "..math.Round(power*100).."%" or "Наведи на стекло",x,y0-9,aimed and lime or warn)
            draw.RoundedBox(3,x-96,y0+7,192,6,muted)
            draw.RoundedBox(3,x-96,y0+7,math.max(1,power*192),6,aimed and lime or warn)
        end
    elseif away and IsValid(device) then
        local point=device:GetPos():ToScreen()
        local reach=ST.CanReach(p,device)
        local dist=math.Round(device:GetPos():Distance(p:EyePos())*0.0254,1)
        local mx=math.Clamp(point.x,80,ScrW()-80)
        local my=math.Clamp(point.y-42,28,ScrH()-32)
        local action=p:GetNW2Bool("st.landed") and "E   Подобрать" or "E   Поймать"
        if not point.visible then mx,my=x,64 end
        draw.RoundedBox(6,mx-65,my-14,130,28,ink)
        text(not point.visible and "Сзади   "..dist.." м" or reach and action or dist.." м",mx,my,reach and lime or color_white)
        if point.visible then text("▼",mx,my+20,lime) end
    elseif not away and ST.Preview then
        local v=ST.Preview
        local pos,velocity,_,kind=ST.GesturePlan(p,v.x,v.y,v.d,v.overhand)
        local y0=ScrH()-100
        if pos then
            trajectory(p,pos,velocity)
            local title=kind=="pitch" and "ВПЕРЁД" or kind=="lob" and "ВВЕРХ" or "ВЗМАХ"
            draw.RoundedBox(8,x-118,y0-23,236,63,ink)
            draw.RoundedBox(3,x-100,y0+5,200,6,muted)
            draw.RoundedBox(3,x-100,y0+5,math.max(1,200*v.power),6,lime)
            text(title.."   "..math.Round(v.power*100).."%",x,y0-8,lime)
            text("Отпусти ЛКМ   ·   ПКМ  отмена",x,y0+25,color_white)
        else
            text("Нет места для броска",x,y0,fire)
        end
    elseif charge>0 then
        local force=ST.ThrowPower(now-charge)
        trajectory(p,ST.ThrowPlan(p,force))
        local y0=ScrH()-100
        draw.RoundedBox(8,x-118,y0-23,236,63,ink)
        draw.RoundedBox(3,x-100,y0+5,200,6,muted)
        draw.RoundedBox(3,x-100,y0+5,math.max(1,200*force),6,lime)
        text("СИЛА   "..math.Round(force*100).."%",x,y0-8,lime)
        text("Отпусти ЛКМ   ·   ПКМ  отмена",x,y0+25,color_white)
    end
    if drawBack>0 then
        local power=math.Clamp((now-drawBack)/ST.Windup,0,1)
        local ready=away and canKick or not away and inRange
        local tint=ready and lime or fire
        local caption=away and "ПИНОК" or "ЗАМАХ"
        draw.RoundedBox(6,x-110,y+33,220,43,ink)
        text(ready and caption.."    "..math.Round(power*100).."%" or "Слишком далеко",x,y+48,tint)
        draw.RoundedBox(2,x-93,y+63,186,4,muted)
        draw.RoundedBox(2,x-93,y+63,math.max(1,186*power),4,tint)
    end
    if not show:GetBool() then return end
    local caught=p:GetNW2Float("st.caught")
    local impact=p:GetNW2Float("st.impact")
    local missed=p:GetNW2Float("st.miss")
    if missed>impact and missed>caught and now-missed<0.7 and (not away or placed) then
        draw.SimpleTextOutlined("Мимо", "ST.Name",x,90,muted,1,1,2,ink)
    elseif caught>0 and now-caught<1.6 then
        draw.SimpleTextOutlined("ПОЙМАНО   ×"..streak,"ST.Name",x,90,lime,1,1,2,ink)
    elseif impact>0 and now-impact<1.5 then
        draw.SimpleTextOutlined("УДАР   ×"..hits.."    /    "..math.Round(p:GetNW2Int("st.peak")*0.0254,1).." м/с","ST.Name",x,90,fire,1,1,2,ink)
    end
    if away and not p:GetNW2Bool("st.landed") then
        local vz=p:GetNW2Int("st.vertical")
        local direction=vz>0 and "ВВЕРХ" or "ПАДЕНИЕ"
        draw.RoundedBox(6,x-104,24,208,34,ink)
        text(direction.."    "..string.format("%.1f",math.abs(vz)*0.0254).." м/с",x,41,lime)
    end
    local raw=p:GetNW2String("st.damage")
    if lastRaw~=raw then
        lastRaw=raw
        screenState=ST.Screen.Decode(raw)
    end
    local s=screenState
    local edit=ST.Editing()
    local front,back=ST.InspectFront(),ST.InspectBack()
    local classic=ST.Classic()
    local l=math.min(24,math.floor(ScrW()*0.03))
    local width=360
    local short=away or edit or front or back or charge>0
    local height=short and 109 or 161
    local t=ScrH()-l-height
    draw.RoundedBox(10,l,t,width,height,card)
    l=l+16
    draw.SimpleText("iPhone 6s","ST.DeviceName",l,t+21,paper,0,1)
    local label="Серый космос"
    if away then
        label=hits>0 and "Пик   "..math.Round(p:GetNW2Int("st.peak")*0.0254,1).." м/с" or "В воздухе"
        if p:GetNW2Bool("st.landed") and hits==0 then label="На земле" end
        if placed then label="Молоток   /   Ударов  "..hits end
    elseif front or back then
        label=(back and "Корпус" or "Экран").."   /   "..math.Round(ST.Rotation.x*44).."°"
    elseif edit then label="Взмах"
    elseif streak>0 then label="Ловля   "..streak.."   /   Рекорд   "..p:GetNW2Int("st.best") end
    draw.SimpleText(label,"ST.Label",l+328,t+21,muted,2,1)
    stateLabel(l,t+47,"Стекло",cover[s.glass+1],s.glass)
    stateLabel(l+160,t+47,"Матрица",panel[s.panel+1],s.panel)
    surface.SetDrawColor(rule)
    surface.DrawRect(l,t+64,328,1)
    local y0=t+86
    if placed then
        binding(l,y0,"ЛКМ","Замах",p:GetNW2Float("st.hammerStart")>0)
        binding(l+112,y0,"ПКМ","Макро",ST.HammerZoom>0)
        binding(l+232,y0,"E","Поднять",IsValid(device) and ST.CanReach(p,device))
    elseif away then
        binding(l,y0,"E",p:GetNW2Bool("st.landed") and "Поднять" or "Поймать",IsValid(device) and ST.CanReach(p,device))
        binding(l+119,y0,"X","Пнуть",canKick)
        binding(l+221,y0,"R","Новый")
    elseif back or front then
        binding(l,y0,"ПКМ","Повернуть",front)
        binding(l+165,y0,"B",back and "Отпусти для возврата" or "Задняя панель",back)
    elseif charge>0 then
        binding(l,y0,"ЛКМ","Отпусти для броска",true)
        binding(l+221,y0,"ПКМ","Отмена")
    elseif edit and classic then
        binding(l,y0,"ПКМ","Повернуть")
        binding(l+165,y0,"G","Бросить")
    elseif edit then
        local caption=ST.Preview and "Отпусти для броска" or ST.Offset.y>=0.45 and "Взмахни вниз" or "Веди рукой"
        binding(l,y0,"ЛКМ",caption,true)
        binding(l+221,y0,"ПКМ","Отмена")
    else
        binding(l,y0,"ЛКМ",classic and "Бросок" or "Взмах")
        binding(l+119,y0,"ПКМ",classic and "Подброс" or "Осмотр")
        binding(l+240,y0,"X","Удар",inRange)
        binding(l,y0+27,classic and "Alt" or "СКМ",classic and "Хват" or "Подброс")
        binding(l+119,y0+27,"G","Уронить")
        binding(l+240,y0+27,"R","Новый")
        binding(l,y0+54,"H","Положить и взять молоток",ST.Placing)
    end
end)
