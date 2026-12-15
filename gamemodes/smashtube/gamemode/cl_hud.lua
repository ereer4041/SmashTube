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
    local cracks=p:GetNW2Int("st.cracks")
    local x,y=ScrW()/2,ScrH()/2
    local drawBack=p:GetNW2Float("st.drawback")
    local canKick=away and ST.CanKick(p,device)
    if not away and now>=checkAt then
        checkAt=now+0.09
        local _,_,hit=ST.StrikeTrace(p,p:EyePos(),p:EyeAngles(),ST.Rotation)
        inRange=hit~=nil
    end
    if away and IsValid(device) then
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
    if missed>impact and missed>caught and now-missed<0.7 and not away then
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
    local edit=ST.Editing()
    local l,t=24,ScrH()-154
    draw.RoundedBox(8,l,t,370,130,ink)
    draw.SimpleText("SmashTube","ST.Name",l+15,t+9,color_white)
    draw.SimpleText("ST    /    "..ST.Version,"ST.Key",l+345,t+13,muted,TEXT_ALIGN_RIGHT)
    local title,tip
    if ST.InspectBack() then
        title,tip="iPhone 6s   ·   Серый космос","ПКМ   Повернуть    ·    Отпусти B для возврата"
    elseif edit and not ST.Classic() then
        if input.IsMouseDown(MOUSE_RIGHT) then
            title,tip="ПКМ   Поворот кисти","Отпусти, чтобы выровнять телефон"
        elseif ST.Preview then
            title,tip="Отпусти ЛКМ для броска","Кольцо показывает первое касание"
        elseif ST.Offset.y>=0.45 then
            title,tip="Рука поднята","Взмахни вниз и отпусти ЛКМ для броска вперёд"
        else
            title,tip="ЛКМ   Веди рукой","Взмахни и отпусти ЛКМ, пока виден пунктир"
        end
    elseif edit then
        title,tip="Мышь   Переместить    ·    ПКМ   Повернуть","Колесо   Ближе / дальше"
    elseif away then
        title,tip="E   Поймать в воздухе или поднять",hits>0 and "Пик удара   "..math.Round(p:GetNW2Int("st.peak")*0.0254,1).." м/с     ·     R   Новый" or "R   Заменить телефон"
    elseif not ST.Classic() then
        title,tip="ЛКМ   Взмах    ·    ПКМ   Поворот    ·    B   Корпус","СКМ   Подкинуть   ·   G   Уронить   ·   R   Новый"
    else
        title,tip="ЛКМ   Удержи и брось    ·    ПКМ   Подкинуть","G   Уронить     ·     Alt   Осмотр     ·     R   Новый"
    end
    draw.SimpleText(title,"ST.Key",l+15,t+38,lime)
    draw.SimpleText(tip,"ST.Key",l+15,t+60,color_white)
    local action,tint
    if ST.InspectBack() then
        action,tint="4,7″     ·     143 г     ·     7,1 мм",lime
    elseif away then
        action=canKick and "X   Замахнись и пни" or "Для пинка подойди к телефону на земле"
        tint=canKick and lime or muted
    elseif charge>0 then
        action,tint="Кольцо   Примерное место удара",lime
    elseif edit and not ST.Classic() then
        action,tint="Вверх   Подброс    ·    ПКМ   Отменить бросок",muted
    elseif edit then
        action,tint="Резко сдвинь кисть и нажми G для броска",lime
    else
        action=inRange and "X   Ударить о поверхность" or "X   Удар вблизи стены или стола"
        tint=inRange and lime or muted
    end
    draw.SimpleText(action,"ST.Key",l+15,t+81,tint)
    local status=p:GetNW2Bool("st.lcd") and "Матрица повреждена" or cracks>0 and "Стекло разбито" or "Экран цел"
    draw.SimpleText(status,"ST.Key",l+15,t+104,cracks>0 and fire or muted)
    draw.SimpleText("Ловля   "..streak.."   /   Рекорд   "..p:GetNW2Int("st.best"),"ST.Key",l+345,t+104,muted,TEXT_ALIGN_RIGHT)
end)
