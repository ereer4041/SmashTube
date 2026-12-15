local ST = SmashTube

local function held(p)
    return p:Alive() and not p:InVehicle() and not IsValid(p.STPhone)
end

local function clearCharge(p)
    p.STCharge = nil
    p:SetNW2Float("st.charge",0)
end

local function removePhone(p)
    if IsValid(p.STPhone) then p.STPhone:Remove() end
    p.STPhone = nil
    p:SetNW2Bool("st.away",false)
    p:SetNW2Entity("st.device", NULL)
    clearCharge(p)
end

local function fresh(p)
    removePhone(p)
    p:SetNW2Int("st.cracks",0)
    p:SetNW2Int("st.hits",0)
    p:SetNW2Int("st.streak",0)
    p:SetNW2Int("st.peak",0)
    p:SetNW2Bool("st.lcd",false)
    p:SetNW2Float("st.impact",0)
    p:SetNW2Float("st.caught",0)
end
hook.Add("PlayerSpawn","ST.NewPhone",fresh)
hook.Add("PlayerDeath","ST.RemovePhone",removePhone)
hook.Add("PlayerDisconnected","ST.RemovePhone",removePhone)
hook.Add("PlayerEnteredVehicle","ST.CancelCharge",clearCharge)

function ST.Contact(phone,data)
    local p=phone:GetOwner()
    if not IsValid(p) or p.STPhone~=phone then return end
    -- First contact ends the clean catch window, including soft landings.
    if not phone.Landed then p:SetNW2Bool("st.landed",true) end
    phone.Landed=true
    p:SetNW2Int("st.streak",0)
    local speed=math.abs(data.OurOldVelocity:Dot(data.HitNormal))
    if speed < 65 or CurTime() < (phone.NextHit or 0) then return end
    phone.NextHit=CurTime()+0.09
    p:SetNW2Int("st.hits",p:GetNW2Int("st.hits")+1)
    p:SetNW2Int("st.peak",math.max(p:GetNW2Int("st.peak"),math.Round(speed)))
    p:SetNW2Float("st.impact",CurTime())

    local hit=phone:WorldToLocal(data.HitPos)
    local edge=math.max(math.abs(hit.x)/1.54,math.abs(hit.y)/3.15)
    local stress=speed * (hit.z >= 0 and 1 or 0.79) * (edge>0.85 and 1.15 or 1)
    local count=p:GetNW2Int("st.cracks")
    if stress>155 and count<6 then
        local x=math.Clamp(hit.x*100,-132,132)
        local y=math.Clamp(-hit.y*100,-282,282)
        p:SetNW2Vector("st.hit"..(count+1),Vector(x,y,math.min(stress,900)))
        p:SetNW2Int("st.cracks",count+1)
        phone:EmitSound("physics/glass/glass_impact_bullet"..math.random(1,4)..".wav",72,math.random(104,123),0.7)
    else
        phone:EmitSound("physics/plastic/plastic_box_impact_soft1.wav",65,122,0.6)
    end
    if stress>540 or (count>=3 and stress>225) then p:SetNW2Bool("st.lcd",true) end
end

local function release(p,mode,force)
    if not held(p) or CurTime()<(p.STNextDrop or 0) then return end
    clearCharge(p)
    local eye,a=p:EyePos(),p:EyeAngles()
    local d,r=p:GetNW2Vector("st.offset"),p:GetNW2Vector("st.rotation")
    local goal=eye+a:Forward()*(18.4+d.z*4.3)+a:Right()*(5.2+d.x*8.6)+a:Up()*(-3.2+d.y*6.6)
    local box=Vector(3.6,3.6,3.6)
    local tr=util.TraceHull({start=eye,endpos=goal,mins=-box,maxs=box,filter=p,mask=MASK_SOLID})
    if tr.StartSolid or tr.HitPos:DistToSqr(eye)<25 then return end
    local phone=ents.Create("st_handset")
    if not IsValid(phone) then return end
    local rot=Angle(a.p+10+r.x*44,a.y+13+r.y*60,-5)
    phone:SetOwner(p)
    phone:SetPos(tr.HitPos)
    phone:SetAngles(rot:Right():AngleEx(-rot:Forward()))
    phone:Spawn()
    local phys=phone:GetPhysicsObject()
    if not IsValid(phys) then phone:Remove() return end
    local velocity=p:GetVelocity()
    local spin=Vector(20,25,5)
    if mode=="toss" then
        velocity=velocity+Vector(0,0,295)
        spin=Vector(370,0,22)
    elseif mode=="throw" then
        velocity=velocity+a:Forward()*(275+force*560)+Vector(0,0,92)
        spin=Vector(280+force*510,75,90)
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
    elseif held(p) and not p:KeyDown(IN_WALK) then
        if key==IN_ATTACK then
            p.STCharge=CurTime()
            p:SetNW2Float("st.charge",p.STCharge)
        elseif key==IN_ATTACK2 then
            release(p,"toss")
        end
    end
end)

hook.Add("KeyRelease","ST.Throw",function(p,key)
    if key~=IN_ATTACK or not p.STCharge then return end
    local force=math.Clamp((CurTime()-p.STCharge)/0.85,0,1)
    clearCharge(p)
    if not p:KeyDown(IN_WALK) then release(p,"throw",force) end
end)

util.AddNetworkString("SmashTube.Drop")
net.Receive("SmashTube.Drop",function(bits,p)
    if bits==0 and held(p) then release(p,"drop") end
end)
