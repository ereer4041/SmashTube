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
    elseif charge>0 then
        local force=math.Clamp((now-charge)/0.85,0,1)
        draw.RoundedBox(4,x-82,y+32,164,9,ink)
        draw.RoundedBox(3,x-80,y+34,160*force,5,force>0.8 and fire or lime)
        text("БРОСОК   "..math.Round(force*100).."%",x,y+54,color_white)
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
    if edit and not ST.Classic() and ST.SwipeStrength>0 and drawBack==0 then
        local ready=ST.SwipeStrength>=ST.ThrowThreshold
        local mark=22
        local width=ready and mark+(156-mark)*ST.SwipePower(ST.SwipeStrength)
            or mark*ST.SwipeStrength/ST.ThrowThreshold
        draw.RoundedBox(4,x-80,y+36,160,9,ink)
        draw.RoundedBox(2,x-78,y+38,math.max(1,width),5,ready and lime or muted)
        surface.SetDrawColor(color_white)
        surface.DrawRect(x-78+mark,y+35,2,11)
        if ready then text("Отпусти ЛКМ",x,y+58,lime) end
    end
    local l,t=24,ScrH()-154
    draw.RoundedBox(8,l,t,370,130,ink)
    draw.SimpleText("SmashTube","ST.Name",l+15,t+9,color_white)
    draw.SimpleText("ST    /    "..ST.Version,"ST.Key",l+345,t+13,muted,TEXT_ALIGN_RIGHT)
    local title,tip
    if edit and not ST.Classic() then
        if input.IsMouseDown(MOUSE_RIGHT) then
            title,tip="ПКМ   Поворот кисти","Отпусти, чтобы выровнять телефон"
        elseif ST.Shoulder then
            title,tip="ЗАМАХ   Рука за плечом","Резко вниз и отпусти ЛКМ для броска вперёд"
        elseif ST.SwipeStrength>=ST.ThrowThreshold then
            title,tip="БРОСОК   Отпусти ЛКМ","Останови руку, чтобы сохранить хват"
        else
            title,tip="ЛКМ   Веди рукой","Резко взмахни и отпусти для броска"
        end
    elseif edit then
        title,tip="Мышь   Переместить    ·    ПКМ   Повернуть","Колесо   Ближе / дальше"
    elseif away then
        title,tip="E   Поймать в воздухе или поднять",hits>0 and "Пик удара   "..math.Round(p:GetNW2Int("st.peak")*0.0254,1).." м/с     ·     R   Новый" or "R   Заменить телефон"
    elseif not ST.Classic() then
        title,tip="ЛКМ   Взмах и бросок    ·    ПКМ   Поворот","СКМ   Подкинуть   ·   G   Уронить   ·   R   Новый"
    else
        title,tip="ЛКМ   Удержи и брось    ·    ПКМ   Подкинуть","G   Уронить     ·     Alt   Осмотр     ·     R   Новый"
    end
    draw.SimpleText(title,"ST.Key",l+15,t+38,lime)
    draw.SimpleText(tip,"ST.Key",l+15,t+60,color_white)
    local action,tint
    if away then
        action=canKick and "X   Замахнись и пни" or "Для пинка подойди к телефону на земле"
        tint=canKick and lime or muted
    elseif edit and not ST.Classic() then
        action,tint="Вверх   Подброс    ·    Вправо-вверх   Замах",muted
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
