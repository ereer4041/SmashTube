-- Run on the server in a SmashTube session. Only isolated screen states are used.
local D=SmashTube.Screen
local s=D.New(42)
local face=Vector(0,0,0.14)
assert(D.Encode(s)=="" and D.Decode("").glass==0)
assert(not D.Impact(s,140,face,1))
assert(not D.Impact(s,240,face,0.5))
assert(D.Encode(s)=="" and s.load==0)
local changed,cracked=D.Impact(s,205,face,1)
assert(changed and cracked and s.panel==0 and s.sites[1].glass==1)
D.Impact(s,135,Vector(0.10,0.06,0.14),1)
assert(#s.sites==1 and s.sites[1].x==0 and s.sites[1].y==0 and s.sites[1].glass==2)
D.Impact(s,218,Vector(-1.32,2.72,0.14),1)
local corner=s.sites[2]
assert(corner.x < -88 and corner.y < -228 and (corner.x+88)^2+(corner.y+228)^2<=30^2)
assert(s.panel==0 and #s.sites==2 and s.history=="AAB")
D.Impact(s,175,face,1)
local restored=D.Decode(D.Encode(s))
assert(restored.history=="AABA" and restored.seed==42)
assert(D.Encode(restored)==D.Encode(s))
-- A side impact must not migrate along the rim to a corner.
for _,p in ipairs({{-1.32,0.73,-118,-73},{1.32,-0.43,118,43},
    {0.14,2.72,14,-258},{-0.65,-2.72,-65,258},{0,2.72,0,-258},{1.32,0,118,0}}) do
    local rim=D.New(71)
    D.Impact(rim,280,Vector(p[1],p[2],0.14),1)
    assert(rim.sites[1].x==p[3] and rim.sites[1].y==p[4])
end
local rear=D.New()
changed,cracked=D.Impact(rear,689,Vector(0,0,-0.14),1)
assert(changed and not cracked and rear.panel==1 and rear.sites[1].lcd==1)
assert(D.Decode(D.Encode(rear)).glass==0)
local lcd=D.New(65535)
for i=1,5 do
    D.Impact(lcd,380,face,1)
    assert(lcd.panel==i and #lcd.sites==1)
    assert(D.Encode(D.Decode(D.Encode(lcd)))==D.Encode(lcd))
end
for x=-1,1,0.5 do
    for y=-2,2,0.5 do
        D.Impact(lcd,650,Vector(x,y,0.14),1)
    end
end
local raw=D.Encode(lcd)
local copy=D.Decode(raw)
assert(#copy.sites==D.maxSites and #raw<256 and copy.glass==4 and copy.panel==5)
assert(D.Encode(copy)==raw)
for _,site in ipairs(lcd.sites) do
    for i=1,D.maxPasses do
        D.Impact(lcd,680,Vector(site.x/100,-site.y/100,0.14),1)
    end
end
assert(#lcd.history==D.maxTotal)
assert(#D.Encode(lcd)<256)
local full=D.Encode(lcd)
local decoded=D.Decode(full)
assert(D.Encode(decoded)==full and decoded.history==lcd.history)
for i,v in ipairs(lcd.sites) do
    local site=decoded.sites[i]
    assert(site.x==v.x and site.y==v.y and site.glass==v.glass and site.lcd==v.lcd)
    assert(site.lost==v.lost and site.passes==v.passes)
end
local hits=D.New(175)
for i=1,40 do
    local dirty,crack=D.Impact(hits,680,face,1)
    assert(dirty and crack)
end
assert(#hits.history==D.maxPasses and hits.panel==5)
assert(not D.Impact(hits,680,face,1))
local light=D.New(17)
for i=1,D.maxPasses do
    local _,crack=D.Impact(light,195,face,1)
    assert(crack)
end
assert(#light.history==D.maxPasses)
assert(light.sites[1].lost==0)
local rim=D.New(487)
local center=D.New(487)
local edge=Vector(-1.32,2.7,0.14)
local seen={}
for i=1,40 do
    local _,_,_,poly=D.Impact(rim,680,edge,1)
    D.Impact(center,680,face,1)
    if i==1 then assert(not poly) end
    if i==2 then assert(poly and center.sites[1].lost==0) end
    if poly then
        assert(not seen[poly.key])
        seen[poly.key]=true
        local flying=D.FragmentByKey(rim.seed,poly.key)
        assert(#flying==#poly)
        for j,p in ipairs(poly) do assert(p[1]==flying[j][1] and p[2]==flying[j][2]) end
    end
    local copy=D.Decode(D.Encode(rim))
    assert(copy.sites[1].lost==rim.sites[1].lost)
end
assert(rim.sites[1].lost==9 and center.sites[1].lost==9)
-- The server adapter must forward the detached cell along with the hit.
if SmashTube.ScreenImpact then
    local owner={STScreen=D.New(487)}
    function owner:SetNW2String(_,raw) self.raw=raw end
    SmashTube.ScreenImpact(owner,680,edge,1)
    local cracked,passes,poly=SmashTube.ScreenImpact(owner,680,edge,1)
    assert(cracked and passes==6 and poly and seen[poly.key])
    assert(D.Decode(owner.raw).sites[1].lost==1)
end
local legacy=D.Decode("5!Cgp0:487:"..string.rep("A",44))
assert(legacy.glass==4 and legacy.sites[1].lost==0 and legacy.sites[1].lcd==5)
assert(D.Decode("0|-118,-73,2,0:1341:AA").history=="AA")
assert(D.Encode(D.New())=="")
print("[SmashTube] Screen tests passed")
