local ST = SmashTube
local prefix = "ValveBiped.Bip01_R_"
local up = Vector(0,0,1)
local hull = ST.Device.hull
local states = setmetatable({}, {__mode="k"})

-- Screen coordinates in Source units: right, top, toward the viewer.
local function grip(ent, pos, a, shoulder, side, open)
    local right, top, front = a:Forward(), -a:Right(), a:Up()
    local function point(x,y,z)
        return pos + right*(x*0.87) + top*(y*0.90) + front*(z*0.96)
    end
    local function bone(name, start, finish, rollAxis)
        local id = ent:LookupBone(prefix .. name)
        if not id or not ent:GetBoneMatrix(id) then return end
        local direction = (finish-start):GetNormalized()
        local m = Matrix()
        m:SetTranslation(start)
        m:SetAngles(direction:AngleEx(rollAxis))
        ent:SetBoneMatrix(id,m)
    end

    local wrist = point(3.26,-3.68,1.54)
    local axis = (wrist - shoulder):GetNormalized()
    local pole = side * 0.72 - up
    local bend = pole - axis * pole:Dot(axis)
    if bend:LengthSqr() < 0.001 then bend = axis:Cross(side) end
    bend:Normalize()
    local scale = wrist:Distance(shoulder)
    local elbow = (shoulder + wrist)*0.5 + bend * math.sqrt(math.max(0,11.65^2 - scale^2*0.25))
    local twist = (elbow - shoulder):GetNormalized():Cross(-bend)
    local fore = (wrist - elbow):GetNormalized()
    local palm = point(2.12,-1.53,-2.13)
    local foreUp = top:Cross(palm-wrist):GetNormalized()
    bone("UpperArm",shoulder,elbow,twist)
    bone("Shoulder",LerpVector(0.13,shoulder,elbow),elbow,twist)
    bone("Bicep",LerpVector(0.47,shoulder,elbow),elbow,twist)
    bone("Elbow",elbow,wrist,foreUp)
    bone("Forearm",elbow,wrist,foreUp)
    bone("Ulna",(wrist+elbow)*0.5,wrist,foreUp)
    bone("Wrist",wrist,wrist+fore,foreUp)
    bone("Hand",wrist,palm,-top)

    -- Three fingers wrap around the far edge. The thumb rests along the bezel.
    for i=1,4 do
        local name = "Finger" .. i
        local y = 0.90 - i*0.83
        local curl = i==2 and 0.04 or i==3 and 0.13 or 0
        local spread = (2.5-i)*0.06
        local root = point(1.29,y,-0.73)
        local mid = point(-0.51,y+spread*0.55,-0.64)
        local tip = point(-1.83,y+spread,-0.35)
        local nail = point(-1.65+curl,y+spread+0.06,0.48)
        if i==4 then
            -- Support the bottom of the phone on the little finger.
            root=point(1.98,-3.31,-0.23)
            mid=point(0.92,-3.45,-0.26)
            tip=point(0.12,-3.49,-0.14)
            nail=point(-0.69,-3.37,0.14)
        end
        if open and open>0 then
            local spread = (2.5-i)*0.18
            local dir = (-right*0.68 - front + top*spread):GetNormalized()
            mid = LerpVector(open,mid,root+dir*1.52)
            tip = LerpVector(open,tip,root+dir*2.58)
            nail = LerpVector(open,nail,root+dir*3.35)
        end
        bone(name,root,mid,i==4 and -front or -top)
        bone(name.."1",mid,tip,i==4 and -front or -top)
        bone(name.."2",tip,nail,i==4 and -front or -top+right*0.28)
    end
    local t0,t1,t2 = point(2.84,-2.60,1.07),point(2.49,-1.54,0.70),point(2.01,-0.56,0.53)
    if open and open>0 then
        t1 = t1 + right*(open*0.58)
        t2 = t2 + right*(open*1.31)
    end
    bone("Finger0",t0,t1,-right)
    bone("Finger01",t1,t2,-right)
    bone("Finger02",t2,point(1.52+2*(open or 0),0.33,0.45),-right)
end

local function solve(ply, eye, view, first)
    local v = states[ply]
    if not v then
        v = {last = view, sway = Vector(), offset = Vector(), rotation = Vector(), step=0}
        states[ply] = v
    end
    if v.frame ~= FrameNumber() then
        v.frame = FrameNumber()
        local dt = math.min(FrameTime(),0.05)
        local d = first and ST.Offset or ply:GetNW2Vector("st.offset")
        local r = first and ST.Rotation or ply:GetNW2Vector("st.rotation")
        local smooth = 1 - math.exp(-dt * (first and 22 or 14))
        v.offset = LerpVector(smooth, v.offset, d)
        v.rotation = LerpVector(smooth, v.rotation, r)
        local speed = math.min(ply:GetVelocity():Length2D()/180,1.6)
        v.step = v.step + dt * 9 * speed
        v.sway:Mul(math.exp(-dt * 10))
        v.sway.x = math.Clamp(v.sway.x + math.AngleDifference(view.y, v.last.y)*0.11,-2.4,2.4)
        v.sway.y = math.Clamp(v.sway.y + math.AngleDifference(view.p, v.last.p)*0.1,-2,2)
        v.last = Angle(view)
        -- Focus on the glass without changing mouse sensitivity or launch speed.
        local look=first and (ST.InspectFront() or ST.InspectBack())
        local strength=look and 1 or 0
        v.focus=Lerp(1-math.exp(-dt*13),v.focus or 0,strength)
        v.bob = speed * 0.32
    end
    local d,r = v.offset, v.rotation
    local f,b,u = view:Forward(), view:Right(), view:Up()
    local charge=ply:GetNW2Float("st.charge")
    local windup=charge>0 and ST.ThrowPower(CurTime()-charge) or 0
    local dragging=ply:GetNW2Bool("st.dragging")
    if first then dragging=ST.Dragging() end
    local extension=dragging and ST.Extension(d) or 0
    local focus=v.focus or 0
    local rest=1-math.max(windup,math.min(1,d:Length2D()*1.8))
    local breath=CurTime()*1.85
    local steady=1-focus*0.78
    local x=(v.sway.x+math.sin(v.step)*v.bob+math.sin(breath*0.56)*0.06)*steady
    local y=(v.sway.y+math.cos(v.step*2)*v.bob+math.sin(breath)*0.10)*steady
    -- Ease from a relaxed grip to the shared launch point during the stroke.
    local target=ST.GripTarget(eye,view,d,dragging)-f*(windup*3.1)
        + b*(x+windup*2.6)+u*(y+windup*2)
        + (u*0.85-b*1.45-f*(3.25+d.z*0.82))*rest
    local close=eye+f*(9.3+d.z*1.35+0.80*r:LengthSqr())+b*(0.62+x)+u*(y-0.18)
    target=LerpVector(focus,target,close)
    -- Pull the device down as well as back, so it doesn't cover the view near a wall.
    local trace = {start=eye, endpos=target, mins=-hull, maxs=hull, filter=ply, mask=MASK_SOLID}
    local tr = util.TraceHull(trace)
    if tr.Hit then
        trace.endpos = tr.HitPos - u * ((1-tr.Fraction)*10)
        tr = util.TraceHull(trace)
    end
    local lean=rest*(1-focus)
    local rot = Angle(view.p + 10*(1-focus) + r.x*44 + math.sin(breath)*0.42*lean,
        view.y + 13 - rest*22 + focus*6 + r.y*60,
        view.r - 5*(1-focus) + v.sway.x*1.3*steady + math.sin(breath*0.67)*0.56*lean)
    local face = rot:Right():AngleEx(-rot:Forward())
    local pos=tr.HitPos
    local now=CurTime()
    local rebound=ply:GetNW2Float("st.rebound")
    if rebound>0 and now>=rebound and now<rebound+0.24 then
        local phase=(now-rebound)/0.24
        local travel=math.sin(phase*math.pi)*(1-phase)*4
        trace.endpos=pos+ply:GetNW2Vector("st.normal")*travel
        pos=util.TraceHull(trace).HitPos
    end
    local start=ply:GetNW2Float("st.drawback")
    local swing=ply:GetNW2Float("st.swing")
    local t=now-swing
    local lift=start>0 and math.Clamp((now-start)/ST.Windup,0,1) or 0
    local reach=0
    if swing>0 and t>=0 and t<ST.SwingTime+ST.Recovery then
        local dest,contactAng=ST.StrikeTrace(ply,eye,view,r)
        if dest then
            if t<ST.SwingTime then
                local q=t/ST.SwingTime
                reach=q*q
                lift=ply:GetNW2Float("st.power")*(1-reach)
            else
                reach=(1-(t-ST.SwingTime)/ST.Recovery)^3
            end
            pos=LerpVector(reach,pos,dest)
            face=LerpAngle(reach,face,contactAng)
        end
    end
    if lift>0 then
        trace.endpos=pos+(b*3.3+u*2.7-f*4)*lift
        pos=util.TraceHull(trace).HitPos
        face:RotateAroundAxis(face:Forward(),lift*18)
    end
    return pos, face, r.x*44, (pos-eye):Length(), math.max(reach,extension/6.4), windup
end

if IsValid(ST.Arms) then ST.Arms:Remove() end
local function armsModel()
    if IsValid(ST.Arms) then return ST.Arms end
    local arms = ClientsideModel("models/weapons/c_arms_citizen.mdl")
    if not IsValid(arms) then return end
    ST.Arms = arms
    arms.STCreated = FrameNumber()
    arms:SetNoDraw(true)
    arms:AddCallback("BuildBonePositions", function(ent, count)
        local p = ent.STPose
        if not p then return end
        for i=0,count-1 do
            local name = ent:GetBoneName(i)
            if name and name:find("_L_",1,true) then
                local m = Matrix()
                m:SetTranslation(p.shoulder)
                m:Scale(vector_origin)
                ent:SetBoneMatrix(i,m)
            end
        end
        grip(ent,p.pos,p.ang,p.shoulder,p.side,p.open)
        ent.STReady = true
    end)
    return arms
end

-- Keep the last grip relative to the camera. The server releases immediately,
-- so this short follow-through never delays the throw or moves the physics prop.
local hand = {}
-- Local inspection only. Keep the physics orientation and throwing hand unchanged.
function ST.InspectBack()
    local p=LocalPlayer()
    return ST.Active(p) and not p:GetNW2Bool("st.away") and input.IsKeyDown(KEY_B)
        and not input.IsMouseDown(MOUSE_LEFT) and not input.IsKeyDown(KEY_X)
        and not p:IsTyping() and not gui.IsGameUIVisible() and not vgui.CursorVisible()
end
function ST.InspectFront()
    return ST.Editing() and not ST.Classic() and input.IsMouseDown(MOUSE_RIGHT)
        and not input.IsMouseDown(MOUSE_LEFT) and not input.IsKeyDown(KEY_X)
end
local function releasePose(ply,eye,view)
    if not hand.time then return end
    local t = CurTime()-hand.time
    if t<0 or t>=0.36 then return end
    local open = 1-math.max(0,1-t/0.115)^2
    local down = math.max(0,(t-0.09)/0.27)^2
    local push = open*(1-down)
    local power = CurTime()<ST.ReleaseUntil and ST.ReleasePower or hand.power
    local pos, ang = LocalToWorld(hand.pos,hand.ang,eye,view)
    local rise = ply:GetNW2Int("st.vertical")>180 and 3.2 or 0
    local goal = pos + view:Forward()*((2+power*5)*push-7*down)
        + view:Right()*(3*down-power*3.8*push) + view:Up()*(rise*push-20*down)
    local tr = util.TraceHull({start=eye,endpos=goal,mins=-hull,maxs=hull,
        filter={ply,ply:GetNW2Entity("st.device")},mask=MASK_SOLID})
    ang:RotateAroundAxis(ang:Up(),-open*42)
    ang:RotateAroundAxis(ang:Forward(),open*25)
    return tr.HitPos, ang, push*power, open
end

hook.Add("PostDrawOpaqueRenderables","ST.FirstPerson",function(depth, sky, sky3d)
    if depth or sky3d then return end
    local ply = LocalPlayer()
    if not ST.Active(ply) or GetViewEntity() ~= ply or ply:ShouldDrawLocalPlayer() then
        hand.time=nil
        return
    end
    local eye, view = EyePos(), EyeAngles()
    if ST.Placing or ply:GetNW2Bool("st.placed") then hand.time=nil return end
    local away=ply:GetNW2Bool("st.away")
    local pos, ang, pitch, distance, reach, open
    if away then
        pos,ang,reach,open=releasePose(ply,eye,view)
        if not pos or pos:DistToSqr(eye)<25 then return end
    else
        pos,ang,pitch,distance,reach,hand.power=solve(ply,eye,view,true)
        if distance < 5 then hand.time=nil return end
        hand.pos,hand.ang=WorldToLocal(pos,ang,eye,view)
        hand.time=CurTime()
    end
    local arms = armsModel()
    if not IsValid(arms) then return end
    do
        local side = view:Right()
        local shoulder = eye + side*7.7 - view:Up()*6 - view:Forward()*(2-5*reach)
        arms.STPose = {pos=pos,ang=ang,shoulder=shoulder,side=side,open=open}
        arms:SetPos(eye)
        arms.STReady=false
        arms:InvalidateBoneCache()
        arms:SetupBones()
        -- The client model can still render its bind pose on its creation frame.
        if not arms.STReady or arms.STCreated==FrameNumber() then return end
        local light = render.GetLightColor(pos)
        local intensity = math.Clamp((light.x + light.y + light.z)*0.4,0.20,0.78)
        render.SuppressEngineLighting(true)
        render.ResetModelLighting(intensity*0.66,intensity*0.64,intensity*0.66)
        render.SetModelLighting(4,intensity*1.85,intensity*1.85,intensity*1.9)
        render.SetModelLighting(1,intensity*1.1,intensity*1.1,intensity*1.16)
        arms:DrawModel()
        render.SuppressEngineLighting(false)
        render.ResetModelLighting(1,1,1)
    end
    if not away then
        if ST.InspectBack() then ang:RotateAroundAxis(-ang:Right(),180) end
        ST.DrawPhone(pos,ang,pitch,true,ply)
    end
end)

hook.Add("PrePlayerDraw","ST.WorldGrip",function(ply)
    if not ST.Active(ply) or ply:GetNW2Bool("st.away") or ply:GetPos():DistToSqr(EyePos()) > 1400^2 then return end
    local id = ply:LookupBone(prefix .. "UpperArm")
    if not id then return end
    ply:SetupBones()
    local m = ply:GetBoneMatrix(id)
    if not m then return end
    local view = ply:EyeAngles()
    local pos,ang,pitch,distance = solve(ply,ply:EyePos(),view,ply==LocalPlayer())
    if distance < 5 then return end
    grip(ply,pos,ang,m:GetTranslation(),view:Right())
    ST.DrawPhone(pos,ang,pitch,ply:GetPos():DistToSqr(EyePos())<160^2,ply)
end)
