-- Fragments of the laminated cover. Neighbouring impacts sample the same
-- irregular cells in phone space, so two strikes cannot shed the same flake.
local D=SmashTube.Screen
local abs,floor,sqrt=math.abs,math.floor,math.sqrt

-- Cut a convex polygon by a half plane, keeping nx*x+ny*y <= limit.
local function clip(poly,nx,ny,limit)
    if #poly==0 then return poly end
    local a=poly[#poly]
    local da=a[1]*nx+a[2]*ny-limit
    local out={}
    for _,b in ipairs(poly) do
        local db=b[1]*nx+b[2]*ny-limit
        if (da>0)~=(db>0) then
            local t=da/(da-db)
            out[#out+1]={a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t}
        end
        if db<=0 then out[#out+1]=b end
        a,da=b,db
    end
    return out
end

-- Tangent cuts keep the exposed layer clear of the Home button, camera,
-- sensors and speaker even when the contact point is inside a cutout.
local function trim(poly,x,y)
    local sx,sy=x<0 and -1 or 1,y<0 and -1 or 1
    if abs(x)>71 then poly=clip(poly,sx,0,119.8) end
    if abs(y)<191 then return poly end
    poly=clip(poly,0,sy,259.8)
    if abs(x)>71 then
        for i=1,7 do
            local a=i*math.pi/16
            local u,v=math.cos(a),math.sin(a)
            poly=clip(poly,sx*u,sy*v,89*u+229*v+30.8)
        end
    end
    local function exclude(u,v,r)
        local dx,dy=u-x,v-y
        local d=sqrt(dx*dx+dy*dy)
        if d<r then poly={}
        elseif d<r+22 then poly=clip(poly,dx,dy,u*dx+v*dy-r*d) end
    end
    if y>0 then
        exclude(0,239,23.1)
    else
        exclude(-41,-237,6.1)
        exclude(0,-253,5.1)
        if abs(x)<47 and abs(y+237)<26 then
            if abs(x)-23>abs(y+237)-4 then poly=clip(poly,-sx,0,-23.1)
            else
                local side=y< -237 and 1 or -1
                poly=clip(poly,0,side,-237*side-4.1)
            end
        end
    end
    return poly
end

local function point(seed,i,j)
    local key=(j+40)*64+i+32
    local n=((key*12497+seed*3571)%2147483646+1)*48271%2147483647
    n=(n%65536)^2+floor(n/65536)*31337
    n=n*48271%2147483647
    local x=(i+0.12+0.76*n/2147483647)*11
    n=n*48271%2147483647
    local y=(j+0.12+0.76*n/2147483647)*11
    return x,y,key
end

local function cell(seed,p)
    local x,y=p.x,p.y
    local poly={{x-16,y-16},{x+16,y-16},{x+16,y+16},{x-16,y+16}}
    for i=p.i-2,p.i+2 do
        for j=p.j-2,p.j+2 do
            if i~=p.i or j~=p.j then
                local u,v=point(seed,i,j)
                local dx,dy=u-x,v-y
                if dx*dx+dy*dy<32^2 then
                    poly=clip(poly,dx,dy,(u*u+v*v-x*x-y*y)*0.5)
                end
            end
        end
    end
    poly=trim(poly,x,y)
    local area=0
    for k,b in ipairs(poly) do
        local a=poly[k==1 and #poly or k-1]
        area=area+a[1]*b[2]-a[2]*b[1]
    end
    if area>31 then
        poly.key=p.key
        return poly
    end
end

-- Generate only the local neighbourhood, once per damaged area. Resolve
-- equal distances by cell ID to keep the order identical on both realms.
function D.Fragments(seed,site)
    if site.cells then return site.cells end
    local candidates,cells={},{}
    local a,b=floor(site.x/11),floor(site.y/11)
    for i=a-4,a+4 do
        for j=b-4,b+4 do
            local x,y,key=point(seed,i,j)
            local d=(x-site.x)^2+(y-site.y)^2
            if d<42^2 and abs(x)<125 and abs(y)<265 then
                candidates[#candidates+1]={x=x,y=y,key=key,i=i,j=j,d=d}
            end
        end
    end
    table.sort(candidates,function(p,q)
        if p.d==q.d then return p.key<q.key end
        return p.d<q.d
    end)
    for _,p in ipairs(candidates) do
        local poly=cell(seed,p)
        if poly then cells[#cells+1]=poly end
        if #cells==9 then break end
    end
    site.cells=cells
    return cells
end

function D.FragmentByKey(seed,key)
    local i,j=key%64-32,floor(key/64)-40
    local x,y=point(seed,i,j)
    return cell(seed,{x=x,y=y,key=key,i=i,j=j})
end

function D.Detach(s,site)
    local cells=D.Fragments(s.seed,site)
    for i=site.lost+1,#cells do
        local poly=cells[i]
        local missing=false
        for _,other in ipairs(s.sites) do
            if other~=site and (other.lost or 0)>0 then
                local pieces=D.Fragments(s.seed,other)
                for j=1,other.lost do
                    if pieces[j].key==poly.key then missing=true break end
                end
            end
            if missing then break end
        end
        site.lost=i
        if not missing then return poly end
    end
end
