local ST = SmashTube

local function held(p)
    return p:Alive() and not p:InVehicle() and not IsValid(p.STPhone)
end

local function clearCharge(p)
    p.STCharge = nil
    p:SetNW2Float("st.charge",0)
end

local function cancelAction(p)
    p.STAction=nil
    p.STSwing=nil
    p.STHammer=nil
    p:SetNW2Float("st.hammerStart",0)
    p:SetNW2Float("st.hammerSwing",0)
    p:SetNW2Float("st.drawback",0)
    p:SetNW2Float("st.swing",0)
end

local function removePhone(p)
    cancelAction(p)
    if p:IsPlayer() and p:HasWeapon(ST.HammerClass) then p:StripWeapon(ST.HammerClass) end
    if IsValid(p.STPhone) then p.STPhone:Remove() end
    p.STPhone = nil
    p:SetNW2Bool("st.away",false)
    p:SetNW2Bool("st.placed",false)
    p:SetNW2Entity("st.device", NULL)
    clearCharge(p)
end

local function fresh(p)
    removePhone(p)
    p.STScreen=ST.Screen.New()
    p:SetNW2String("st.damage","")
    p:SetNW2Int("st.hits",0)
    p:SetNW2Int("st.streak",0)
    p:SetNW2Int("st.peak",0)
    p:SetNW2Float("st.impact",0)
    p:SetNW2Float("st.caught",0)
    p:SetNW2Float("st.miss",0)
    p.STMotion=nil
    p.STPreviousHand=nil
    p.STRebound=nil
    p:SetNW2Float("st.rebound",0)
end
hook.Add("PlayerSpawn","ST.NewPhone",fresh)
hook.Add("PlayerDeath","ST.RemovePhone",removePhone)
hook.Add("PlayerDisconnected","ST.RemovePhone",removePhone)
hook.Add("PlayerEnteredVehicle","ST.CancelCharge",function(p)
    clearCharge(p)
    cancelAction(p)
end)

local soft = {[MAT_DIRT]=true,[MAT_GRASS]=true,[MAT_SAND]=true,[MAT_SNOW]=true}
local function hardness(mat)
    if soft[mat] then return 0.4 end
    if mat==MAT_WOOD or mat==MAT_PLASTIC then return 0.76 end
    return 1
end

util.AddNetworkString("SmashTube.GlassChips")

function ST.ScreenImpact(p,speed,hit,factor)
    p.STScreen=p.STScreen or ST.Screen.New()
    local dirty,cracked,passes,piece=ST.Screen.Impact(p.STScreen,speed,hit,factor)
    if dirty then p:SetNW2String("st.damage",ST.Screen.Encode(p.STScreen)) end
    return cracked,passes,piece
end

local function registerHit(p,emitter,speed,hit,factor,point,normal)
    p:SetNW2Int("st.hits",p:GetNW2Int("st.hits")+1)
    p:SetNW2Int("st.peak",math.max(p:GetNW2Int("st.peak"),math.Round(speed)))
    p:SetNW2Float("st.impact",CurTime())

    local cracked,passes,piece=ST.ScreenImpact(p,speed,hit,factor)
    if cracked then
        local force=speed*factor
        local power=math.Clamp((force-160)/490,0,1)
        emitter:EmitSound("physics/glass/glass_impact_bullet"..math.random(1,4)..".wav",
            62+math.floor(power*10),math.random(108,124),0.32+0.38*power)
        -- Only fresh, forceful breaks eject grit. Snapshots and pickups never do.
        if piece or (passes>=3 and force>=320) then
            net.Start("SmashTube.GlassChips",true)
            net.WriteVector(point)
            net.WriteNormal(normal)
            net.WriteUInt(math.min(14,2+math.floor(power*6+passes*0.4)),4)
            -- Send a cell ID and seed only for a newly released fragment.
            net.WriteBool(piece~=nil)
            if piece then
                net.WriteUInt(p.STScreen.seed,16)
                net.WriteUInt(piece.key,13)
                net.WriteUInt(math.Round(power*255),8)
            end
            net.SendPVS(point)
        end
    else
        emitter:EmitSound("physics/plastic/plastic_box_impact_soft1.wav",65,122,0.6)
    end
end

-- The support holds the device steady for precise blows. Parenting also
-- follows moving props without adding a heavy constraint to the prop.
function ST.PlacePhone(p)
    local now=CurTime()
    if not held(p) or p.STCharge or p.STAction or p.STSwing or now<(p.STNextPlace or 0)
        or now<(p.STNextDrop or 0) then return end
    p.STNextPlace=now+0.25
    local pos,rot,tr=ST.PlaceTrace(p)
    if not pos then p:SetNW2Float("st.badPlace",now) return end
    local phone=ents.Create("st_handset")
    if not IsValid(phone) then return end
    phone:SetOwner(p)
    phone:SetPos(pos)
    phone:SetAngles(rot)
    phone:Spawn()
    phone:PhysicsDestroy()
    phone:SetMoveType(MOVETYPE_NONE)
    phone:SetSolid(SOLID_NONE)
    if not tr.HitWorld then phone:SetParent(tr.Entity) end
    phone.Landed=true
    phone.Placed=true
    phone.ReachAt=now+0.12
    phone.SupportFactor=0.68+0.32*hardness(tr.MatType)
    p.STPhone=phone
    p.STPreviousHand=nil
    p:SetNW2Entity("st.device",phone)
    p:SetNW2Bool("st.away",true)
    p:SetNW2Bool("st.placed",true)
    p:SetNW2Bool("st.landed",true)
    p:SetNW2Int("st.hits",0)
    p:SetNW2Int("st.peak",0)
    p:SetNW2Float("st.impact",0)
    p:SetNW2Float("st.caught",0)
    p:SetNW2Float("st.miss",0)
    p:SetNW2Float("st.hammerSwing",0)
    if p:IsPlayer() then
        if not p:HasWeapon(ST.HammerClass) then p:Give(ST.HammerClass,true) end
        p:SelectWeapon(ST.HammerClass)
    end
    phone:EmitSound("physics/plastic/plastic_box_impact_soft1.wav",54,119,0.42)
    return phone
end
util.AddNetworkString("SmashTube.Place")
net.Receive("SmashTube.Place",function(bits,p)
    if bits==0 then ST.PlacePhone(p) end
end)

-- The server owns the target, contact point, charge time and damage. Lock
-- the point on release, then check access again at the end of the swing.
function ST.HammerAction(p,pressed)
    local now,phone=CurTime(),p.STPhone
    if not IsValid(phone) or not phone.Placed or not p:Alive() or p:InVehicle() then return end
    if pressed then
        if p.STHammer or p.STSwing or now<(p.STActionAt or 0) then return end
        p.STHammer=now
        p:SetNW2Float("st.hammerStart",now)
        return
    end
    if not p.STHammer then return end
    local power=math.Clamp((now-p.STHammer)/ST.Windup,0,1)
    p.STHammer=nil
    p:SetNW2Float("st.hammerStart",0)
    local _,hit=ST.HammerAim(p,phone)
    local swing={device=phone}
    p.STSwing=swing
    p.STActionAt=now+ST.SwingTime+ST.Recovery
    p:SetNW2Float("st.hammerSwing",now)
    p:SetNW2Float("st.hammerPower",power)
    p:SetNW2Vector("st.hammerTarget",hit or vector_origin)
    p:EmitSound("weapons/iceaxe/iceaxe_swing1.wav",56,126-power*24,0.18+0.38*power)
    timer.Simple(ST.SwingTime,function()
        if not IsValid(p) or p.STSwing~=swing then return end
        p.STSwing=nil
        if not p:Alive() or p:InVehicle() or not IsValid(phone) or p.STPhone~=phone then return end
        local point=hit and phone:LocalToWorld(hit)
        if not point or not ST.CanReach(p,phone) or phone:GetUp():Dot(p:EyePos()-point)<=0
            or util.TraceLine({start=p:EyePos(),endpos=point,filter={p,phone},mask=MASK_SOLID}).Hit then
            p:SetNW2Float("st.miss",CurTime())
            return
        end
        local speed=193+527*power^1.42
        registerHit(p,phone,speed,hit,phone.SupportFactor,point,phone:GetUp())
        phone:EmitSound("physics/metal/metal_solid_impact_hard1.wav",61+9*power,132-18*power,0.17+power*0.32)
        p:ViewPunch(Angle(-0.15-0.65*power,0,0.2*power))
    end)
end

function ST.Contact(phone,data)
    if phone.Placed then return end
    local p=phone:GetOwner()
    if not IsValid(p) or p.STPhone~=phone then return end
    -- First contact ends the clean catch window, including soft landings.
    if not phone.Landed then p:SetNW2Bool("st.landed",true) end
    phone.Landed=true
    p:SetNW2Int("st.streak",0)
    local speed=math.abs(data.OurOldVelocity:Dot(data.HitNormal))
    if speed < 65 or CurTime() < (phone.NextHit or 0) then return end
    phone.NextHit=CurTime()+0.09
    local id=data.TheirSurfaceProps
    local surface=id and id>=0 and util.GetSurfaceData(id)
    local normal=data.HitNormal
    if data.OurOldVelocity:Dot(normal)>0 then normal=-normal end
    registerHit(p,phone,speed,phone:WorldToLocal(data.HitPos),
        hardness(surface and surface.material),data.HitPos,normal)
end

function ST.Flick(p,a,now)
    if not p.STMotion then return vector_origin end
    local age=now-(p.STGripAt or -1)
    local gain=math.Clamp((0.16-age)/0.08,0,1)
    local v=p.STMotion
    if v:Length()<14 or gain==0 then return vector_origin end
    local aim=a:Right()*v.x+a:Up()*v.y+a:Forward()*(v.z+v:Length()*0.55)
    return aim*gain*2.35
end

local function release(p,mode,force)
    if not held(p) or p.STAction or p.STSwing or CurTime()<(p.STNextDrop or 0) then return end
    clearCharge(p)
    local eye,a=p:EyePos(),p:EyeAngles()
    local d,r=p:GetNW2Vector("st.offset"),p:GetNW2Vector("st.rotation")
    local pos,velocity,spin
    if mode=="gesture" then
        pos,velocity,spin=ST.GesturePlan(p,force.x,force.y,d,force.overhand)
        if not pos then return end
    elseif mode=="throw" then
        pos,velocity,spin=ST.ThrowPlan(p,force)
        if not pos then return end
    else
        local goal=ST.GripTarget(eye,a,d,false)
        local box=ST.Device.hull
        local tr=util.TraceHull({start=eye,endpos=goal,mins=-box,maxs=box,filter=p,mask=MASK_SOLID})
        if tr.StartSolid or tr.HitPos:DistToSqr(eye)<25 then return end
        pos,velocity,spin=tr.HitPos,p:GetVelocity(),Vector(20,25,5)
    end
    local phone=ents.Create("st_handset")
    if not IsValid(phone) then return end
    local rot=Angle(a.p+10+r.x*44,a.y+13+r.y*60,-5)
    phone:SetOwner(p)
    phone:SetPos(pos)
    phone:SetAngles(rot:Right():AngleEx(-rot:Forward()))
    phone:Spawn()
    local phys=phone:GetPhysicsObject()
    if not IsValid(phys) then phone:Remove() return end
    if mode=="drop" and p:GetInfoNum("st_classic",0)==1 and p:KeyDown(IN_WALK) then
        local flick=ST.Flick(p,a,CurTime())
        velocity=velocity+flick
        spin=spin+Vector(flick:Dot(a:Up()),-flick:Dot(a:Right()),0)
    elseif mode=="toss" then
        velocity=velocity+Vector(0,0,295)
        spin=Vector(370,0,22)
    end
    phys:SetVelocity(velocity)
    phys:AddAngleVelocity(spin)
    phone.ReachAt=CurTime()+0.23
    p.STPhone=phone
    p:SetNW2Entity("st.device",phone)
    p:SetNW2Int("st.vertical",math.Round(velocity.z))
    p:SetNW2Bool("st.landed",false)
    p:SetNW2Bool("st.away",true)
    p:SetNW2Int("st.hits",0)
    p:SetNW2Int("st.peak",0)
    p:SetNW2Float("st.caught",0)
    p:EmitSound("buttons/lightswitch2.wav",52,145,0.35)
end

hook.Add("PlayerUse","ST.PreventEnginePickup",function(_,ent)
    if IsValid(ent) and ent:GetClass()=="st_handset" then return false end
end)

local function grab(p)
    local phone=p.STPhone
    if not IsValid(phone) or CurTime()<phone.ReachAt or not ST.CanReach(p,phone) then return end
    if not phone.Landed then
        local n=p:GetNW2Int("st.streak")+1
        p:SetNW2Int("st.streak",n)
        p:SetNW2Int("st.best",math.max(n,p:GetNW2Int("st.best")))
        p:SetNW2Float("st.caught",CurTime())
        p:EmitSound("buttons/button15.wav",62,math.min(150,90+n*7),0.6)
    else
        p:EmitSound("buttons/lightswitch2.wav",55,110,0.5)
    end
    removePhone(p)
    p.STNextDrop=CurTime()+0.19
end

hook.Add("KeyPress","ST.Play",function(p,key)
    if not p:Alive() or p:InVehicle() then return end
    if key==IN_RELOAD and CurTime()>=(p.STResetAt or 0) then
        fresh(p)
        p.STResetAt=CurTime()+1
    elseif key==IN_USE then
        grab(p)
    elseif key==IN_ATTACK and IsValid(p.STPhone) and p.STPhone.Placed then
        ST.HammerAction(p,true)
    elseif key==IN_ATTACK2 and p.STCharge then
        clearCharge(p)
    elseif held(p) and not p.STAction and not p.STSwing then
        local classic=p:GetInfoNum("st_classic",0)==1
        if key==IN_ATTACK and classic
            and not p:KeyDown(IN_ATTACK2) and not p:KeyDown(IN_WALK) then
            p.STCharge=CurTime()
            p:SetNW2Float("st.charge",p.STCharge)
        elseif key==IN_ATTACK2 and classic and not p:KeyDown(IN_WALK) then
            release(p,"toss")
        end
    end
end)

hook.Add("KeyRelease","ST.Throw",function(p,key)
    if key==IN_ATTACK and p.STHammer then ST.HammerAction(p,false) return end
    if key~=IN_ATTACK or not p.STCharge then return end
    local power=ST.ThrowPower(CurTime()-p.STCharge)
    clearCharge(p)
    if p:GetInfoNum("st_classic",0)==1 and p:KeyDown(IN_WALK) then return end
    if not p:KeyDown(IN_ATTACK2) then release(p,"throw",power) end
end)

util.AddNetworkString("SmashTube.Drop")
net.Receive("SmashTube.Drop",function(bits,p)
    if not held(p) or p.STCharge or p.STAction or p.STSwing then return end
    if bits==24 and p:KeyDown(IN_WALK) then
        local x,y,z=net.ReadInt(8),net.ReadInt(8),net.ReadInt(8)
        local d=Vector(math.max(-127,x),math.max(-127,y),math.max(-127,z))/127
        if d:DistToSqr(p:GetNW2Vector("st.offset"))>0.01 then
            ST.HandMotion(p,CurTime(),d)
            p:SetNW2Vector("st.offset",d)
        end
    elseif bits~=0 and bits~=24 then return end
    release(p,"drop")
end)

local function strike(p,power)
    local a=p:EyeAngles()
    local _,_,tr,hit=ST.StrikeTrace(p,p:EyePos(),a,p:GetNW2Vector("st.rotation"))
    if not tr then
        p:SetNW2Float("st.miss",CurTime())
        return
    end
    local forward=a:Forward()
    local motion=p:GetVelocity()+forward*(202+power*475)
    local speed=math.max(0,-motion:Dot(tr.HitNormal))
    if speed<65 then return end
    p:SetNW2Int("st.hits",0)
    p:SetNW2Int("st.peak",0)
    p:SetNW2Float("st.caught",0)
    registerHit(p,p,speed,hit,hardness(tr.MatType),tr.HitPos,tr.HitNormal)
    p:ViewPunch(Angle(-0.7-power*2,0.3,power*1.3))
    if IsValid(tr.Entity) and tr.Entity:GetClass()=="prop_physics" then
        local body=tr.Entity:GetPhysicsObject()
        if IsValid(body) and body:IsMotionEnabled() then
            body:ApplyForceOffset(forward*(speed*ST.Device.mass),tr.HitPos)
        end
    end
end

local function kick(p,device,power)
    if not ST.CanKick(p,device) then return end
    local body=device:GetPhysicsObject()
    if not IsValid(body) then return end
    local forward=Angle(0,p:EyeAngles().y,0):Forward()
    local speed=230+power*395+math.Clamp(p:GetVelocity():Dot(forward),0,180)
    body:Wake()
    body:SetVelocity(forward*speed+Vector(0,0,78+power*126))
    body:AddAngleVelocity(Vector(170+power*410,85,110))
    device.ReachAt=CurTime()+0.26
    device.NextHit=CurTime()+0.065
    -- A kicked phone has already touched the ground. It cannot earn a clean catch.
    p:SetNW2Int("st.hits",0)
    p:SetNW2Int("st.peak",0)
    p:SetNW2Float("st.impact",0)
    p:ViewPunch(Angle(-1-power,0,-0.6))
    device:EmitSound("physics/plastic/plastic_box_impact_hard1.wav",66,124,0.72)
end

-- Keep the original target through the windup. A pickup/reset cancels the action.
function ST.SurfaceAction(p,phase)
    if phase==0 then
        p.STAction=nil
        p:SetNW2Float("st.drawback",0)
        return
    end
    if not p:Alive() or p:InVehicle() then return end
    local now=CurTime()
    if phase==1 then
        if p.STCharge or p.STAction or p.STSwing or now<(p.STActionAt or 0) then return end
        local device=p.STPhone
        if IsValid(device) and not ST.CanKick(p,device) then return end
        local action={start=now,device=device}
        p.STAction=action
        p:SetNW2Float("st.drawback",now)
        timer.Simple(5,function()
            if IsValid(p) and p.STAction==action then ST.SurfaceAction(p,0) end
        end)
        return
    end
    local action=p.STAction
    if phase~=2 or not action then return end
    ST.SurfaceAction(p,0)
    local power=math.Clamp((now-action.start)/ST.Windup,0,1)
    p.STActionAt=now+ST.SwingTime+ST.Recovery
    p.STSwing=action
    if not action.device then
        p:SetNW2Float("st.swing",now)
        p:SetNW2Float("st.power",power)
    end
    timer.Simple(ST.SwingTime,function()
        if not IsValid(p) or p.STSwing~=action then return end
        p.STSwing=nil
        if not p:Alive() or p:InVehicle() or action.device~=p.STPhone then return end
        if action.device then
            kick(p,action.device,power)
        elseif held(p) then
            strike(p,power)
        end
    end)
end

util.AddNetworkString("SmashTube.Surface")
net.Receive("SmashTube.Surface",function(bits,p)
    if bits==2 then ST.SurfaceAction(p,net.ReadUInt(2)) end
end)

-- Sweep between actual hand samples, not along the crosshair. Only a fast
-- movement into a surface can damage the device. Rotation alone never counts.
local sweepBox=Vector(1.42,1.42,2.48)
function ST.Sweep(p,d,now)
    if not held(p) or p.STCharge or p.STAction or p.STSwing or p:GetInfoNum("st_classic",0)==1 then return end
    local eye,a=p:EyePos(),p:EyeAngles()
    local prev=p.STPreviousHand
    local goal=ST.GripTarget(eye,a,d,true)
    local last=p:GetNW2Vector("st.offset")
    local start=ST.GripTarget(eye,a,last)
    local dt=0.065
    if prev and now-prev.time<0.125 and prev.pos:DistToSqr(eye)<42^2 then
        start=prev.pos
        dt=math.max(now-prev.time,0.035)
        last=prev.offset
    end
    local path={start=eye,endpos=start,mins=-sweepBox,maxs=sweepBox,filter=p,mask=MASK_SOLID}
    local safe=util.TraceHull(path)
    path.start=safe.HitPos
    path.endpos=goal
    local tr=util.TraceHull(path)
    p.STPreviousHand={time=now,pos=tr.HitPos,offset=d}
    if not tr.Hit or tr.StartSolid or tr.HitSky or safe.StartSolid or (p.STRebound or 0)>now then return end
    if (d-last):LengthSqr()<0.015 then return end
    if IsValid(tr.Entity) and (tr.Entity:IsPlayer() or tr.Entity:IsNPC() or tr.Entity:IsNextBot()) then return end
    local incoming=(goal-start)/dt
    local normal=tr.HitNormal
    local speed=math.min(680,-incoming:Dot(normal)*2.7)
    if speed<122 then return end
    -- Project the contact normal into screen space to choose the leading edge.
    local twist=p:GetNW2Vector("st.rotation")
    local rot=Angle(a.p+10+twist.x*44,a.y+13+twist.y*60,-5)
    local x,y=-normal:Dot(rot:Right()),-normal:Dot(rot:Up())
    local k=math.max(math.abs(x),math.abs(y),0.18)
    local hit=Vector(ST.Device.half.x*x/k,ST.Device.half.y*y/k,normal:Dot(rot:Forward())*ST.Device.half.z)
    p.STRebound=now+0.24
    p:SetNW2Float("st.rebound",now)
    p:SetNW2Vector("st.normal",normal)
    p:SetNW2Float("st.caught",0)
    p:SetNW2Int("st.hits",0)
    p:SetNW2Int("st.peak",0)
    local offset=math.abs(normal.x)*sweepBox.x+math.abs(normal.y)*sweepBox.y+math.abs(normal.z)*sweepBox.z
    registerHit(p,p,speed,hit,hardness(tr.MatType),tr.HitPos-normal*offset,normal)
    p:ViewPunch(Angle(-speed*0.002,0,0))
end

function ST.Gesture(p,toss,x,y,d,armed)
    local now=CurTime()
    if not held(p) or p.STAction or p.STSwing or p.STCharge or p:GetInfoNum("st_classic",0)==1
        or now<(p.STNextGesture or 0) or now<(p.STRebound or 0) then return end
    p.STNextGesture=now+0.12
    if toss then release(p,"toss") return end
    if x*x+y*y<ST.ThrowThreshold^2 then return end
    ST.Sweep(p,d,now)
    if now<(p.STRebound or 0) then return end
    p:SetNW2Vector("st.offset",d)
    p.STPreviousHand=nil
    release(p,"gesture",{x=x,y=y,overhand=armed})
end

util.AddNetworkString("SmashTube.Gesture")
net.Receive("SmashTube.Gesture",function(bits,p)
    if bits~=48 then return end
    local toss,armed=net.ReadBool(),net.ReadBool()
    local x,y=net.ReadInt(11),net.ReadInt(11)
    local dx,dy,dz=net.ReadInt(8),net.ReadInt(8),net.ReadInt(8)
    local d=Vector(math.max(-127,dx),math.max(-127,dy),math.max(-127,dz))/127
    ST.Gesture(p,toss,x,y,d,armed)
end)
