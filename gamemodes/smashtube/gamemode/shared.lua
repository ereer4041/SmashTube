DeriveGamemode("base")

GM.Name = "SmashTube"
GM.Author = "SmashTube"
GM.Website = "https://github.com/ereer4041/SmashTube"

SmashTube = SmashTube or {}
SmashTube.Version = "0.0.3-dev.8"

function SmashTube.CanReach(ply, phone)
    local eye = ply:EyePos()
    local delta = phone:GetPos() - eye
    local dist = delta:Length()
    if dist > 88 or delta:Dot(ply:GetAimVector()) < dist * 0.55 then return false end
    return not util.TraceLine({start=eye, endpos=phone:GetPos(), filter={ply,phone}, mask=MASK_SOLID}).Hit
end

local ST = SmashTube
ST.HammerClass="weapon_st_hammer"
-- 1 Source unit = 25.4 mm. Keep the body, damage and contact tests in sync.
ST.Device={name="iPhone 6s",finish="Space Gray",mass=0.143,
    half=Vector(33.55,69.15,3.55)/25.4, hull=Vector(3.1,3.1,3.1)}
include("sh_screen.lua")
include("sh_spall.lua")
local half=ST.Device.half
-- View aim, strength and launch point are shared by the preview and server.
ST.ChargeTime=1.15
function ST.ThrowPower(elapsed)
    local t=math.Clamp(elapsed/ST.ChargeTime,0,1)
    return t*(0.38+0.62*t)
end

local launchHull=ST.Device.hull
function ST.ThrowPlan(p,power)
    local eye,a=p:EyePos(),p:EyeAngles()
    local goal=eye+a:Forward()*18+a:Right()*4-a:Up()*2.5
    local tr=util.TraceHull({start=eye,endpos=goal,mins=-launchHull,maxs=launchHull,filter=p,mask=MASK_SOLID})
    if tr.StartSolid or tr.HitPos:DistToSqr(eye)<25 then return end
    local speed=32+803*power
    local v=p:GetVelocity()+a:Forward()*speed
    local spin=Vector(50+720*power,12+60*power,18+75*power)
    return tr.HitPos,v,spin
end

-- Sweep short sections of the flight. VPhysics handles the actual impacts.
local radius=Vector(1.75,1.75,1.75)
function ST.Flight(p,pos,velocity)
    local points={pos}
    local gravity=physenv.GetGravity()
    local args={filter=p,mins=-radius,maxs=radius,mask=MASK_SOLID}
    for i=1,100 do
        local dt=i<=6 and 0.009 or i<=37 and 0.045 or 0.09
        local nextV=velocity*(1-0.1*dt)+gravity*dt
        args.start=pos
        args.endpos=pos+(velocity+nextV)*(dt*0.5)
        local tr=util.TraceHull(args)
        pos,velocity=tr.HitPos,nextV
        points[#points+1]=pos
        if tr.Hit then return points,not tr.HitSky and not tr.StartSolid end
    end
    return points,false
end

-- Mouse travel over a stroke, in scaled input units.
ST.ThrowThreshold = 100
ST.ThrowCap = 540

-- Separate the intent to let go from the amount of energy in a throw.
-- Leave room for a gentle toss before ramping up to the old maximum.
function ST.SwipePower(magnitude)
    local t=math.Clamp((magnitude-ST.ThrowThreshold)/(ST.ThrowCap-ST.ThrowThreshold),0,1)
    return t*(0.22+0.78*t)
end

function ST.SwipeVelocity(view,x,y,overhand)
    local magnitude=math.sqrt(x*x+y*y)
    if magnitude<ST.ThrowThreshold then return end
    local strength=ST.SwipePower(magnitude)
    local lateral,vertical=x/magnitude,y/magnitude
    local direction=view:Forward()+view:Right()*lateral+view:Up()*vertical
    local speed=32+803*strength
    local spin=Vector(340*vertical,-340*lateral,80)*(0.12+0.88*strength)
    local kind="swing"
    if overhand and -vertical>0.6 then
        -- Pitch forward from a raised hand. Preserve sideways steering.
        direction=view:Forward()+view:Right()*lateral+view:Up()*0.10
        spin=Vector(530,-260*lateral,45)*(0.12+0.88*strength)
        kind="pitch"
    elseif vertical>0.92 then
        direction=Vector(0,0,1)+view:Right()*lateral
        speed=50+385*strength
        kind="lob"
    end
    return direction:GetNormalized()*speed,spin,kind
end

function ST.Extension(d)
    return 6.4*math.min(1,d.x*d.x+d.y*d.y)
end

function ST.GripTarget(eye,a,d,swing)
    local goal=eye+a:Forward()*(18.4+d.z*4.3+(swing and ST.Extension(d) or 0))+a:Right()*(5.2+d.x*8.6)+a:Up()*(-3.2+d.y*6.6)
    if not swing then return goal end
    -- Keep the grip in view while drawing back and reading the arc.
    return goal - a:Forward()*math.max(0,d.y)*6 + a:Up()*math.max(0,d.y)*2
end

-- Same quantized hand position, velocity and collision sweep on both sides.
function ST.GesturePlan(p,x,y,d,overhand)
    local eye,a=p:EyePos(),p:EyeAngles()
    local velocity,spin,kind=ST.SwipeVelocity(a,x,y,overhand)
    if not velocity then return end
    local tr=util.TraceHull({start=eye,endpos=ST.GripTarget(eye,a,d,true),
        mins=-launchHull,maxs=launchHull,filter=p,mask=MASK_SOLID})
    if tr.StartSolid or tr.HitPos:DistToSqr(eye)<25 then return end
    return tr.HitPos,p:GetVelocity()+velocity,spin,kind
end

ST.SwingTime = 0.12
ST.Recovery = 0.29
ST.Windup = 0.63
include("sh_place.lua")

-- Sweep the centre and the edges along the direction of the hand. Both the
-- animation and contact test use the first point that actually meets a surface.
function ST.StrikeTrace(p, eye, view, twist)
    local f = view:Forward()
    local rot = Angle(view.p + 16 + twist.x*38, view.y + 22 + twist.y*45, -12)
    local face = rot:Right():AngleEx(-rot:Forward())
    local aim = eye + view:Right()*1.3 - view:Up()*0.8
    local depth, contact, point = 30
    local xAxis, yAxis = face:Forward(), -face:Right()
    for x=-1,1 do
        for y=-1,1 do
            local offset = xAxis*(x*half.x) + yAxis*(y*half.y)
            local origin = aim + offset
            local tr = util.TraceLine({start=origin,endpos=origin+f*30,filter=p,mask=MASK_SOLID})
            if tr.StartSolid then return nil, face end
            if tr.Hit and tr.Fraction*30 < depth then
                depth = tr.Fraction*30
                contact = tr
                point = Vector(x*half.x, y*half.y, face:Up():Dot(tr.HitNormal)>0 and -half.z or half.z)
            end
        end
    end
    if depth<6 then return nil, face end
    if contact and (contact.HitSky or (IsValid(contact.Entity) and
        (contact.Entity:IsPlayer() or contact.Entity:IsNPC() or contact.Entity:IsNextBot()))) then
        contact=nil
    end
    return aim + f*(depth-0.24), face, contact, point
end

function ST.CanKick(p, device)
    if p:GetNW2Bool("st.placed") then return false end
    if not IsValid(device) or not p:OnGround() or not p:GetNW2Bool("st.landed") then return false end
    local delta=device:GetPos()-p:GetPos()
    if delta.z < -12 or delta.z > 14 or delta:Length2D()>43 then return false end
    if not ST.CanReach(p,device) then return false end
    local tr=util.TraceLine({start=p:GetPos()+Vector(0,0,7),endpos=device:GetPos(),
        filter={p,device},mask=MASK_SOLID})
    return not tr.Hit and device:GetVelocity():Length()<100
end

local phone = {Type="anim", Base="base_anim", PrintName=ST.Device.name, Spawnable=false}
if SERVER then
    function phone:Initialize()
        self:SetModel("models/props_lab/clipboard.mdl")
        self:PhysicsInitBox(-half,half)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:EnableCustomCollisions(true)
        self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        self:DrawShadow(false)
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then
            phys:SetMass(ST.Device.mass)
            phys:SetMaterial("plastic_barrel")
            -- Stock box drag flattens a face-down fall at ~600 HU/s.
            -- Leave VPhysics damping, gravity and server-wide limits untouched.
            phys:EnableDrag(false)
            phys:Wake()
        end
    end
    -- Only the owner needs telemetry. Keep it visible even outside the phone's PVS.
    function phone:Think()
        local p=self:GetOwner()
        if self.Landed or not IsValid(p) or p.STPhone~=self then return end
        local phys=self:GetPhysicsObject()
        if IsValid(phys) then
            p:SetNW2Int("st.vertical", math.Round(phys:GetVelocity().z))
        end
        self:NextThink(CurTime()+0.075)
        return true
    end
    function phone:PhysicsCollide(data)
        SmashTube.Contact(self,data)
    end
    function phone:OnRemove()
        local p=self:GetOwner()
        if IsValid(p) and p.STPhone==self then
            p.STPhone=nil
            p:SetNW2Bool("st.away",false)
            p:SetNW2Bool("st.placed",false)
            p:SetNW2Entity("st.device",NULL)
            p.STHammer=nil
            p:SetNW2Float("st.hammerStart",0)
            if self.Placed and p:IsPlayer() then p:StripWeapon(ST.HammerClass) end
        end
    end
else
    function phone:Draw()
        local pos = self:GetPos()
        SmashTube.DrawPhone(pos,self:GetAngles(),0,pos:DistToSqr(EyePos())<160^2,self:GetOwner())
    end
end
scripted_ents.Register(phone,"st_handset")
