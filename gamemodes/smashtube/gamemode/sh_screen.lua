-- Screen-only damage. Positions use hundredths of a Source unit, +Y down.
-- One short NW2 string is an atomic snapshot, including after a pickup/PVS change.
local ST=SmashTube
local D={maxSites=24,maxPasses=44,maxTotal=128}
ST.Screen=D

function D.New(seed)
    return {sites={},panel=0,load=0,seed=seed,history=""}
end

-- Merge close contacts without moving their original fracture centre. Each
-- glass tier adds a separate family of lines. LCD sites may exist on their own.
function D.Impact(s,speed,hit,hardness)
    local half=ST.Device.half
    local nx,ny=math.abs(hit.x)/half.x,math.abs(hit.y)/half.y
    local edge=math.max(nx,ny)>0.88
    local corner=math.min(nx,ny)>0.78
    local front=hit.z>half.z*0.38
    local back=hit.z< -half.z*0.38
    local x=math.Clamp(math.Round(hit.x*100),-119,119)
    local y=math.Clamp(math.Round(-hit.y*100),-259,259)
    -- Bring contacts on the curved rim to the nearest intact glass.
    local dx,dy=math.max(0,math.abs(x)-88),math.max(0,math.abs(y)-228)
    local radius=math.sqrt(dx*dx+dy*dy)
    if radius>30 then
        -- On a straight edge only the coordinate normal to the rim moves.
        if dx>0 then x=(x<0 and -1 or 1)*(88+math.floor(dx*30/radius)) end
        if dy>0 then y=(y<0 and -1 or 1)*(228+math.floor(dy*30/radius)) end
    end
    local nearest,dist=nil,math.huge
    for _,v in ipairs(s.sites) do
        local d=(x-v.x)^2+(y-v.y)^2
        if d<dist then nearest,dist=v,d end
    end
    local site=dist<27^2 and nearest or nil
    local force=speed*hardness
    local contact=front and 1 or back and (edge and 0.63 or 0.19) or 0.82
    local stress=force*contact*(corner and 1.28 or edge and 1.12 or 1)
    local old=site and site.glass or 0
    local level=0
    if stress>=(old>0 and 114 or 169) then
        level=stress>=575 and 3 or stress>=302 and 2 or 1
    end
    -- Bending can hurt the LCD even if a back impact leaves the cover intact.
    local strain=force*(back and (edge and 0.73 or 0.62) or front and 1 or 0.83)
    if site then strain=strain*(1+0.095*old) end
    local energy=math.max(0,strain-230)
    if strain>=360 then energy=energy+65 end
    local load=math.min(s.load+energy,1470)
    local panel=load>=1450 and 5 or load>=910 and 4 or load>=570 and 3
        or load>=340 and 2 or load>=165 and 1 or 0
    s.load=load
    local bleed=panel>0 and energy>0 and (strain>=525 and 2 or 1) or 0
    if level==0 and bleed==0 then return false,false end
    if not site then
        if #s.sites<D.maxSites then
            site={x=x,y=y,glass=0,lcd=0,index=#s.sites+1,passes=0,lost=0}
            s.sites[#s.sites+1]=site
        else
            site=nearest
        end
    end
    -- A later strike at A must respect every intervening crack from B.
    -- Each letter replays one growth pass in order. Never send the polylines.
    -- Past the fourth visual stage even a normal hit can extend the cracks.
    if site.passes>=4 then level=math.min(level,1) end
    local passes=math.min(level,D.maxPasses-site.passes,D.maxTotal-#s.history)
    if passes>0 then
        s.seed=s.seed or math.random(1,65535)
        s.history=s.history..string.rep(string.char(64+site.index),passes)
        site.passes=site.passes+passes
    end
    local glass=math.min(4,site.passes)
    local lcd=math.min(5,site.lcd+bleed)
    local cracked=passes>0
    local dirty=cracked or lcd>site.lcd or panel~=s.panel
    site.glass,site.lcd,s.panel=glass,lcd,panel
    -- The adhesive holds most pieces. A crushed free edge lets go sooner
    -- than the middle, and a light tap can grow a seam without ejecting glass.
    local piece
    site.lost=site.lost or 0
    if cracked and old>=3 and stress>=335 and not back and dist<27^2 and site.lost<9 then
        local n=site.lost
        local threshold=(edge and 5 or 9)+2*n+math.floor(n*n*0.16)
        if site.passes>=threshold then piece=D.Detach(s,site) end
    end
    return dirty,cracked,site.passes,piece
end

function D.Encode(s)
    if #s.sites==0 then return "" end
    -- The history already contains the glass level. Store the number of
    -- detached cells instead, alongside the 6 possible LCD states.
    -- Base64 keeps the NW2 string printable. At most 233 bytes including
    -- the original sequence of A-X growth steps and the decimal seed.
    local parts={}
    for i,v in ipairs(s.sites) do
        local y=v.y+259
        parts[i]=string.char(v.x+119,y%256,math.floor(y/256)+4*(v.lcd+6*(v.lost or 0)))
    end
    return s.panel.."+"..util.Base64Encode(table.concat(parts),true)
        ..":"..(s.seed or 0)..":"..s.history
end

function D.Decode(raw)
    local s=D.New()
    s.panel=tonumber(raw:sub(1,1)) or 0
    s.glass=0
    local marker=raw:sub(2,2)
    if marker=="+" or marker=="!" then
        local data,seed,order=raw:match("^%d[+!]([^:]+):(%d+):([A-X]*)$")
        if not data then return s end
        local bytes=util.Base64Decode(data)
        if not bytes or #bytes%3~=0 then return s end
        s.seed,s.history=tonumber(seed),order
        for i=1,#bytes,3 do
            local x,y,z=bytes:byte(i,i+2)
            local state=math.floor(z/4)
            local legacy=marker=="!"
            local site={x=x-119,y=y+256*(z%4)-259,index=#s.sites+1,passes=0,
                glass=legacy and state%5 or 0,lcd=legacy and math.floor(state/5) or state%6,
                lost=legacy and 0 or math.min(9,math.floor(state/6))}
            s.sites[site.index]=site
            s.glass=math.max(s.glass,site.glass)
        end
        for i=1,#order do
            local site=s.sites[order:byte(i)-64]
            if site then
                site.passes=site.passes+1
                site.glass=math.min(4,site.passes)
                s.glass=math.max(s.glass,site.glass)
            end
        end
        return s
    end
    -- A live Lua refresh can leave a dev.3 phone in the player's hand.
    for x,y,g,l in raw:gmatch("|(-?%d+),(-?%d+),(%d),(%d)") do
        s.sites[#s.sites+1]={x=tonumber(x),y=tonumber(y),glass=tonumber(g),lcd=tonumber(l)}
        s.glass=math.max(s.glass,tonumber(g))
    end
    local seed,order=raw:match(":(%d+):([A-L]+)$")
    s.seed=tonumber(seed) or 1
    if order then
        s.history=order
    else
        -- An old snapshot may survive a client Lua refresh.
        for i,v in ipairs(s.sites) do
            s.history=s.history..string.rep(string.char(64+i),v.glass)
        end
    end
    return s
end
