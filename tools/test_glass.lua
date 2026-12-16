-- Run on a client in SmashTube. No player or renderer state is changed.
local D,G=SmashTube.Screen,SmashTube.Glass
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
        for k=1,7 do assert(l[k]==fresh.lines[i][k]) end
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
print("[SmashTube] Glass replay and intersection tests passed",#g.lines,faces)
