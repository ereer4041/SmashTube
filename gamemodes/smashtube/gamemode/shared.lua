DeriveGamemode("base")

GM.Name = "SmashTube"
GM.Author = "SmashTube"
GM.Website = "https://github.com/ereer4041/SmashTube"

SmashTube = SmashTube or {}
SmashTube.Version = "0.0.2-dev.7"

function SmashTube.CanReach(ply, phone)
    local eye = ply:EyePos()
    local delta = phone:GetPos() - eye
    local dist = delta:Length()
    if dist > 88 or delta:Dot(ply:GetAimVector()) < dist * 0.55 then return false end
    return not util.TraceLine({start=eye, endpos=phone:GetPos(), filter={ply,phone}, mask=MASK_SOLID}).Hit
end

local ST = SmashTube
-- View aim, strength and launch point are shared by the preview and server.
ST.ChargeTime=1.15
function ST.ThrowPower(elapsed)
    local t=math.Clamp(elapsed/ST.ChargeTime,0,1)
    return t*(0.38+0.62*t)
end

local launchHull=Vector(3.6,3.6,3.6)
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
local radius=Vector(2,2,2)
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

-- Gestures use a short time window, independent of render and packet rates.
ST.ThrowThreshold = 116
ST.ThrowCap = 620

-- Separate the intent to let go from the amount of energy in a throw.
-- Leave room for a gentle toss before ramping up to the old maximum.
function ST.SwipePower(magnitude)
    local t=math.Clamp((magnitude-ST.ThrowThreshold)/(ST.ThrowCap-ST.ThrowThreshold),0,1)
    return t*(0.22+0.78*t)
end

function ST.SwipeVelocity(view,x,y,armed)
    local magnitude=math.sqrt(x*x+y*y)
    if magnitude<ST.ThrowThreshold then return end
    local strength=ST.SwipePower(magnitude)
    local direction=(view:Forward()*0.94 + view:Right()*(x/magnitude)
        + view:Up()*(y/magnitude)):GetNormalized()
    local speed=32+803*strength
    local spin=Vector(340*y/magnitude,-340*x/magnitude,80)*(0.12+0.88*strength)
    if armed and y < -105 and -y > math.abs(x)*0.45 then
        -- A downward stroke from the shoulder is a forward pitch.
        local aim=Angle(math.Clamp(view.p-8,-85,85),view.y,0)
        return aim:Forward()*(155+680*math.sqrt(strength)),Vector(220+450*strength,0,45)
    end
    if y>=170 and math.abs(x)<=y*0.42 then
        -- World up even if the player is already looking skyward.
        local lift=math.Clamp((y-170)/450,0,1)
        return Vector(0,0,155+280*lift),Vector(145+500*lift,0,25)
    end
    return direction*speed,spin
end

function ST.Extension(d)
    return 6.4*math.min(1,d.x*d.x+d.y*d.y)
end

function ST.GripTarget(eye,a,d,swing)
    local goal=eye+a:Forward()*(18.4+d.z*4.3+(swing and ST.Extension(d) or 0))+a:Right()*(5.2+d.x*8.6)+a:Up()*(-3.2+d.y*6.6)
    if not swing then return goal end
    local level=Angle(0,a.y,0)
    local rise=math.Clamp((d.y-0.18)/0.82,0,1)
    local shoulder=math.Clamp((d.x-0.28)/0.55,0,1)
    local overhead=eye+level:Forward()*(5-12*shoulder)+level:Right()*(3+8*d.x)+Vector(0,0,15-6*shoulder)
    local low=math.Clamp((-d.y-0.55)/0.45,0,1)
    if a.p<20 then goal=goal-level:Forward()*low*7-Vector(0,0,low*7) end
    return LerpVector(rise*rise*(3-2*rise),goal,overhead)
end

ST.SwingTime = 0.12
ST.Recovery = 0.29
ST.Windup = 0.63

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
            local offset = xAxis*(x*1.52) + yAxis*(y*3.13)
            local origin = aim + offset
            local tr = util.TraceLine({start=origin,endpos=origin+f*30,filter=p,mask=MASK_SOLID})
            if tr.StartSolid then return nil, face end
            if tr.Hit and tr.Fraction*30 < depth then
                depth = tr.Fraction*30
                contact = tr
                point = Vector(x*1.52, y*3.13, face:Up():Dot(tr.HitNormal)>0 and -0.2 or 0.2)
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
    if not IsValid(device) or not p:OnGround() or not p:GetNW2Bool("st.landed") then return false end
    local delta=device:GetPos()-p:GetPos()
    if delta.z < -12 or delta.z > 14 or delta:Length2D()>43 then return false end
    if not ST.CanReach(p,device) then return false end
    local tr=util.TraceLine({start=p:GetPos()+Vector(0,0,7),endpos=device:GetPos(),
        filter={p,device},mask=MASK_SOLID})
    return not tr.Hit and device:GetVelocity():Length()<100
end

local phone = {Type="anim", Base="base_anim", PrintName="ST / Drop test", Spawnable=false}
if SERVER then
    function phone:Initialize()
        self:SetModel("models/props_lab/clipboard.mdl")
        self:PhysicsInitBox(Vector(-1.54,-3.15,-0.23),Vector(1.54,3.15,0.23))
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:EnableCustomCollisions(true)
        self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        self:DrawShadow(false)
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then
            phys:SetMass(0.22)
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
        end
    end
else
    function phone:Draw()
        local pos = self:GetPos()
        SmashTube.DrawPhone(pos,self:GetAngles(),0,pos:DistToSqr(EyePos())<160^2,self:GetOwner())
    end
end
scripted_ents.Register(phone,"st_handset")
