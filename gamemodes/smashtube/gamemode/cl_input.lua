local ST = SmashTube
ST.Offset = Vector()
ST.Rotation = Vector()

local function reset()
    ST.Offset:Zero()
    ST.Rotation:Zero()
end

function ST.Active(ply)
    return IsValid(ply) and ply:Alive() and not ply:InVehicle()
end

local classic=CreateClientConVar("st_classic","0",true,true,"Classic Alt grip controls",0,1)
local gain=CreateClientConVar("st_hand_gain","1",true,false,"Hand gesture sensitivity",0.25,3)
local camera=CreateClientConVar("st_camera","1",true,false,"Camera follow and sway",0,1)
local function available()
    local p=LocalPlayer()
    return ST.Active(p) and not ST.Placing and not p:GetNW2Bool("st.away") and not p:IsTyping()
        and not gui.IsGameUIVisible() and not vgui.CursorVisible() and system.HasFocus()
end

function ST.Classic()
    return classic:GetBool()
end
function ST.Editing()
    if not available() then return false end
    if ST.Classic() then return input.IsKeyDown(KEY_LALT) end
    return input.IsMouseDown(MOUSE_LEFT) or input.IsMouseDown(MOUSE_RIGHT)
end

local function limit(v)
    return math.Clamp(v,-1,1)
end

-- Track the strongest part of one continuous stroke. A pause gives the
-- player time to see the last preview. Waiting never adds power.
local stroke
local cancelled,middle=false,false
local lag=Vector()
local followThrough=Vector()
ST.Preview=nil
ST.ReleasePower=0
ST.ReleaseUntil=0

function ST.AddMotion(s,now,dx,dy,height)
    if dx==0 and dy==0 then return end
    if not s.last or now-s.last>0.12 then
        s.samples={}
        s.newStroke=true
        s.high=height
        s.reversed=0
    end
    s.last=now
    s.high=math.max(s.high,height)
    local x,y=0,0
    for i=#s.samples,1,-1 do
        local v=s.samples[i]
        if now-v.time>=0.12 then
            table.remove(s.samples,i)
        else
            x,y=x+v.x,y+v.y
        end
    end
    -- Ignore small corrections, but never mix the backswing into the throw.
    local axis=s.peak
    local ax,ay=axis and axis.x or x,axis and axis.y or y
    local reverse=-(ax*dx+ay*dy)/math.max(1,math.sqrt(ax*ax+ay*ay))
    s.reversed=math.max(0,s.reversed+reverse)
    if s.reversed>=12 then
        s.samples={}
        s.peak=nil
        s.reversed=0
        x,y=0,0
        s.high=height
    end
    s.samples[#s.samples+1]={time=now,x=dx,y=dy}
    x=math.Clamp(math.Round(x+dx),-1023,1023)
    y=math.Clamp(math.Round(y+dy),-1023,1023)
    local sq=x*x+y*y
    if sq>=ST.ThrowThreshold^2 and (s.newStroke or not s.peak or sq>s.peak.sq or now>s.peak.untilTime) then
        s.newStroke=false
        s.peak={x=x,y=y,sq=sq,overhand=s.high>=0.45 and y<0,untilTime=now+0.30}
    end
end

function ST.ReadStroke(s,now,offset)
    if not s or not s.peak then return end
    if now>s.peak.untilTime then s.peak=nil return end
    local peak=s.peak
    local d=Vector(math.Round(offset.x*127),math.Round(offset.y*127),math.Round(offset.z*127))/127
    return {x=peak.x,y=peak.y,overhand=peak.overhand,d=d,power=ST.SwipePower(math.sqrt(peak.sq))}
end

local function begin()
    if not stroke and not cancelled then stroke={} end
end

function ST.Dragging()
    return stroke~=nil and not cancelled and not ST.Classic()
end

function ST.MouseDelta(a,dx,dy,d,follow)
    -- Turn more freely near full extension, leaving fine motion to the wrist.
    local yaw=dx*(0.012+0.009*math.abs(d.x))*follow
    local pitch=dy*(0.012+0.009*math.abs(d.y))*follow
    return Angle(math.Clamp(a.p+pitch,-89,89),math.NormalizeAngle(a.y-yaw),0)
end

hook.Add("InputMouseApply","ST.Drag",function(cmd,dx,dy,angles)
    if not ST.Editing() then return end
    local legacy=ST.Classic()
    local rotate=input.IsMouseDown(MOUSE_RIGHT)
    if not legacy and input.IsMouseDown(MOUSE_LEFT) then begin() end
    if rotate then
        ST.Rotation.x=limit(ST.Rotation.x+dy/230)
        ST.Rotation.y=limit(ST.Rotation.y-dx/260)
        if stroke then cancelled=true end
    else
        local scale=legacy and 1 or gain:GetFloat()
        dx,dy=dx*scale,dy*scale
        local height=ST.Offset.y
        ST.Offset.x=limit(ST.Offset.x+dx/300)
        ST.Offset.y=limit(ST.Offset.y-dy/230)
        if ST.Dragging() then
            ST.AddMotion(stroke,RealTime(),dx,-dy,height)
            angles=ST.MouseDelta(angles,dx,dy,ST.Offset,camera:GetFloat())
            lag.x=math.Clamp(lag.x+dx*0.006,-2.1,2.1)
            lag.y=math.Clamp(lag.y+dy*0.005,-1.7,1.7)
        end
    end
    cmd:SetViewAngles(angles)
    return true
end)

local function sendGesture(v)
    local d=v and v.d or ST.Offset
    if v then
        followThrough:Set(Vector(math.Clamp(v.x*0.005,-2,2),math.Clamp(v.y*0.005,-2,2),0))
        ST.ReleasePower=v.power
        ST.ReleaseUntil=CurTime()+0.25
    end
    net.Start("SmashTube.Gesture")
    net.WriteBool(v==nil)
    net.WriteBool(v and v.overhand or false)
    net.WriteInt(v and v.x or 0,11)
    net.WriteInt(v and v.y or 0,11)
    net.WriteInt(math.Round(d.x*127),8)
    net.WriteInt(math.Round(d.y*127),8)
    net.WriteInt(math.Round(d.z*127),8)
    net.SendToServer()
end

hook.Add("Think","ST.Gesture",function()
    local left=input.IsMouseDown(MOUSE_LEFT)
    local mid=input.IsMouseDown(MOUSE_MIDDLE)
    local p=LocalPlayer()
    local now=RealTime()
    lag:Mul(math.exp(-FrameTime()*13))
    followThrough:Mul(math.exp(-FrameTime()*7))
    ST.Preview=nil
    if ST.Classic() or not available() or input.IsKeyDown(KEY_X)
        or CurTime()-p:GetNW2Float("st.rebound")<0.24 then
        stroke,cancelled=nil,left
    elseif left then
        begin()
        if input.IsMouseDown(MOUSE_RIGHT) then cancelled=true end
        if not cancelled then ST.Preview=ST.ReadStroke(stroke,now,ST.Offset) end
    elseif stroke or cancelled then
        local v=ST.ReadStroke(stroke,now,ST.Offset)
        if v and not cancelled and not input.IsMouseDown(MOUSE_RIGHT) then sendGesture(v) end
        stroke,cancelled=nil,false
    elseif mid and not middle then
        sendGesture()
    end
    middle=mid
end)

local stride=0
hook.Add("CalcView","ST.HeadMotion",function(p,origin,a,fov)
    if ST.Active(p) and GetViewEntity()==p and not p:ShouldDrawLocalPlayer() then
        if p:GetNW2Bool("st.placed") then
            local device=p:GetNW2Entity("st.device")
            local base=fov
            if IsValid(device) then
                local dist=math.max(5,origin:Distance(device:GetPos()))
                fov,ST.HammerSensitivity=ST.HammerFOV(fov,dist,ST.HammerFocus,ST.HammerZoom)
            end
            -- Source subtracts the world zoom from the weapon FOV too.
            -- Compensate on this weapon only, keeping the hammer in frame.
            local wep=p:GetActiveWeapon()
            if IsValid(wep) and wep:GetClass()==ST.HammerClass then
                wep.ViewModelFOV=wep.HammerFOV+base-fov
            end
            ST.HammerViewFOV=fov
            return {origin=origin,angles=a,fov=fov}
        end
        if ST.Placing then return {origin=origin,angles=a,fov=fov} end
    end
    if p:GetNW2Float("st.charge")>0 or ST.Classic() or camera:GetFloat()==0 or not ST.Active(p)
        or GetViewEntity()~=p or p:ShouldDrawLocalPlayer() then return end
    local speed=p:OnGround() and math.min(p:GetVelocity():Length2D()/210,1.4) or 0
    stride=stride+FrameTime()*speed*8
    local amount=camera:GetFloat()
    local pitch=-lag.y+math.sin(CurTime()*1.8)*0.07+math.sin(stride*2)*speed*0.18
    local roll=-lag.x*0.67+math.sin(stride)*speed*0.36
    return {origin=origin,angles=a+Angle(pitch-followThrough.y,lag.x-followThrough.x,roll)*amount,fov=fov}
end)

hook.Add("PlayerBindPress", "ST.Reach", function(_, bind, pressed)
    if not available() or (ST.Classic() and not ST.Editing()) then return end
    if bind ~= "invnext" and bind ~= "invprev" then return end
    if pressed then
        ST.Offset.z = limit(ST.Offset.z + (bind == "invprev" and 0.15 or -0.15))
    end
    return true
end)

local nextUpdate, retryAt, previous = 0, 0, ""
hook.Add("Think", "ST.SendGrip", function()
    if not ST.Active(LocalPlayer()) then
        reset()
        previous = ""
        return
    end
    local dragging=ST.Dragging()
    if not ST.Editing() then
        local depth=ST.Offset.z
        local decay = math.exp(-FrameTime() * 9)
        ST.Offset:Mul(decay)
        if not ST.Classic() then ST.Offset.z=depth end
        ST.Rotation:Mul(decay)
        if ST.Offset:LengthSqr() + ST.Rotation:LengthSqr() < 0.00002 then reset() end
    end

    local now = CurTime()
    if now < nextUpdate then return end
    nextUpdate = now + 0.05
    local d, r = ST.Offset, ST.Rotation
    local data = {d.x, d.y, d.z, r.x, r.y}
    for i, value in ipairs(data) do data[i] = math.Round(value * 127) end
    local key = table.concat(data, ",") .. tostring(dragging)
    if previous == key and now < retryAt then return end
    previous, retryAt = key, now + 2
    net.Start("SmashTube.Grip")
    for _, value in ipairs(data) do net.WriteInt(value, 8) end
    net.WriteBool(dragging)
    net.SendToServer()
end)

-- Support the default +drop bind even on base gamemode without Sandbox.
local function requestDrop()
    local p=LocalPlayer()
    if not ST.Active(p) or p:GetNW2Bool("st.away") then return end
    if CurTime() < (ST.NextRequest or 0) then return end
    ST.NextRequest = CurTime() + 0.1
    net.Start("SmashTube.Drop")
    -- Include the last, potentially unsent movement between two grip updates.
    if ST.Classic() and ST.Editing() then
        net.WriteInt(math.Round(ST.Offset.x*127),8)
        net.WriteInt(math.Round(ST.Offset.y*127),8)
        net.WriteInt(math.Round(ST.Offset.z*127),8)
    end
    net.SendToServer()
end
concommand.Add("+drop",requestDrop)
concommand.Add("-drop",function() end)
hook.Add("Think","ST.DropKey",function()
    local down=input.IsKeyDown(KEY_G)
    if down and not ST.HoldingG and not gui.IsGameUIVisible() and not vgui.CursorVisible() and not LocalPlayer():IsTyping() then
        requestDrop()
    end
    ST.HoldingG=down
end)

-- One press/release pair per action. Releasing into a menu cancels the windup.
local down = false
hook.Add("Think","ST.SurfaceInput",function()
    local p=LocalPlayer()
    local blocked=not ST.Active(p) or gui.IsGameUIVisible() or vgui.CursorVisible() or p:IsTyping()
    local nextDown=not blocked and input.IsKeyDown(KEY_X)
    if nextDown==down then return end
    down=nextDown
    net.Start("SmashTube.Surface")
    net.WriteUInt(blocked and 0 or down and 1 or 2,2)
    net.SendToServer()
end)

hook.Add("PlayerBindPress","ST.LegacyX",function(_,bind)
    if bind=="mightyfootengaged" then return true end
end)
