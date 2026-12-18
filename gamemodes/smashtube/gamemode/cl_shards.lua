-- Detached pieces use the exact outline left in the cover. The server owns
-- that damage, but each nearby client simulates the short flight locally.
local shards={}
local name="ST.GlassShards"
local material=CreateMaterial("st_six_shards","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$vertexcolor"]="1",
    ["$vertexalpha"]="1",["$translucent"]="1",["$nocull"]="1"
})
local function stop()
    hook.Remove("Think",name)
    hook.Remove("PostDrawTranslucentRenderables",name)
end
stop() -- Lua refresh

local function step(s,dt,gravity)
    local dest=s.pos+(s.vel+gravity*(dt*0.5))*dt
    local tr=util.TraceLine({start=s.pos,endpos=dest,mask=MASK_SOLID_BRUSHONLY})
    if tr.StartSolid or tr.HitSky then s.expires=0 return end
    local elapsed=dt*tr.Fraction
    s.ang:RotateAroundAxis(s.axis,elapsed*s.spin)
    s.vel=s.vel+gravity*elapsed
    s.pos=dest
    if not tr.Hit then return end
    local n=tr.HitNormal
    local speed=s.vel:Dot(n)
    local slide=s.vel-n*speed
    if n.z>0.54 and math.abs(speed)<36 and slide:LengthSqr()<35^2 then
        -- Lie flush against the surface, allowing for half the glass thickness.
        s.pos=tr.HitPos+n*0.014
        s.ang=n:Angle():Right():AngleEx(n)
        s.ang:RotateAroundAxis(n,s.rolling)
        s.vel=vector_origin
        s.rest=true
    else
        s.pos=tr.HitPos+n*0.035
        s.vel=slide*0.55-n*(speed*0.30)
        s.spin=s.spin*-0.51
    end
end

local function update()
    local now,gravity=CurTime(),physenv.GetGravity()
    for i=#shards,1,-1 do
        local s=shards[i]
        local dt=math.min(now-s.last,0.10)
        s.last=now
        while dt>0 and not s.rest and now<s.expires do
            local h=math.min(dt,1/60)
            step(s,h,gravity)
            dt=dt-h
        end
        if now>=s.expires then table.remove(shards,i) end
    end
    if #shards==0 then stop() end
end

local function vertex(v,c,a)
    mesh.Position(v)
    mesh.Color(c,c+11,c+18,a)
    mesh.TexCoord(0,0,0)
    mesh.AdvanceVertex()
end
local function draw(depth,sky,sky3d)
    if depth or sky or sky3d then return end
    local now,eye,count=CurTime(),EyePos(),0
    for _,s in ipairs(shards) do count=count+4*#s.poly-4 end
    render.SetMaterial(material)
    mesh.Begin(MATERIAL_TRIANGLES,count)
    for _,s in ipairs(shards) do
        local fade=math.Clamp((s.expires-now)*1.6,0,1)
        local up=s.ang:Up()
        local view=(eye-s.pos):GetNormalized()
        local dot=view:Dot(up)
        local half=up*(dot<0 and -0.011 or 0.011)
        local reflection=2*dot*up.z-view.z
        local flash=math.max(0,1-math.abs(reflection-0.64)*3)^3
        local c=69+flash*149+math.max(0,reflection)*18
        local alpha=(53+flash*115+69*(1-math.abs(dot))^3)*fade
        local poly=s.poly
        for _,p in ipairs(poly) do
            local v=Vector(p.x,p.y,0)
            v:Rotate(s.ang)
            v:Add(s.pos)
            p.top,p.base=v+half,v-half
        end
        for i=3,#poly do
            vertex(poly[1].base,15,51*fade)
            vertex(poly[i-1].base,15,51*fade)
            vertex(poly[i].base,15,51*fade)
        end
        local a=poly[#poly]
        for _,b in ipairs(poly) do
            local rim=up:Cross((b.top-a.top):GetNormalized())
            local q=52+181*math.abs(rim:Dot(view))^3
            local opacity=222*fade
            vertex(a.top,q,opacity) vertex(b.top,q,opacity) vertex(b.base,q,opacity)
            vertex(a.top,q,opacity) vertex(b.base,q,opacity) vertex(a.base,q,opacity)
            a=b
        end
        for i=3,#poly do
            vertex(poly[1].top,c,alpha)
            vertex(poly[i-1].top,c,alpha)
            vertex(poly[i].top,c,alpha)
        end
    end
    mesh.End()
end

function SmashTube.ThrowGlassShard(point,normal,poly,force)
    if #poly<3 then return end
    local cx,cy=0,0
    for _,p in ipairs(poly) do cx,cy=cx+p[1],cy+p[2] end
    local verts={}
    for i,p in ipairs(poly) do
        verts[i]={x=(p[1]-cx/#poly)*0.01,y=(cy/#poly-p[2])*0.01}
    end
    local now=CurTime()
    local angle=normal:Angle()
    angle:RotateAroundAxis(normal,math.Rand(0,360))
    local vel=angle:Right()*math.Rand(29,73)+normal*math.Rand(36,69)
    local s={pos=point+normal*0.16,vel=vel*(0.52+0.48*force),poly=verts,
        ang=angle,axis=VectorRand():GetNormalized(),spin=math.Rand(680,1950),
        rolling=math.Rand(0,360),last=now,expires=now+math.Rand(3.8,5.5)}
    if #shards==0 then
        hook.Add("Think",name,update)
        hook.Add("PostDrawTranslucentRenderables",name,draw)
    elseif #shards>=32 then
        table.remove(shards,1)
    end
    shards[#shards+1]=s
    return s
end
