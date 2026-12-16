local ST = SmashTube
local white=Color(250,251,255)
local plane=3.55/25.4 -- flush with the front inlays in build.py
local finish=CreateMaterial("st_six_alloy","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$vertexcolor"]="1",
    ["$model"]="1",["$nocull"]="0"
})

local lcd=CreateMaterial("st_six_lcd","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$vertexcolor"]="1",["$model"]="1"
})

-- Keep a failed LCD dark beyond the detail distance, too.
local off=CreateMaterial("st_six_lcd_off","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$color2"]="[0.02 0.024 0.04]",["$model"]="1"
})

-- Decode once on load. The hand, other players and physics entities share it.
local function buildPart(verts,indices)
    local body=Mesh()
    mesh.Begin(body,MATERIAL_TRIANGLES,#indices/3)
    for _,index in ipairs(indices) do
        local v=verts[index]
        mesh.Position(v.pos)
        mesh.Color(v[4],v[5],v[6],255)
        mesh.TexCoord(0,0,0)
        mesh.AdvanceVertex()
    end
    mesh.End()
    return body
end

local function buildPhone()
    local packed=util.Base64Decode(include("cl_6s_mesh.lua"))
    local data=util.JSONToTable(util.Decompress(packed),true,true)
    for _,v in ipairs(data[1]) do v.pos=Vector(v[1],v[2],v[3])/2540 end
    return buildPart(data[1],data[2]),buildPart(data[1],data[3])
end

local body,display=buildPhone()
if ST.BodyMesh then ST.BodyMesh:Destroy() end
if ST.DisplayMesh then ST.DisplayMesh:Destroy() end
ST.BodyMesh,ST.DisplayMesh=body,display
local transform=Matrix()

surface.CreateFont("ST.Clock",{font="Segoe UI Light",size=128,weight=200,antialias=true})
surface.CreateFont("ST.Date",{font="Segoe UI",size=30,weight=400,extended=true})
surface.CreateFont("ST.Status",{font="Segoe UI",size=19,weight=500,extended=true})
local months={"января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"}
local weekdays={"Воскресенье","Понедельник","Вторник","Среда","Четверг","Пятница","Суббота"}
local nextClock,clock,date=0,"",""
local function lockScreen()
    if RealTime()>=nextClock then
        local t=os.date("*t")
        clock=string.format("%d:%02d",t.hour,t.min)
        date=weekdays[t.wday]..", "..t.day.." "..months[t.month]
        nextClock=RealTime()+1
    end
    draw.SimpleText(clock,"ST.Clock",0,-318,white,1,1)
    draw.SimpleText(date,"ST.Date",0,-242,white,1,1)
    draw.SimpleText("SmashTube","ST.Status",-202,-494,white,0,1)
    draw.SimpleText("87%","ST.Status",218,-494,white,2,1)
    surface.SetDrawColor(white)
    for i=0,4 do surface.DrawRect(-276+i*13,-498,9,9) end
    surface.DrawOutlinedRect(226,-502,42,18,2)
    surface.DrawRect(230,-498,30,10)
    surface.DrawRect(269,-497,3,8)
    local caption="›  Разблокировать"
    draw.SimpleText(caption,"ST.Date",0,408,white,1,1)
end

function ST.DrawPhone(pos,ang,pitch,near,owner)
    transform:SetTranslation(pos)
    transform:SetAngles(ang)
    local screen=pos+ang:Up()*plane
    local detailed=near and (EyePos()-screen):Dot(ang:Up())>0
    local light=render.GetLightColor(pos)
    local gain=math.Clamp(0.53+light:Length()*0.29,0.53,0.88)
    finish:SetVector("$color2",Vector(gain,gain,gain))
    render.SetMaterial(finish)
    cam.PushModelMatrix(transform)
        body:Draw()
        -- Test against the hand and world normally. Write LCD depth only
        -- after the wallpaper, UI and damage have been composited together.
        local dark=not detailed and IsValid(owner) and owner:GetNW2String("st.damage"):sub(1,1)=="5"
        render.SetMaterial(dark and off or lcd)
        if detailed then render.OverrideDepthEnable(true,false) end
        display:Draw()
    cam.PopModelMatrix()
    if not detailed then return end
    cam.Start3D2D(screen,ang,0.004)
        lockScreen()
    cam.End3D2D()
    ST.DrawScreenDamage(owner,transform,pos,ang,gain)
    render.OverrideDepthEnable(false,false)
    render.OverrideColorWriteEnable(true,false)
    render.SetMaterial(lcd)
    cam.PushModelMatrix(transform)
        display:Draw()
    cam.PopModelMatrix()
    render.OverrideColorWriteEnable(false,true)
end
