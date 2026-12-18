local ST=SmashTube
local D=ST.Screen
local abs,min,max,sin,cos=math.abs,math.min,math.max,math.sin,math.cos
local tau=math.pi*2
local clamp=math.Clamp
local layer=CreateMaterial("st_six_fracture_v1","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$vertexcolor"]="1",
    ["$vertexalpha"]="1",["$translucent"]="1",["$nocull"]="1",["$model"]="1"
})
local plane=ST.Device.half.z
local function randomFor(site,pass)
    local seed=(site.x*613+site.y*1993+pass*9973+331)%65536
    return function()
        seed=(seed*25173+11749)%65536
        return seed/65536
    end
end

-- Upload cached triangles only when the screen snapshot changes.
local function add(t,x,y,r,g,b,a)
    local n=#t
    t[n+1],t[n+2],t[n+3],t[n+4],t[n+5],t[n+6]=x,y,r,g,b,a
end
local function bake(t,z)
    if #t==0 then return end
    local result=Mesh()
    local v=Vector(0,0,plane+z)
    mesh.Begin(result,MATERIAL_TRIANGLES,#t/18)
    for i=1,#t,6 do
        v.x,v.y=t[i]*0.01,-t[i+1]*0.01
        mesh.Position(v)
        mesh.Color(t[i+2],t[i+3],t[i+4],clamp(t[i+5],0,255))
        mesh.TexCoord(0,0,0)
        mesh.AdvanceVertex()
    end
    mesh.End()
    return result
end
local function quad(t,x,y,u,v,a,b,c,d,r,g,blue,opacity)
    add(t,x,y,r,g,blue,opacity)
    add(t,u,v,r,g,blue,opacity)
    add(t,a,b,r,g,blue,opacity)
    add(t,x,y,r,g,blue,opacity)
    add(t,a,b,r,g,blue,opacity)
    add(t,c,d,r,g,blue,opacity)
end

-- Fissures have a dark lip and a reflecting bevel. Batch bevels with similar
-- slopes together so wrist motion can light them without rebuilding geometry.
local bands=7
local glint={}
for j=1,bands do
    glint[j]=CreateMaterial("st_six_bevel_"..j,"UnlitGeneric",{
        ["$basetexture"]="models/debug/debugwhite",["$vertexcolor"]="1",
        ["$vertexalpha"]="1",["$translucent"]="1",["$nocull"]="1",["$model"]="1"
    })
end
local function newSheet()
    return {data={},mesh={}}
end
local function flush(sheet)
    if #sheet.data==0 then return end
    sheet.mesh[#sheet.mesh+1]=bake(sheet.data,0.009)
    sheet.data={}
end
local function buffer(sheet)
    if #sheet.data>24500*6 then flush(sheet) end
    return sheet.data
end

local function bevel(t,x,y,u,v,a,b,r,g,blue,start,finish)
    add(t,x,y,r,g,blue,start)
    add(t,u,v,r,g,blue,finish)
    add(t,u+a,v+b,r,g,blue,0)
    add(t,x,y,r,g,blue,start)
    add(t,u+a,v+b,r,g,blue,0)
    add(t,x+a,y+b,r,g,blue,0)
end

local function glass(graph,prev)
    local sheets={newSheet()}
    for j=1,bands do sheets[j+1]=newSheet() end
    local function light(angle)
        return sheets[2+math.floor((angle/math.pi%1)*bands)]
    end
    -- Completed blocks of bevels are immutable even if a later fracture
    -- ends on one of them. Transfer ownership and rebuild just the tail.
    local start=1
    if prev then
        start=prev.firstLoose
        for i,s in ipairs(prev) do
            for j=1,s.fixed do sheets[i].mesh[j]=s.mesh[j] end
            for j=#s.mesh,s.fixed+1,-1 do s.mesh[j]:Destroy() end
            s.mesh={}
        end
    end
    local function freeze(nextLine)
        sheets.firstLoose=nextLine
        for _,s in ipairs(sheets) do flush(s) s.fixed=#s.mesh end
    end
    freeze(start)
    for i=start,#graph.lines do
        local l=graph.lines[i]
        local x,y,u,v,w,shine=l[1],l[2],l[3],l[4],l[5],l[6]
        local dx,dy=u-x,v-y
        -- Thin branches need coverage across a pixel even at arm's length.
        -- Reduce opacity with width to keep their apparent weight.
        local tail=l[8] or w
        local coverage=max(0.94,(w+tail)*0.41)
        local k0=min(1,w*shine/coverage)
        local k1=min(1,tail*shine/coverage)
        local scale=coverage/math.sqrt(dx*dx+dy*dy)
        local a,b=-dy*scale,dx*scale
        -- A thin opaque seam cuts light from the backlit pixels. The
        -- much fainter specular edge sits to one side of that seam.
        local t=buffer(sheets[1])
        bevel(t,x,y,u,v,-a*1.38,-b*1.38,1,3,7,253*k0,253*k1)
        bevel(t,x,y,u,v,a*1.13,b*1.13,3,7,13,241*k0,241*k1)
        local f=buffer(light(l[7]))
        bevel(f,x+a*0.42,y+b*0.42,u+a*0.42,v+b*0.42,a*1.09,b*1.09,209,234,248,207*k0,207*k1)
        bevel(f,x+a*0.42,y+b*0.42,u+a*0.42,v+b*0.42,-a*0.73,-b*0.73,145,174,191,133*k0,133*k1)
        -- Local flaking where the crack opens. Avoid a uniform-width stroke.
        if w>0.82 and k0>k1*1.23 then
            add(t,x,y,3,7,12,182*k0)
            add(t,x+dx*0.47-a*1.51,y+dy*0.47-b*1.51,7,12,19,164*k0)
            add(t,u,v,3,7,12,40*k1)
        end
        if i%640==0 then freeze(i+1) end
    end
    ST.Glass.Facets(graph,function(x,y,a,b,c,d,angle,alpha)
        local t=buffer(light(angle))
        add(t,x,y,163,189,217,alpha*0.32)
        add(t,a,b,175,195,222,alpha*0.44)
        add(t,c,d,175,195,222,alpha*0.44)
    end)
    for _,c in ipairs(graph.chips) do
        local t=buffer(c[9] and light(c[9]) or sheets[1])
        local a,q=c[8],c[7]
        if q>100 then a=a*0.4 end
        add(t,c[1],c[2],q,q+4,q+11,a)
        add(t,c[3],c[4],q,q+4,q+11,a*0.55)
        add(t,c[5],c[6],q,q+4,q+11,a*0.89)
    end
    for _,s in ipairs(sheets) do flush(s) end
    return sheets
end

local function drawGlass(sheets,dir,ang,gain,stage)
    local x,y=dir:Dot(ang:Forward()),dir:Dot(ang:Right())
    local t=x*5.3+y*3.7+ang:Up().z*1.1+0.25
    -- Raised edges reflect ambient light most strongly at a grazing angle.
    local edge=min(1,(x*x+y*y)*2.1)
    local dark=stage==5 and 1 or stage==4 and 0.62 or 0
    local level=(0.12+gain*0.88)*(0.125+dark*0.56+edge*0.81)
    for i,s in ipairs(sheets) do
        if i>1 then
            local mat=glint[i-1]
            local tilt=t-(i-1.5)*tau/bands
            local shine=(0.5+cos(tilt)*0.5)^9
            mat:SetFloat("$alpha",min(1,level*(0.19+0.92*shine)))
            render.SetMaterial(mat)
        end
        for _,m in ipairs(s.mesh) do m:Draw() end
    end
end

local W,H=29.21/0.254,52/0.254
local function rect(t,x,y,w,h,r,g,b,a)
    local x1,x2=clamp(x,-W,W),clamp(x+w,-W,W)
    local y1,y2=clamp(y,-H,H),clamp(y+h,-H,H)
    if x2>x1 and y2>y1 then
        quad(t,x1,y1,x2,y1,x2,y2,x1,y2,r,g,b,a)
    end
end

-- Irregular ink pools with a thin chromatic boundary. Clamped coordinates
-- prevent colour from leaking onto the bezel even at a corner.
local function pool(t,x,y,w,h,rand)
    local phase=rand()*tau
    local prevX,prevY
    local shape={}
    for i=1,46 do
        local a=i*tau/46
        local r=1+0.081*sin(3*a+phase)+0.052*cos(7*a+phase)+rand()*0.15
        shape[i]={r*cos(a)*w,r*sin(a)*h}
    end
    for _,band in ipairs({{1.16,71,41,92,55},{1.09,16,24,45,158},
        {1.035,9,16,22,222},{1,2,4,7,255}}) do
        for i=0,#shape do
            local pt=shape[1+i%#shape]
            local u=clamp(x+pt[1]*band[1],-W,W)
            local v=clamp(y+pt[2]*band[1],-H,H)
            if i>0 then
                add(t,x,y,4,3,10,band[5])
                add(t,prevX,prevY,band[2],band[3],band[4],band[5])
                add(t,u,v,band[2],band[3],band[4],band[5])
            end
            prevX,prevY=u,v
        end
    end
end
local shades={{78,243,235},{255,130,165},{209,238,255},{55,76,180},{188,88,242},{112,250,151}}
-- Keep row faults local to the damaged driver. Overlapping failures absorb
-- light and leave healthy pixels outside the damaged region unchanged.
local function rows(t,site,stage)
    local rand=randomFor(site,14)
    local split=clamp(site.y,-H+16,H-16)
    local left=site.x<0
    local x=clamp(site.x,-W+5,W-5)
    local reach=(left and W-x or W+x)*(0.24+rand()*0.55)
    local x0,x1=left and -W or x-reach,left and x+reach or W
    local y0,y1=-H,split
    if split>0 then y0,y1=split,H end
    rect(t,x0,y0,x1-x0,y1-y0,3,4,11,stage==4 and 189 or 109)
    local hue=shades[1+math.floor(rand()*#shades)]
    for i=1,5+stage do
        local y=split+(rand()-0.5)*rand()*42
        local h=0.42+rand()*0.83
        if i%3==0 then
            rect(t,x0,y,x1-x0,h,hue[1],hue[2],hue[3],29+rand()*69)
        else
            rect(t,x0,y,x1-x0,h,1,1,6,78+rand()*124)
        end
    end
end
local function columns(t,site,stage)
    local rand=randomFor(site,8)
    local x=clamp(site.x,-W+5,W-5)
    local y=clamp(site.y,-H+9,H-9)
    local dir=x<0 and 1 or -1
    local width=(stage==2 and 10 or stage==3 and 28 or 52)*(0.81+rand()*0.38)
    local start=x-dir*7
    local finish=x+dir*width
    rect(t,min(start,finish),-H,width+7,H*2,3,4,10,stage==2 and 195 or 252)
    for i=1,stage*3 do
        local cell=shades[1+math.floor(rand()*#shades)]
        local col=x+(rand()^2*(width+14)-8)*dir
        local a,b=-H,H
        if i%3==0 then
            if y<0 then a=y else b=y end
        end
        local intensity=i==1 and 204 or 55+rand()*113
        rect(t,col,a,0.42+rand()*0.86,b-a,cell[1],cell[2],cell[3],intensity)
    end
end
local function panel(s)
    local t={}
    local stage=s.panel
    if stage==0 then return end
    if stage==5 then
        rect(t,-W,-H,2*W,2*H,5,6,10,255)
    else
        if stage==4 then
            -- A faint remnant of the lock screen survives in healthy columns.
            rect(t,-W,-H,2*W,2*H,1,2,5,157)
        end
        if stage>=3 then
            for _,site in ipairs(s.sites) do
                if site.lcd>0 then rows(t,site,stage) end
            end
        end
        if stage>=2 then
            for _,site in ipairs(s.sites) do
                if site.lcd>0 then columns(t,site,stage) end
            end
        end
        for _,site in ipairs(s.sites) do
            if site.lcd>0 then
                local x=clamp(site.x,-W+6,W-6)
                local y=clamp(site.y,-H+9,H-9)
                local rand=randomFor(site,10)
                local size=2.6+site.lcd*3.1+(stage-1)*3.9
                pool(t,x,y,size,size*(0.6+rand()*0.68),rand)
                local u,v=x+(rand()-0.5)*size*2.7,y+(rand()-0.5)*size*2.65
                pool(t,clamp(u,-W,W),clamp(v,-H,H),size*0.26,size*0.18,rand)
            end
        end
    end
    return bake(t,0.001)
end

local function destroy(c)
    if c.panel then c.panel:Destroy() end
    if c.glass then
        for _,s in ipairs(c.glass) do
            for _,m in ipairs(s.mesh) do m:Destroy() end
        end
    end
end
if ST.ClearScreenCache then ST.ClearScreenCache() end
local cache={}
function ST.ClearScreenCache()
    for k,c in pairs(cache) do destroy(c) cache[k]=nil end
end
hook.Add("EntityRemoved","ST.FreeScreen",function(ent)
    if cache[ent] then destroy(cache[ent]) cache[ent]=nil end
end)
local function refresh(p,raw)
    local old=cache[p]
    if old and old.raw==raw then return old end
    local s=D.Decode(raw)
    local c={raw=raw,panel=panel(s),stage=s.panel}
    if #s.history>0 then
        local graph=old and old.graph
        if graph and graph.history==s.history and ST.Glass.Extends(s,graph) then
            c.graph,c.glass=graph,old.glass
            old.glass=nil
        else
            c.graph=ST.Glass.Build(s,graph)
            c.glass=glass(c.graph,graph==c.graph and old.glass or nil)
        end
    end
    if old then destroy(old) end
    cache[p]=c
    return c
end

-- A soft reflection moves in screen space as the wrist turns. Keep it
-- above dead pixels, but below the fracture highlights. Only draw up close.
local cover={}
for i=0,58 do
    local y=i<18 and -261+2*i or i>40 and 261-2*(58-i) or (i-29)*20.5
    local r=max(0,abs(y)-229)
    local x=89+math.sqrt(32^2-r*r)
    cover[i]={Vector(-x*0.01,-y*0.01,plane+0.008),Vector(x*0.01,-y*0.01,plane+0.008)}
end
local function sheen(dir,ang,gain)
    local tilt=dir:Dot(ang:Forward())
    local pitch=dir:Dot(ang:Right())
    local center=7+12*tilt-13*pitch+ang:Up().z*4
    local strength=(0.10+0.23*gain)*(1+2.6*(1-dir:Dot(ang:Up())))
    mesh.Begin(MATERIAL_TRIANGLE_STRIP,116)
    for i=0,58 do
        local y=13-cover[i][1].y*5
        for j=1,2 do
            local d=(y-center+(j-1.5)*5)
            local fade=max(0,1-abs(d)*0.13)
            local a=(4+max(0,17-y)*0.72+fade*fade*21)*strength
            mesh.Position(cover[i][j])
            mesh.Color(173,205,232,a)
            mesh.TexCoord(0,0,0)
            mesh.AdvanceVertex()
        end
    end
    mesh.End()
end

function ST.DrawScreenDamage(p,model,pos,ang,gain)
    local raw=IsValid(p) and p:GetNW2String("st.damage") or ""
    local c
    if raw~="" or cache[p] then c=refresh(p,raw) end
    render.SetMaterial(layer)
    cam.PushModelMatrix(model)
        if c and c.panel then c.panel:Draw() end
        local dir=EyePos()-pos
        local near=dir:LengthSqr()<40^2
        dir:Normalize()
        if near then sheen(dir,ang,gain) end
        if c and c.glass then drawGlass(c.glass,dir,ang,gain,c.stage) end
    cam.PopModelMatrix()
end

-- Lightweight flecks only. The actual damage lives in the screen snapshot.
net.Receive("SmashTube.GlassChips",function()
    local point,normal,count=net.ReadVector(),net.ReadNormal(),net.ReadUInt(4)
    if EyePos():DistToSqr(point)>360^2 then return end
    local source=point+normal*0.28
    local emitter=ParticleEmitter(source)
    if not emitter then return end
    local gravity=physenv.GetGravity()
    for i=1,count do
        local part=emitter:Add("effects/fleck_glass"..math.random(1,3),source)
        if part then
            local dir=VectorRand()
            local lateral=dir-normal*dir:Dot(normal)
            local size=math.Rand(0.055,0.155)
            part:SetVelocity(lateral*math.Rand(24,78)+normal*math.Rand(14,46))
            part:SetGravity(gravity)
            part:SetDieTime(math.Rand(0.38,0.92))
            part:SetStartAlpha(228)
            part:SetEndAlpha(0)
            part:SetStartSize(size)
            part:SetEndSize(size*0.78)
            part:SetRoll(math.Rand(-3,3))
            part:SetRollDelta(math.Rand(-18,18))
            part:SetColor(192,210,222)
            part:SetCollide(true)
            part:SetBounce(0.27)
        end
    end
    emitter:Finish()
end)
