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
local swipe=CreateClientConVar("st_swipe","0",true,true,"Throw by mouse swipe instead of holding left click",0,1)
function ST.SwipeMode() return swipe:GetBool() and not ST.Classic() end
local gain=CreateClientConVar("st_hand_gain","1",true,false,"Hand gesture sensitivity",0.25,3)
local camera=CreateClientConVar("st_camera","1",true,false,"Camera follow and sway",0,1)
local function available()
    local p=LocalPlayer()
    return ST.Active(p) and not p:GetNW2Bool("st.away") and not p:IsTyping()
        and not gui.IsGameUIVisible() and not vgui.CursorVisible() and system.HasFocus()
end

function ST.Classic()
    return classic:GetBool()
end
function ST.Editing()
    if not available() then return false end
    if ST.Classic() then return input.IsKeyDown(KEY_LALT) end
    return (ST.SwipeMode() and input.IsMouseDown(MOUSE_LEFT)) or input.IsMouseDown(MOUSE_RIGHT)
end

local function limit(v)
    return math.Clamp(v,-1,1)
end

-- Keep raw movement even at the edge of the arm's reach.
local samples={}
ST.Shoulder=false
local high=0
function ST.RecentMotion(history,now)
    local x,y=0,0
    for i=#history,1,-1 do
        local s=history[i]
        if now-s.time>0.1 then
            table.remove(history,i)
        else
            x,y=x+s.x,y+s.y
        end
    end
    return x,y
end

local tracking, cancelled, middle=false,false,false
local lag=Vector()
local followThrough=Vector()
local function begin()
    if tracking or cancelled then return end
    samples={}
    high=0
    ST.Shoulder=false
    tracking=true
    cancelled=false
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
    if not legacy and not ST.SwipeMode() then
        rotate=input.IsKeyDown(KEY_LALT)
    end
    if ST.SwipeMode() and input.IsMouseDown(MOUSE_LEFT) then begin() end
    if rotate then
        ST.Rotation.x=limit(ST.Rotation.x+dy/230)
        ST.Rotation.y=limit(ST.Rotation.y-dx/260)
        if tracking then cancelled=true end
    else
        local scale=legacy and 1 or gain:GetFloat()
        dx,dy=dx*scale,dy*scale
        ST.Offset.x=limit(ST.Offset.x+dx/300)
        ST.Offset.y=limit(ST.Offset.y-dy/230)
        if not legacy and tracking and not cancelled then
            if ST.Offset.x>=0.58 and ST.Offset.y>=0.57 and not ST.Shoulder then
                ST.Shoulder=true
                high=ST.Offset.y
                samples={}
            end
            if ST.Shoulder then high=math.max(high,ST.Offset.y) end
            if dx~=0 or dy~=0 then
                samples[#samples+1]={time=RealTime(),x=dx,y=-dy}
            end
            angles=ST.MouseDelta(angles,dx,dy,ST.Offset,camera:GetFloat())
            lag.x=math.Clamp(lag.x+dx*0.006,-2.1,2.1)
            lag.y=math.Clamp(lag.y+dy*0.005,-1.7,1.7)
        end
    end
    cmd:SetViewAngles(angles)
    return true
end)

local function sendGesture(toss,x,y)
    if not toss then
        followThrough:Set(Vector(math.Clamp(x*0.005,-2,2),math.Clamp(y*0.005,-2,2),0))
    end
    net.Start("SmashTube.Gesture")
    net.WriteBool(toss)
    net.WriteBool(ST.Shoulder and high-ST.Offset.y>0.34)
    net.WriteInt(math.Clamp(math.Round(x),-1023,1023),11)
    net.WriteInt(math.Clamp(math.Round(y),-1023,1023),11)
    net.WriteInt(math.Round(ST.Offset.x*127),8)
    net.WriteInt(math.Round(ST.Offset.y*127),8)
    net.WriteInt(math.Round(ST.Offset.z*127),8)
    net.SendToServer()
end

ST.SwipeStrength=0
hook.Add("Think","ST.Gesture",function()
    local left=ST.SwipeMode() and input.IsMouseDown(MOUSE_LEFT)
    local mid=input.IsMouseDown(MOUSE_MIDDLE)
    local canUse=not ST.Classic() and available() and not input.IsKeyDown(KEY_X)
    local now=RealTime()
    lag:Mul(math.exp(-FrameTime()*13))
    followThrough:Mul(math.exp(-FrameTime()*7))
    ST.SwipeStrength=0
    if not canUse then
        tracking,cancelled=false,left
        if #samples>0 then samples={} end
    elseif left then
        begin()
        if input.IsMouseDown(MOUSE_RIGHT) then cancelled=true end
        local x,y=ST.RecentMotion(samples,now)
        if not cancelled then ST.SwipeStrength=math.sqrt(x*x+y*y) end
    elseif tracking then
        local x,y=ST.RecentMotion(samples,now)
        if not cancelled and x*x+y*y>=ST.ThrowThreshold^2 then sendGesture(false,x,y) end
        tracking=false
        samples={}
        cancelled=false
    elseif mid and not middle then
        sendGesture(true,0,0)
    else
        cancelled=false
    end
    if not tracking or cancelled then ST.Shoulder=false end
    middle=mid
end)

local stride=0
hook.Add("CalcView","ST.HeadMotion",function(p,origin,a,fov)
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
    local dragging=not ST.Classic() and ST.Editing() and
        (ST.SwipeMode() and tracking and not cancelled or not ST.SwipeMode() and not input.IsKeyDown(KEY_LALT))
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
