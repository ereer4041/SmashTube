local ST=SmashTube
local half=ST.Device.half
ST.PlaceRange=84

-- Check the whole footprint against a single support. Use the same rays
-- for the local preview and the authoritative server placement.
function ST.PlaceTrace(p)
    local eye,a=p:EyePos(),p:EyeAngles()
    local tr=util.TraceLine({start=eye,endpos=eye+a:Forward()*ST.PlaceRange,filter=p,mask=MASK_SOLID})
    if not tr.Hit or tr.HitSky or tr.StartSolid or tr.HitPos:DistToSqr(eye)<8^2 then
        return nil,"Подойди ближе к поверхности"
    end
    local support=tr.Entity
    if not tr.HitWorld and (not IsValid(support) or support:IsPlayer() or support:IsNPC()
        or support:IsNextBot() or support:GetClass()=="st_handset") then
        return nil,"Выбери другую поверхность"
    end
    local n,r=tr.HitNormal,a:Right()
    r=r-n*r:Dot(n)
    if r:LengthSqr()<0.05 or n:Dot(a:Forward())> -0.15 then return nil,"Посмотри прямо на поверхность" end
    r:Normalize()
    local rot=r:AngleEx(n)
    local top=-rot:Right()
    local pos=tr.HitPos+n*(half.z+0.035)
    for i=-1,1 do
        for j=-1,1 do
            if i~=0 or j~=0 then
                local q=tr.HitPos+r*(i*half.x)+top*(j*half.y)
                local test=util.TraceLine({start=q+n*0.68,endpos=q-n*0.45,filter=p,mask=MASK_SOLID})
                if test.StartSolid or not test.Hit or test.HitSky or test.Entity~=support
                    or test.HitPos:DistToSqr(q)>0.11^2 or test.HitNormal:Dot(n)<0.96 then
                    return nil,"Нужно больше ровного места"
                end
            end
        end
    end
    return pos,rot,tr
end

-- Intersect the actual screen plane, independent of collision hulls, FOV,
-- and the stock clipboard model. Local +Y points to the earpiece.
function ST.HammerAim(p,phone)
    if not IsValid(phone) then return end
    local eye,dir,n=p:EyePos(),p:EyeAngles():Forward(),phone:GetUp()
    local dot=dir:Dot(n)
    if dot>=-0.12 then return end
    local distance=((phone:GetPos()-eye):Dot(n)+half.z)/dot
    if distance<5 or distance>88 then return end
    local point=eye+dir*distance
    local hit=phone:WorldToLocal(point)
    local dx,dy=math.max(0,math.abs(hit.x)-half.x+0.36),math.max(0,math.abs(hit.y)-half.y+0.36)
    if dx*dx+dy*dy>0.36^2 then return end
    if util.TraceLine({start=eye,endpos=point,filter={p,phone},mask=MASK_SOLID}).Hit then return end
    hit.z=half.z
    return point,hit
end
