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

-- Cache triangles, not 3D2D calls per crack per frame. Use a separate mesh
-- per contact, so growing a chip leaves every other site untouched.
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

-- Dimensions match build.py. The black border is still glass. Leave the
-- button, earpiece and the rounded corners outside the fracture field.
local function glassAt(x,y)
    local a,b=abs(x),abs(y)
    if a>120 or b>260 or max(0,a-89)^2+max(0,b-229)^2>31^2 then return false end
    if y>212 and x*x+(y-239)^2<23^2 then return false end
    if y< -225 then
        if a<23 and abs(y+237)<4 then return false end
        if (x+41)^2+(y+237)^2<6^2 or x*x+(y+253)^2<5^2 then return false end
    end
    return true
end

local function glass(site)
    if site.glass==0 then return end
    local t={}
    local cx,cy=clamp(site.x,-119,119),clamp(site.y,-259,259)
    -- A hit on a cutout propagates from its nearest rim.
    if not glassAt(cx,cy) then
        local sign=cy>0 and -1 or 1
        while not glassAt(cx,cy) do cy=cy+sign end
    end
    -- Fade both lips at sub-pixel widths instead of alternating between
    -- invisible and a solid white pixel when the hand moves.
    local function lip(x,y,u,v,a,b,r,g,blue,opacity)
        add(t,x,y,r,g,blue,opacity)
        add(t,u,v,r,g,blue,opacity)
        add(t,u+a,v+b,r,g,blue,0)
        add(t,x,y,r,g,blue,opacity)
        add(t,u+a,v+b,r,g,blue,0)
        add(t,x+a,y+b,r,g,blue,0)
    end
    local function fissure(x,y,u,v,w,alpha)
        local dx,dy=u-x,v-y
        local len=math.sqrt(dx*dx+dy*dy)
        if len<0.08 then return end
        local a,b=-dy*w/len,dx*w/len
        -- One edge catches the light while the opposite lip darkens the LCD.
        lip(x-a*0.28,y-b*0.28,u-a*0.28,v-b*0.28,-a*1.65,-b*1.65,5,10,19,alpha)
        lip(x-a*0.42,y-b*0.42,u-a*0.42,v-b*0.42,a*1.63,b*1.63,224,240,255,alpha)
        lip(x-a*0.42,y-b*0.42,u-a*0.42,v-b*0.42,-a*0.84,-b*0.84,193,213,241,alpha*0.65)
    end
    for tier=1,site.glass do
        local rand=randomFor(site,tier)
        local function grow(x,y,angle,distance,width,side)
            local length=distance
            local curve=(rand()-0.5)*0.072
            local split=rand()*0.45+0.12
            local splinter=false
            while length>0.5 do
                local step=min(length,side and 2+rand()*5 or 4+rand()*9)
                local dir=angle+(rand()-0.5)*0.32
                local dx,dy=cos(dir)*step,sin(dir)*step
                local u,v=x+dx,y+dy
                local stop=false
                if abs(y)>206 or abs(v)>206 or abs(u)>116 then
                    for k=1,math.ceil(step) do
                        local q=k/math.ceil(step)
                        if not glassAt(x+dx*q,y+dy*q) then
                            stop=true
                            u,v=x+dx*(k-1)/math.ceil(step),y+dy*(k-1)/math.ceil(step)
                            break
                        end
                    end
                end
                local f=length/distance
                local w=width*(0.59+f*0.39)
                fissure(x,y,u,v,w,(64+rand()*136)*(0.52+f*0.48))
                if stop then break end
                if not side and not splinter and 1-f>=split then
                    splinter=true
                    grow(u,v,angle+(rand()<0.5 and -1 or 1)*(0.29+rand()*0.68),
                        length*(0.14+rand()*0.58),width*0.74,true)
                end
                if not side and rand()<0.095 then
                    grow(u,v,angle+(rand()<0.5 and -1 or 1)*(0.65+rand()*0.69),
                        8+rand()*22,width*0.68,true)
                end
                if not side and rand()<0.19 then
                    angle=angle+(rand()-0.5)*0.80
                    curve=curve*-0.7
                end
                angle=angle+curve
                x,y,length=u,v,length-step
            end
        end
        -- Short pulverised chips around the focus, then a small number of
        -- much longer stress paths. Seed each tier independently.
        local rays=6+math.floor(rand()*5)
        local bias=math.atan2(-cy,-cx)
        for i=1,rays do
            local angle=bias+tau*((i-1)+(rand()-0.5)*0.75)/rays
            local dist=11+rand()^2*62
            if i==1 or (i==2 and tier>1) or rand()<0.14 then
                dist=(62+tier*57)*(0.57+rand()*0.92)
            end
            grow(cx,cy,angle,dist,1.04+rand()*0.53,false)
        end
        -- Shallow, chipped fans along the bezel at the point of impact.
        if abs(cx)>86 or abs(cy)>204 then
            for i=1,4 do
                grow(cx,cy,bias+(rand()-0.5)*2.8,14+rand()*tier*14,0.82+rand()*0.58,true)
            end
        end
        for i=1,4+tier do
            local angle=rand()*tau
            local radius=3+(7+tier*8)*rand()
            local x,y=cx+cos(angle)*radius,cy+sin(angle)*radius
            for j=1,3+math.floor(rand()*5) do
                angle=angle+0.19+rand()*0.39
                radius=radius*(0.86+rand()*0.27)
                local u,v=cx+radius*cos(angle),cy+radius*sin(angle)
                if glassAt(x,y) and glassAt(u,v) and glassAt((x+u)*0.5,(y+v)*0.5) then
                    fissure(x,y,u,v,0.56+rand()*0.6,70+rand()*119)
                end
                x,y=u,v
            end
        end
        for i=1,28+tier*10 do
            local a,r=rand()*tau,rand()^2*(8+tier*4)
            local x,y=cx+r*cos(a),cy+r*sin(a)
            local length=0.95+rand()*5.6
            local u,v=x+length*cos(a),y+length*sin(a)
            local j,k=x-sin(a)*length*0.62,y+cos(a)*length*0.62
            if glassAt(x,y) and glassAt(u,v) and glassAt(j,k) then
                local bright=rand()<0.32 and 22 or 222
                add(t,x,y,bright,bright+5,bright+13,60+rand()*155)
                add(t,u,v,bright,bright+5,bright+13,42)
                add(t,j,k,bright,bright+5,bright+13,140)
            end
        end
    end
    return bake(t,0.003)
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
        local r=1+0.12*sin(3*a+phase)+0.085*cos(7*a+phase)+rand()*0.10
        shape[i]={r*cos(a)*w,r*sin(a)*h}
    end
    for _,band in ipairs({{1.24,143,41,173,68},{1.13,32,14,78,194},
        {1.06,50,24,64,210},{1,4,3,10,255}}) do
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
local function columns(t,site,stage)
    local rand=randomFor(site,8)
    local x=clamp(site.x,-W+5,W-5)
    local y=clamp(site.y,-H+9,H-9)
    local dir=x<0 and 1 or -1
    local width=stage==2 and 12 or stage==3 and 36 or 64
    local start=x-dir*7
    local finish=x+dir*width
    rect(t,min(start,finish),-H,width+7,H*2,3,4,13,stage==2 and 204 or 255)
    for i=1,stage*5 do
        local cell=shades[1+math.floor(rand()*#shades)]
        local col=x+(rand()^2*(width+14)-8)*dir
        local a,b=-H,H
        if i%3==0 then
            if y<0 then a=y else b=y end
        end
        rect(t,col,a,0.42+rand()*1.35,b-a,cell[1],cell[2],cell[3],94+rand()*154)
    end
    if stage>=3 then
        local split=clamp(y,-H+42,H-42)
        local a,b=-H,split
        if y>0 then a,b=split,H end
        rect(t,-W,a,W*2,b-a,114,169,231,96)
        for i=1,18 do
            rect(t,-W,split+(rand()-0.5)*56,W*2,0.6+rand()*2,204,238,255,36+rand()*114)
        end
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
            rect(t,-W,-H,2*W,2*H,151,179,213,218)
            for i=0,100 do
                rect(t,-W,i*4-H,2*W,1.3,50,29,60,74)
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
                local size=6+site.lcd*6+stage*3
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
    for _,m in pairs(c.glass) do m:Destroy() end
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
    local c={raw=raw,state=s,glass={},panel=panel(s)}
    for i,v in ipairs(s.sites) do
        local prev=old and old.state.sites[i]
        if prev and v.x==prev.x and v.y==prev.y and prev.glass==v.glass then
            c.glass[i]=old.glass[i]
            old.glass[i]=nil
        else
            c.glass[i]=glass(v)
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
    cover[i]={Vector(-x*0.01,-y*0.01,plane+0.002),Vector(x*0.01,-y*0.01,plane+0.002)}
end
local function sheen(dir,ang,gain)
    local tilt=dir:Dot(ang:Forward())
    local pitch=dir:Dot(ang:Right())
    local center=7+12*tilt-13*pitch+ang:Up().z*4
    local strength=(0.20+0.38*gain)*(1+2.25*(1-dir:Dot(ang:Up())))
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
        if dir:LengthSqr()<40^2 then
            dir:Normalize()
            sheen(dir,ang,gain)
        end
        if c then
            for i=1,#c.state.sites do
                if c.glass[i] then c.glass[i]:Draw() end
            end
        end
    cam.PopModelMatrix()
end
