-- Run on a client in SmashTube. No player or renderer state is changed.
local D,G=SmashTube.Screen,SmashTube.Glass
-- No detached piece may span the bezel openings or escape a rounded corner.
for _,site in ipairs({{0,239},{-41,-237},{0,-253},{0,-237},{106,251},{-118,0},{0,0}}) do
    local cells=D.Fragments(487,{x=site[1],y=site[2]})
    assert(#cells==9)
    for _,poly in ipairs(cells) do
        local a=poly[#poly]
        for _,b in ipairs(poly) do
            for k=1,8 do
                assert(G.Inside(a[1]+(b[1]-a[1])*k/8,a[2]+(b[2]-a[2])*k/8))
            end
            a=b
        end
    end
end
local s=D.New(5708)
local g
for _,h in ipairs({{215,-1.32,2.71},{380,-1.31,2.72},{421,-0.94,-0.53},
    {376,0.88,1.63},{475,0.74,-1.71},{631,0.63,-1.71},{480,-1.32,2.7}}) do
    D.Impact(s,h[1],Vector(h[2],h[3],0.14),1)
    local state=D.Decode(D.Encode(s))
    g=G.Build(state,g)
    local fresh=G.Build(state)
    assert(#g.lines==#fresh.lines and #g.chips==#fresh.chips)
    for i,l in ipairs(g.lines) do
        assert(G.Inside(l[1],l[2]) and G.Inside(l[3],l[4]))
        for k=1,8 do assert(l[k]==fresh.lines[i][k]) end
    end
end
local replacement=D.Decode(D.Encode(s))
replacement.sites[1].x=0
assert(not G.Extends(replacement,g))
local faces=0
G.Facets(g,function() faces=faces+1 end)
assert(faces>0)
-- Two segments can meet at a T junction, but must never cut through each other.
for i,l in ipairs(g.lines) do
    for j=1,i-1 do
        local v=g.lines[j]
        local dx,dy=l[3]-l[1],l[4]-l[2]
        local a,b=v[3]-v[1],v[4]-v[2]
        local det=dx*b-dy*a
        if math.abs(det)>0.00001 then
            local rx,ry=v[1]-l[1],v[2]-l[2]
            local t,u=(rx*b-ry*a)/det,(rx*dy-ry*dx)/det
            assert(t<0.0002 or t>0.9998 or u<0.0002 or u>0.9998)
        end
    end
end
for _,y in ipairs({239,-237,-253}) do
    local h=G.Build({sites={{x=0,y=y}},seed=17,history="AA"})
    assert(#h.lines>0)
    for _,l in ipairs(h.lines) do assert(G.Inside(l[1],l[2]) and G.Inside(l[3],l[4])) end
end
-- Side contact produces long tapered seams that keep their exact endpoints
-- when the opposite edge breaks. Light and dark wallpapers share this graph.
local pane=D.New(6010)
D.Impact(pane,276,Vector(-1.32,0.73,0.14),1)
local first=G.Build(D.Decode(D.Encode(pane)))
assert(first.hubs[1].x==-118 and first.hubs[1].y==-73)
local long,thin,thick=false,false,false
for _,l in ipairs(first.lines) do
    if l[3]>15 then long=true end
    if l[5]<0.32 then thin=true end
    if l[5]>0.75 then thick=true end
end
assert(long and thin and thick)
D.Impact(pane,198,Vector(-1.32,-0.07,0.14),1)
D.Impact(pane,354,Vector(1.32,-0.43,0.14),1)
assert(pane.panel==1 and pane.sites[3].lcd>0)
local later=G.Build(D.Decode(D.Encode(pane)))
for i,l in ipairs(first.lines) do
    for k=1,8 do assert(l[k]==later.lines[i][k]) end
end
print("[SmashTube] Glass replay and intersection tests passed",#g.lines,faces)
-- Replay a long series at a single point, even after the LCD goes black.
for _,p in ipairs({Vector(-1.32,2.7,0.14),Vector(0,0,0.14),Vector(1.32,0,0.14)}) do
    local pane=D.New(487)
    local net
    for hit=1,40 do
        local count=net and #net.lines or 0
        D.Impact(pane,680,p,1)
        net=G.Build(D.Decode(D.Encode(pane)),net)
        assert(#net.lines>count,"No growth on strike "..hit)
    end
    local replay=G.Build(D.Decode(D.Encode(pane)))
    assert(#replay.lines==#net.lines and #replay.chips==#net.chips)
    for i,l in ipairs(net.lines) do
        for k=1,8 do assert(l[k]==replay.lines[i][k]) end
    end
    print("[SmashTube] 40 hits",#net.lines,#net.chips)
end
