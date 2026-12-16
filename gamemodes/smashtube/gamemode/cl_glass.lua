-- Shared coordinates with the display mesh: 1 step = 0.254 mm, +Y down.
-- Only the impact sequence crosses the network. All clients replay the same
-- cracks, including when a phone enters view for the first time after a hit.
local G={}
SmashTube.Glass=G
local min,max,abs,cos,sin,floor=math.min,math.max,math.abs,math.cos,math.sin,math.floor
local tau=2*math.pi
local maxLines,maxChips=4800,2300
local function random(seed)
    local n=seed%2147483646+1
    return function()
        n=(n*48271)%2147483647
        return n/2147483647
    end
end

-- The bezel is covered by the same glass as the active LCD.
local function inside(x,y)
    local a,b=abs(x),abs(y)
    if a>120 or b>260 or max(0,a-89)^2+max(0,b-229)^2>31^2 then return false end
    if y>212 and x*x+(y-239)^2<23^2 then return false end
    if y< -225 then
        if a<23 and abs(y+237)<4 then return false end
        if (x+41)^2+(y+237)^2<6^2 or x*x+(y+253)^2<5^2 then return false end
    end
    return true
end
G.Inside=inside

-- Preserve T junctions so the renderer can find the boundaries of small
-- pieces of glass. Splitting a line here never changes the original bevel.
local function cut(line,t)
    if t<0.00001 or t>0.99999 then return end
    line.cuts=line.cuts or {}
    line.cuts[#line.cuts+1]=t
end

-- Clip a proposed segment to the first free edge. A spatial grid keeps
-- intersection tests local even when several impacts share the same pane.
local function segment(g,x,y,u,v,width,shine,face)
    local dx,dy=u-x,v-y
    local x0,x1=floor(min(x,u)/14),floor(max(x,u)/14)
    local y0,y1=floor(min(y,v)/14),floor(max(y,v)/14)
    local last,stop=1,false
    local contact,along
    if abs(x)>104 or abs(y)>198 or abs(u)>104 or abs(v)>198 then
        local count=math.ceil(max(abs(dx),abs(dy))*0.7)
        for k=1,count do
            local q=k/count
            if not inside(x+dx*q,y+dy*q) then
                local lo,hi=(k-1)/count,q
                for _=1,5 do
                    local mid=(lo+hi)*0.5
                    if inside(x+dx*mid,y+dy*mid) then lo=mid else hi=mid end
                end
                last,stop=lo,true
                break
            end
        end
    end
    for i=x0,x1 do
        for j=y0,y1 do
            local cell=g.grid[i+j*64]
            if cell then
                for k=1,#cell do
                    local l=cell[k]
                    local a,b=l[3]-l[1],l[4]-l[2]
                    local det=dx*b-dy*a
                    if abs(det)>0.00001 then
                        local rx,ry=l[1]-x,l[2]-y
                        local t=(rx*b-ry*a)/det
                        if t>0.0001 and t<last then
                            local s=(rx*dy-ry*dx)/det
                            if s>=-0.00001 and s<=1.00001 then
                                last,stop=t,true
                                contact,along=l,s
                            end
                        end
                    end
                end
            end
        end
    end
    if last*last*(dx*dx+dy*dy)<0.015 or #g.lines>=maxLines then return nil,true end
    if contact then cut(contact,along) end
    local line={x,y,x+last*dx,y+last*dy,width,shine,face}
    g.lines[#g.lines+1]=line
    for i=x0,x1 do
        for j=y0,y1 do
            local id=i+j*64
            local cell=g.grid[id]
            if not cell then cell={} g.grid[id]=cell end
            cell[#cell+1]=line
        end
    end
    return line,stop
end

-- Chips cling to the laminate. A chipped edge has a dark bed and several
-- tilted faces that do not all catch a reflection at the same time.
local function chip(g,x,y,a,b,c,d,light,alpha,face)
    if #g.chips>=maxChips then return end
    if inside(x,y) and inside(a,b) and inside(c,d)
        and inside((x+a)*0.5,(y+b)*0.5) and inside((a+c)*0.5,(b+d)*0.5)
        and inside((x+c)*0.5,(y+d)*0.5) then
        g.chips[#g.chips+1]={x,y,a,b,c,d,light,alpha,face}
    end
end

local function grow(g,site,id,index)
    local hub=g.hubs[id]
    local rand=random(g.seed*5903+index*9151+site.x*557+site.y*311)
    local function sign() return rand()<0.5 and -1 or 1 end
    if not hub then
        local cx,cy=math.Clamp(site.x,-119,119),math.Clamp(site.y,-259,259)
        while not inside(cx,cy) do cy=cy+(cy>0 and -1 or 1) end
        local edgeX,edgeY=abs(cx)>96,abs(cy)>232
        local normalX=edgeX and (cx<0 and 1 or -1) or 0
        local normalY=edgeY and (cy<0 and 1 or -1) or 0
        local spread=edgeX and edgeY and 1.72 or (edgeX or edgeY) and 2.93 or tau
        local angle=spread==tau and rand()*tau or math.atan2(normalY,normalX)
        hub={x=cx,y=cy,srcX=site.x,srcY=site.y,tier=0,spread=spread,angle=angle,tips={},trunks={}}
        g.hubs[id]=hub
    end
    hub.tier=hub.tier+1
    local tier=hub.tier
    local edge=hub.spread<tau
    local cx,cy=hub.x,hub.y
    local function direction(q) return hub.angle+hub.spread*(q-0.5) end
    local branches={}
    -- Long, slightly curved stress paths. Each fork starts exactly on a
    -- parent segment. Unfinished tips can open further on the next impact.
    local function path(x,y,a,length,width,depth)
        local remaining=length
        local bend=(rand()-0.5)*0.009
        local split=10+rand()*26
        local shade=0.66+rand()*0.43
        local slope=(rand()-0.5)*1.25
        while remaining>0.55 and #g.lines<maxLines do
            local step=min(remaining,depth==0 and 4+rand()*9 or 2.5+rand()*5.4)
            local theta=a+(rand()-0.5)*(depth==0 and 0.21 or 0.32)
            local u,v=x+cos(theta)*step,y+sin(theta)*step
            local taper=0.56+0.44*min(1,remaining/42)
            local w=width*taper*(0.89+0.19*rand())
            local line,stop=segment(g,x,y,u,v,w,shade*(0.79+rand()*0.33),
                theta+slope+(rand()-0.5)*0.34)
            if not line then return end
            if depth==0 then hub.trunks[#hub.trunks+1]=line end
            if stop then return end
            remaining=remaining-step
            split=split-step
            if split<0 and depth<2 and remaining>9 then
                local side=sign()
                local turn=side*(0.34+rand()*0.89)
                branches[#branches+1]={u,v,theta+turn,min(remaining*(0.34+rand()*1.04),32+rand()*160),
                    width*(0.52+rand()*0.27),depth+1}
                a=a-side*(0.05+rand()*0.21)
                split=18+rand()*61
            end
            if rand()<0.115 then
                a=a+(rand()-0.5)*0.65
                bend=(rand()-0.5)*0.018
                slope=slope+(rand()-0.5)*0.5
            end
            a=a+bend*step
            x,y=u,v
        end
        if depth==0 then hub.tips[#hub.tips+1]={x,y,a,width} end
    end
    if tier>1 then
        local tips=hub.tips
        hub.tips={}
        for i=1,#tips do
            local t=tips[i]
            path(t[1],t[2],t[3]+(rand()-0.5)*0.38,88+rand()*200,t[4]*0.89,0)
        end
    end

    local count=tier==1 and (edge and 2 or 3) or (edge and 3 or 5)
    local long=1+floor(rand()*count)
    for i=1,count do
        local a=direction((i-0.88+rand()*0.76)/count)
        local len=i==long and (tier==1 and 54+rand()*125 or 218+rand()*295)
            or (tier==1 and 9+rand()*45 or 35+rand()^2*252)
        local w=i==long and 1.04+rand()*0.38 or 0.7+rand()*0.46
        path(cx,cy,a,len,w,0)
    end
    -- After crushing the source, fresh fractures often open a little
    -- further out along a stressed edge or from a surviving main branch.
    if tier>1 and #hub.trunks>0 then
        local n=#hub.trunks
        for i=1,tier*3+1 do
            local l=hub.trunks[1+floor(rand()*n)]
            local dir=math.atan2(l[4]-l[2],l[3]-l[1])+sign()*(0.46+rand()*1.08)
            local t=rand()
            cut(l,t)
            local x,y=l[1]+(l[3]-l[1])*t,l[2]+(l[4]-l[2])*t
            path(x,y,dir,52+rand()^1.3*(118+tier*35),0.72+rand()*0.47,0)
        end
    end
    local i=1
    while i<=#branches and i<=85 do
        local b=branches[i]
        path(b[1],b[2],b[3],b[4],b[5],b[6])
        i=i+1
    end

    -- Uneven transverse links start on existing radial paths and end at
    -- their first intersection. Leave far more unbroken area away from a chip.
    local near={}
    local radius=13+tier*15
    for _,l in ipairs(hub.trunks) do
        if (l[1]-cx)^2+(l[2]-cy)^2<radius*radius then near[#near+1]=l end
    end
    for j=1,3+tier*5 do
        local a=direction(rand())
        path(cx,cy,a,5+rand()^2*radius,0.54+rand()*0.48,2)
    end
    if #near>0 then
        for j=1,6+tier*9 do
            local l=near[1+floor(rand()*#near)]
            local t=rand()
            cut(l,t)
            local x,y=l[1]+(l[3]-l[1])*t,l[2]+(l[4]-l[2])*t
            local r=math.sqrt((x-cx)^2+(y-cy)^2)
            local side=sign()
            local a=math.atan2(y-cy,x-cx)+side*1.54+(rand()-0.5)*0.74
            local w=0.47+rand()*0.41
            local step=1.6+r*0.11
            for k=1,4+floor(rand()*8) do
                local dir=a+(rand()-0.5)*0.57
                local u,v=x+step*cos(dir),y+step*sin(dir)
                local _,stop=segment(g,x,y,u,v,w,0.62+rand()*0.37,dir)
                if stop then break end
                x,y,a=u,v,a+side*(0.055+0.18*rand())
            end
        end
    end
    -- Pressure crushes an irregular patch. Thin translucent flakes at
    -- its edge catch more light than the exposed dark layer beneath them.
    local size=1.35+tier*1.88
    local offset=direction(rand())
    local ox,oy=cx+cos(offset)*size*0.72,cy+sin(offset)*size*0.72
    local x,y
    for j=0,12 do
        local a=j*tau/12
        local r=size*(0.43+rand()*0.82)
        local u,v=ox+cos(a)*r,oy+sin(a)*r
        if j>0 then
            chip(g,ox,oy,x,y,u,v,10,135+85*rand())
            chip(g,ox,oy,x,y,u,v,164+rand()*80,rand()*177,a)
        end
        x,y=u,v
    end
    for j=1,15+8*tier do
        local a=direction(rand())
        local r=size*(0.25+rand()^1.8*3.2)
        local x,y=cx+cos(a)*r,cy+sin(a)*r
        local dir=a+(rand()-0.5)*1.6
        local len=1+rand()^2*(3.3+tier*1.23)
        local w=len*(0.11+rand()*0.51)
        local u,v=x+cos(dir)*len,y+sin(dir)*len
        local b,c=x-sin(dir)*w,y+cos(dir)*w
        chip(g,x,y,u,v,b,c,rand()<0.48 and 13 or 188,38+rand()*89)
        chip(g,x,y,u,v,b,c,194+rand()*47,53+rand()*179,dir)
    end
end

-- Clients can miss the empty snapshot if a replacement is hit immediately.
function G.Extends(s,g)
    if not g or g.seed~=s.seed or s.history:sub(1,#g.history)~=g.history then return false end
    for i,hub in pairs(g.hubs) do
        local v=s.sites[i]
        if not v or v.x~=hub.srcX or v.y~=hub.srcY then return false end
    end
    return true
end
function G.Build(s,g)
    if not G.Extends(s,g) then
        g={seed=s.seed,history="",grid={},lines={},chips={},hubs={}}
    end
    for i=#g.history+1,#s.history do
        local id=s.history:byte(i)-64
        if #g.lines>=maxLines then break end
        if s.sites[id] then grow(g,s.sites[id],id,i) end
    end
    g.history=s.history
    return g
end

-- Walk both directions of each crack in angular order. Only enclosed,
-- locally flat pieces get an extra reflection. Skip the exterior, hairline
-- slivers, very large islands and concave pieces that cannot use a centre fan.
function G.Facets(graph,emit)
    local nodes,edges={},{}
    local function node(x,y)
        local id=floor(x*1000+0.5)+floor(y*1000+0.5)*300000
        local n=nodes[id]
        if not n then n={x=x,y=y} nodes[id]=n end
        return n
    end
    local function connect(a,b)
        if a==b then return end
        local ab={to=b,angle=math.atan2(b.y-a.y,b.x-a.x)}
        local ba={to=a,angle=math.atan2(a.y-b.y,a.x-b.x)}
        ab.twin,ba.twin=ba,ab
        a[#a+1],b[#b+1]=ab,ba
        edges[#edges+1]=ab
        edges[#edges+1]=ba
    end
    for _,l in ipairs(graph.lines) do
        local a=node(l[1],l[2])
        if l.cuts then
            table.sort(l.cuts)
            for _,t in ipairs(l.cuts) do
                local b=node(l[1]+(l[3]-l[1])*t,l[2]+(l[4]-l[2])*t)
                connect(a,b)
                a=b
            end
        end
        connect(a,node(l[3],l[4]))
    end
    local function cmp(a,b) return a.angle<b.angle end
    for _,n in pairs(nodes) do
        table.sort(n,cmp)
        for i,e in ipairs(n) do e.twin.next=n[i==1 and #n or i-1] end
    end
    local function face(poly)
        local n=#poly
        if n<3 or n>62 then return end
        local area,x,y=0,0,0
        local prev=poly[n]
        for _,p in ipairs(poly) do
            area=area+prev.x*p.y-prev.y*p.x
            x,y=x+p.x,y+p.y
            prev=p
        end
        if area<5 or area>6500 then return end
        x,y=x/n,y/n
        if not inside(x,y) then return end
        for _,p in ipairs(poly) do
            if (prev.x-x)*(p.y-y)-(prev.y-y)*(p.x-x)<-0.01 then return end
            prev=p
        end
        local rand=random(graph.seed+floor(x*91+y*233))
        local slope=rand()*math.pi
        local alpha=(10+rand()*43)*min(1,28/math.sqrt(area))
        for _,p in ipairs(poly) do
            emit(x,y,prev.x,prev.y,p.x,p.y,slope,alpha)
            prev=p
        end
    end
    for _,start in ipairs(edges) do
        if not start.seen then
            local poly,e={},start
            repeat
                e.seen=true
                local n=#poly
                if n>1 and e.to==poly[n-1] then poly[n]=nil
                else poly[n+1]=e.to end
                e=e.next
            until e==start
            while #poly>2 and poly[2]==poly[#poly] do
                poly[#poly]=nil
                table.remove(poly,1)
            end
            face(poly)
        end
    end
end
