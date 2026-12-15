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
local function lockScreen(pitch)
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
    local caption=math.abs(pitch)>0.5 and math.Round(pitch).."°" or "›  Разблокировать"
    draw.SimpleText(caption,"ST.Date",0,408,white,1,1)
end

-- Generate the same fracture on each client without touching the global RNG.
local function fracture(hit, index)
    local seed = math.floor(hit.x*37+hit.y*101+index*337+hit.z*3)%65536
    local lines = {}
    local function rand()
        seed=(seed*25173+11749)%65536
        return seed/65536
    end
    local function segment(x,y,a,len)
        local nx=math.Clamp(x+math.cos(a)*len,-117,117)
        local ny=math.Clamp(y+math.sin(a)*len,-242,242)
        lines[#lines+1]={x,y,nx,ny}
        return nx,ny
    end
    for ray=1,12 do
        local x,y=math.Clamp(hit.x,-114,114),math.Clamp(hit.y,-235,235)
        local a=(ray+rand()*0.8)*math.pi/6
        local length=(14+hit.z*0.069)*(0.4+rand())
        for step=1,6 do
            a=a+(rand()-0.5)*0.68
            x,y=segment(x,y,a,length*(rand()+0.45))
            if math.abs(x)>=117 or math.abs(y)>=242 then break end
            if rand()>0.5 then segment(x,y,a+0.9,length*0.76) end
        end
    end
    return lines
end

local function damage(p)
    if not IsValid(p) then return end
    local n=p:GetNW2Int("st.cracks")
    if n==0 then return end
    if p:GetNW2Bool("st.lcd") then
        local x=math.Clamp(p:GetNW2Vector("st.hit1").x,-109,65)
        surface.SetDrawColor(3,3,7,246)
        surface.DrawRect(x,-204,115-x,408)
        for i=1,12 do
            surface.SetDrawColor(170+math.sin(i)*80,100+(i%3)*70,230,200)
            surface.DrawRect(x+i*i%43,-204,1+i%3,408)
        end
    end
    p.STGlass=p.STGlass or {}
    for i=1,n do
        local hit=p:GetNW2Vector("st.hit"..i)
        local cache=p.STGlass[i]
        if not cache or cache.hit~=hit or cache.model~=ST.Device.name then
            cache={hit=hit,model=ST.Device.name, lines=fracture(hit,i)}
            p.STGlass[i]=cache
        end
        surface.SetDrawColor(222,239,254,182)
        for _,v in ipairs(cache.lines) do surface.DrawLine(v[1],v[2],v[3],v[4]) end
        draw.RoundedBox(4,math.Clamp(hit.x,-114,114)-4,math.Clamp(hit.y,-235,235)-4,8,8,white)
    end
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
        render.SetMaterial(lcd)
        if detailed then render.OverrideDepthEnable(true,false) end
        display:Draw()
    cam.PopModelMatrix()
    if not detailed then return end
    cam.Start3D2D(screen,ang,0.004)
        lockScreen(pitch)
    cam.End3D2D()
    if IsValid(owner) and owner:GetNW2Int("st.cracks")>0 then
        cam.Start3D2D(screen+ang:Up()*0.006,ang,0.01)
            damage(owner)
        cam.End3D2D()
    end
    render.OverrideDepthEnable(false,false)
    render.OverrideColorWriteEnable(true,false)
    render.SetMaterial(lcd)
    cam.PushModelMatrix(transform)
        display:Draw()
    cam.PopModelMatrix()
    render.OverrideColorWriteEnable(false,true)
end
