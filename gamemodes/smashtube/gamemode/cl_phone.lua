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

-- Local, optional light background for inspecting glass against a bright sky.
-- One static mesh. No photo assets or per-frame texture updates.
local wallpaper=CreateClientConVar("st_wallpaper","0",true,false,"0 Aurora, 1 Lake",0,1)
if ST.LakeMesh then ST.LakeMesh:Destroy() ST.LakeMesh=nil end
local function buildLake()
    local sin,cos,floor=math.sin,math.cos,math.floor
    local function hash(x,y)
        local k=sin(x*15.61+y*74.37)*45788
        return k-floor(k)
    end
    local function noise(x,y)
        local i,j=floor(x),floor(y)
        local a,b=x-i,y-j
        a,b=a*a*(3-2*a),b*b*(3-2*b)
        return Lerp(b,Lerp(a,hash(i,j),hash(i+1,j)),Lerp(a,hash(i,j+1),hash(i+1,j+1)))
    end
    -- Place extra rows along both banks instead of sampling their silhouettes
    -- on a rectangular grid. Reflected rows share the same shoreline.
    local function sampleLake(x,j)
        local water=j>102
        local ripple=noise(x*22,j*1.72)-0.5
        local row=water and 204-j or j
        local u=x
        local far=0.56+0.019*sin(5*u)+0.021*cos(10*u)+0.019*noise(22*u,1)
        local green=0.645-0.039*cos(5.3*u)-0.011*cos(9*u)
        local bank=0.687+0.012*cos(7*u)+noise(27*u,2)*0.008
        local y
        if row<=68 then y=far*row/68
        elseif row<=80 then y=Lerp((row-69)/11,far+0.001,green)
        elseif row<=94 then y=Lerp((row-81)/13,green+0.001,bank)
        else y=Lerp((row-95)/7,bank+0.001,0.71) end
        local pos=water and 0.71+(0.71-y)*0.29/(0.71-far*60/68) or y
        if j==144 then pos=1 end
        if water then y=y+ripple*(j-102)*0.001 end
        local glow=math.exp(-((x-0.13)^2*3+(y-0.62)^2*16))
        local t=math.Clamp((y+0.036)/0.67,0,1)
        local r,g,b=19+128*t*t+100*glow,91+123*t+22*glow,182+69*t-34*glow
        local f=noise(x*3+2,y*12+x*1.1)*0.53+noise(x*7,y*27)*0.26
            +noise(x*16,y*66)*0.13+noise(x*40,y*130)*0.08
        local cloud=math.Clamp((f-0.44)*3.13,0,0.92)*math.Clamp((y-0.14)*4.2,0.12,1)
        r,g,b=Lerp(cloud,r,251),Lerp(cloud,g,248),Lerp(cloud,b,241)
        if row>68 then
            local haze=(row-69)/11
            local shade=noise(u*15,y*5)*24+sin(21*u)*9
            r,g,b=66+62*haze+shade,119+59*haze+shade,162+44*haze+shade
        end
        if row>80 then
            local sun=math.Clamp(1-(row-81)*0.058+0.13*sin(15*u-23*y)
                +0.21*(noise(u*14,y*28)-0.5),0,1)
            r,g,b=15+166*sun^2,81+138*sun,45+20*sun
        end
        if row>94 then r,g,b=12+19*f,68+21*f,64+29*f end
        if row==102 then r,g,b=45,122,128 end
        if water then
            local wave=(noise(x*32,j*1.6)-0.5)*15+ripple*28
            r,g,b=r*0.67+18+wave,g*0.78+29+wave,b*0.82+31+wave
            if row<=68 then
                local fade=(j-136)/8
                r,g,b=r-59*fade,g-50*fade,b-35*fade
            end
        end
        return pos,math.Clamp(r,0,255),math.Clamp(g,0,255),math.Clamp(b,0,255)
    end
    local body=Mesh()
    local w,h=76,144
    local v=Vector(0,0,plane)
    local function sample(i,j)
        local x=i/w
        local y,r,g,b=sampleLake(x,j)
        v.x,v.y=(2*x-1)*29.21/25.4,(1-2*y)*52/25.4
        mesh.Position(v)
        mesh.Color(r,g,b,255)
        mesh.TexCoord(0,0,0)
        mesh.AdvanceVertex()
    end
    -- Degenerate pairs connect rows without crossing the LCD.
    mesh.Begin(body,MATERIAL_TRIANGLE_STRIP,2*(w+1)*h+2*(h-1)-2)
    for j=0,h-1 do
        if j>0 then sample(w,j-1) sample(0,j+1) end
        for i=0,w do sample(i,j+1) sample(i,j) end
    end
    mesh.End()
    return body
end

surface.CreateFont("ST.Clock",{font="Segoe UI Light",size=128,weight=200,antialias=true})
surface.CreateFont("ST.Date",{font="Segoe UI",size=30,weight=400,extended=true})
surface.CreateFont("ST.Status",{font="Segoe UI",size=19,weight=500,extended=true})
local months={"января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"}
local weekdays={"Воскресенье","Понедельник","Вторник","Среда","Четверг","Пятница","Суббота"}
local nextClock,clock,date=0,"",""
local shadow=Color(7,28,44,165)
local function lockScreen(bright)
    if RealTime()>=nextClock then
        local t=os.date("*t")
        clock=string.format("%d:%02d",t.hour,t.min)
        date=weekdays[t.wday]..", "..t.day.." "..months[t.month]
        nextClock=RealTime()+1
    end
    if bright then
        draw.SimpleText(clock,"ST.Clock",0,-315,shadow,1,1)
        draw.SimpleText(date,"ST.Date",0,-240,shadow,1,1)
        draw.SimpleText("›  Разблокировать","ST.Date",0,410,shadow,1,1)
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
    local background=display
    if wallpaper:GetBool() then
        ST.LakeMesh=ST.LakeMesh or buildLake()
        background=ST.LakeMesh
    end
    render.SetMaterial(finish)
    cam.PushModelMatrix(transform)
        body:Draw()
        -- Test against the hand and world normally. Write LCD depth only
        -- after the wallpaper, UI and damage have been composited together.
        local dark=not detailed and IsValid(owner) and owner:GetNW2String("st.damage"):sub(1,1)=="5"
        render.SetMaterial(dark and off or lcd)
        if detailed then render.OverrideDepthEnable(true,false) end
        background:Draw()
    cam.PopModelMatrix()
    if not detailed then return end
    cam.Start3D2D(screen,ang,0.004)
        lockScreen(background~=display)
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
