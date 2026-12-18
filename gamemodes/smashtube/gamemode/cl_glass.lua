-- Shared coordinates with the display mesh: 1 step = 0.254 mm, +Y down.
-- Only the impact sequence crosses the network. All clients replay the same
-- cracks, including when a phone enters view for the first time after a hit.
local G={}
SmashTube.Glass=G
local min,max,abs,cos,sin,floor=math.min,math.max,math.abs,math.cos,math.sin,math.floor
local tau=2*math.pi
local maxLines,maxChips=6400,3200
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
    if last*last*(dx*dx+dy*dy)<0.015 or #g.lines>=g.lineLimit then return nil,true end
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
    if #g.chips>=g.chipLimit then return end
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
    -- Edge compression tends to open several neighbouring paths running
    -- across the pane. Choose their overall direction once per damaged area.
    if not hub.axis then
        local a=hub.angle
        if hub.spread<2 then
            a=a+sign()*(rand()-0.47)*0.58
        elseif edge then
            local tangent=-cx*sin(a)+cy*cos(a)
            local sense=abs(tangent)<21 and sign() or (tangent>0 and -1 or 1)
            a=a+sense*(0.42+rand()*0.54)
        end
        hub.axis=a
    end
    local branches={}
    -- A few narrow chips follow the main seam. Use a separate stream so
    -- changing their appearance cannot change the path of a fracture.
    local fleck=random(g.seed*8189+index*3299+id)
    -- The opening swells locally, pinches back into a hairline and tapers
    -- at the tip. Sparse forks leave large, readable patches of the LCD.
    local function path(x,y,a,length,width,depth,openingTip)
        local remaining=length
        local bend=(rand()-0.5)*(tier>4 and 0.008 or 0.0025)
        local split=12+rand()*44
        local slope=(rand()-0.5)*0.86
        local opening=0.8+rand()*0.4
        local last=openingTip or width*opening
        local forked=false
        while remaining>0.45 and #g.lines<g.lineLimit do
            local step=min(remaining,depth==0 and 4+rand()*8 or 2+rand()*6)
            local theta=a+(rand()-0.5)*(tier>4 and 0.22 or depth==0 and 0.075 or 0.16)
            local u,v=x+cos(theta)*step,y+sin(theta)*step
            local kink=rand()<0.095
            local taper=min(1,(remaining-step)/32)
            opening=opening*0.55+0.12+rand()^2*0.57
            if kink then opening=opening+0.52 end
            local w=width*opening*(0.12+0.88*taper)
            local line,stop=segment(g,x,y,u,v,last,0.62+rand()*0.42,
                theta+slope+(rand()-0.5)*0.20)
            if not line then return end
            line[8]=stop and (last+w)*0.5 or w
            last=w
            if depth==0 then
                hub.trunks[#hub.trunks+1]=line
                if max(line[5],line[8])>0.72 and fleck()<0.32 then
                    local dx,dy=line[3]-x,line[4]-y
                    local side=fleck()<0.5 and 1 or -1
                    local span=side*(0.07+fleck()*0.19)
                    local k=0.1+fleck()*0.73
                    local px,py=x+dx*k-dy*span,y+dy*k+dx*span
                    chip(g,x,y,px,py,line[3],line[4],8,76+fleck()*119)
                    chip(g,x,y,px,py,px+dy*span*0.38,py-dx*span*0.38,
                        200,108+fleck()*108,theta+side*0.73)
                end
            end
            if stop then return end
            remaining=remaining-step
            split=split-step
            if split<0 and depth<2 and remaining>10 then
                local side=sign()
                local parallel=depth==0 and not forked and rand()<0.76
                local turn=parallel and 0.055+rand()*0.16 or 0.43+rand()*0.98
                local dist=parallel and remaining*(0.52+rand()*0.63)
                    or min(remaining,5+rand()^2*(depth==0 and 59 or 19))
                branches[#branches+1]={u,v,theta+side*turn,dist,
                    width*(0.45+rand()*0.3),depth+1}
                a=a-side*(0.015+rand()*0.075)
                split=39+rand()*82
                forked=true
            end
            if kink then
                a=a+(rand()-0.5)*(depth==0 and 0.31 or 0.56)
                bend=(rand()-0.5)*0.0032
                slope=slope+(rand()-0.5)*0.48
            end
            a=a+bend*step
            x,y=u,v
        end
        if depth==0 then hub.tips[#hub.tips+1]={x,y,a,width,last} end
    end

    local function fromRim(offset,angle,len,w)
        local x,y=cx,cy
        if edge then
            local nx,ny=cos(hub.angle),sin(hub.angle)
            local u,v=cx-offset*ny,cy+offset*nx
            -- Follow the curved corner to the last point still on the cover.
            for k=-29,30 do
                local px,py=u+k*nx,v+k*ny
                if inside(px,py) then x,y=px,py break end
            end
        end
        path(x,y,angle,len,w,0)
    end
    local axis=hub.axis
    if tier>4 then
        -- Repeated hits split the larger pieces from existing seams. Starting
        -- every ray at the crushed centre would stop it almost immediately.
        local trunks=hub.trunks
        local n=#trunks
        local first=#g.lines
        if n>0 then
            for j=1,10 do
                local best,score=nil,-1
                for _=1,5 do
                    local l=trunks[1+floor(rand()*n)]
                    local len2=(l[3]-l[1])^2+(l[4]-l[2])^2
                    -- Existing seams concentrate stress near the strike.
                    -- Keep a few distant fractures, especially on later hits.
                    local d2=(l[1]-cx)^2+(l[2]-cy)^2
                    local weight=len2/(1+(l.cuts and #l.cuts or 0))
                    if j%3~=0 then weight=weight/(1+d2/(56+2*tier)^2) end
                    if weight>score then best,score=l,weight end
                end
                local t=0.15+rand()*0.7
                local x=best[1]+(best[3]-best[1])*t
                local y=best[2]+(best[4]-best[2])*t
                local a=math.atan2(best[4]-best[2],best[3]-best[1])
                local tilt=j%3==0 and 0.26+rand()*0.46 or 0.89+rand()*0.85
                local before=#g.lines
                path(x,y,a+sign()*tilt,36+rand()*126,0.53+rand()^2*0.62,0)
                if #g.lines>before then cut(best,t) end
                if #g.lines-first>=64 or #g.lines>=g.lineLimit then break end
            end
        end
        if edge or #g.lines==first then
            local offset=sign()*(5+rand()*min(72,tier*5))
            fromRim(offset,axis+sign()*rand()*0.71,45+rand()*126,0.86)
        end
        -- Fine forks thread together the long seams. Stop at neighbouring
        -- glass boundaries, with a small fixed budget per late growth pass.
        for i=1,min(#branches,3) do
            local b=branches[i]
            path(b[1],b[2],b[3],min(b[4],26),b[5],2)
        end
        hub.tips={}
        -- Crush a small cluster inside the growing band around the impact.
        -- Short cracks here stay local even when a long branch escapes.
        local a=direction(rand())
        local radius=(0.4+rand()*0.6)*(7+4.4*math.sqrt(tier))
        local px,py=cx+cos(a)*radius,cy+sin(a)*radius
        if inside(px,py) then
            local extent=2+rand()*3
            local ox,oy
            for k=0,6 do
                local dir=a+k*tau/6
                local len=(0.52+rand()*0.66)*extent
                local x,y=px+cos(dir)*len,py+sin(dir)*len
                if k>0 then
                    chip(g,px,py,ox,oy,x,y,8,189)
                    chip(g,px,py,ox,oy,x,y,180+rand()*61,54+rand()*163,dir)
                    if inside(x,y) then path(x,y,dir,8+rand()*19,0.50+rand()*0.52,2) end
                end
                ox,oy=x,y
            end
        end
        for j=1,7 do
            local x,y=cx+radius*cos(a),cy+radius*sin(a)
            local dir=a+(rand()-0.5)*1.8
            local dx,dy=cos(dir),sin(dir)
            local len=1.5+rand()*5
            chip(g,x,y,x+dx*len,y+dy*len,x-dy*2,y+dx*2,9,180)
            chip(g,x,y,x+dx*len,y+dy*len,x-dy,y+dx,231,173,dir)
            radius=radius+rand()*1.8
            a=a+(rand()-0.5)*0.46
        end
        return
    elseif tier==1 then
        path(cx,cy,axis,66+rand()*106,0.88+rand()*0.42,0)
        if edge then
            local side=sign()
            fromRim(side*(3+rand()*9),axis+side*(0.05+rand()*0.2),
                27+rand()*85,0.55+rand()*0.26)
        else
            path(cx,cy,axis+math.pi+(rand()-0.5)*0.55,27+rand()*94,0.82,0)
        end
    else
        local tips=hub.tips
        hub.tips={}
        for _,tip in ipairs(tips) do
            path(tip[1],tip[2],tip[3]+(rand()-0.5)*0.12,117+rand()*245,tip[4]*0.89,0,tip[5])
        end
        if edge then
            local side=sign()
            for j=1,2+min(tier-2,2) do
                local dist=(4+rand()*12)*(1+0.55*j)
                local turn=j==1 and 0.04+rand()*0.11 or 0.12+rand()*(0.09*tier)
                fromRim(side*dist,axis+side*turn,143+rand()*249,0.64+rand()*0.59)
                side=-side
            end
        else
            for j=1,3 do
                local a=axis+j*1.52+(rand()-0.5)*0.73
                path(cx,cy,a,66+rand()*238,0.69+rand()*0.53,0)
            end
        end
        local n=#hub.trunks
        if n>0 then
            for j=1,tier*2-2 do
                local l=hub.trunks[1+floor(rand()*n)]
                local t=rand()
                local x,y=l[1]+(l[3]-l[1])*t,l[2]+(l[4]-l[2])*t
                local a=math.atan2(l[4]-l[2],l[3]-l[1])
                local sweep=j==1 and 0.12+rand()*0.35 or 0.68+rand()*0.94
                cut(l,t)
                path(x,y,a+sign()*sweep,21+rand()*(45*tier),0.60+rand()*0.47,0)
            end
        end
    end
    local i=1
    while i<=#branches and i<=56 do
        local b=branches[i]
        path(b[1],b[2],b[3],b[4],b[5],b[6])
        i=i+1
    end

    -- Short, angular ties between nearby cracks, mostly near a crushed rim.
    local near={}
    local radius=9+tier*11
    for _,l in ipairs(hub.trunks) do
        if (l[1]-cx)^2+(l[2]-cy)^2<radius*radius then near[#near+1]=l end
    end
    for j=1,1+tier*2 do
        path(cx,cy,direction(rand()),3+rand()^2*radius,0.54+rand()*0.5,2)
    end
    if #near>0 then
        for j=1,tier*4 do
            local l=near[1+floor(rand()*#near)]
            local t=rand()
            local x,y=l[1]+(l[3]-l[1])*t,l[2]+(l[4]-l[2])*t
            local a=math.atan2(l[4]-l[2],l[3]-l[1])+sign()*(0.94+rand()*0.89)
            cut(l,t)
            path(x,y,a,4+rand()*(6+tier*6),0.44+rand()*0.53,2)
        end
    end
    -- Pressure crushes an irregular patch. Thin translucent flakes at
    -- its edge catch more light than the exposed dark layer beneath them.
    local size=0.55+tier*1.42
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
    for j=1,3+6*tier do
        local a=direction(rand())
        local r=size*(0.25+rand()^1.8*3.2)
        local x,y=cx+cos(a)*r,cy+sin(a)*r
        local dir=a+(rand()-0.5)*1.6
        local len=1+rand()^2*(3.3+tier*1.23)
        local w=len*(0.11+rand()*0.51)
        local u,v=x+cos(dir)*len,y+sin(dir)*len
        local b,c=x-sin(dir)*w,y+cos(dir)*w
        chip(g,x,y,u,v,b,c,rand()<0.76 and 9 or 109,46+rand()*93)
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
        -- Reserve capacity for later strikes even if early hits were severe.
        local remaining=SmashTube.Screen.maxTotal-i
        g.lineLimit=maxLines-remaining*24
        g.chipLimit=maxChips-remaining*10
        if s.sites[id] then grow(g,s.sites[id],id,i) end
        -- Keep the first large facets as the pane splinters further. Pick
        -- the cutoff during replay, independent of how often the phone renders.
        if not g.facets and #g.lines>=1250 then
            local saved={}
            G.Facets(g,function(...) saved[#saved+1]={...} end)
            g.facets=saved
        end
    end
    g.history=s.history
    return g
end

-- Walk both directions of each crack in angular order. Only enclosed,
-- locally flat pieces get an extra reflection. Skip the exterior, hairline
-- slivers, very large islands and concave pieces that cannot use a centre fan.
function G.Facets(graph,emit)
    if graph.facets then
        for _,v in ipairs(graph.facets) do emit(unpack(v)) end
        return
    end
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
