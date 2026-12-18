local ST=SmashTube
ST.Placing=false
ST.HammerZoom=0
ST.HammerFocus=0
ST.HammerSensitivity=1
-- A small phone on the floor and a phone on a desk should occupy roughly
-- the same area of the view. Keep the centre ray aligned with server aim.
function ST.HammerFOV(base,dist,focus,zoom)
    local span=ST.Device.half.y*2
    local fraction=Lerp(zoom,0.46,0.79)
    local tangent=math.tan(math.rad(base)*0.5)
    local close=math.Clamp(span/(1.5*dist*fraction),0.055,tangent)
    local scale=(close/tangent)^focus
    return math.deg(2*math.atan(tangent*scale)),scale
end
local function focusPhone(p)
    if not ST.Active(p) or not p:GetNW2Bool("st.placed") or p:ShouldDrawLocalPlayer() or GetViewEntity()~=p then return false end
    local device=p:GetNW2Entity("st.device")
    if not IsValid(device) then return false end
    local delta=device:GetPos()-p:EyePos()
    local depth=delta:Dot(p:EyeAngles():Forward())
    if depth<5 or depth>88 then return false end
    -- Leave room to aim at the corners. Back out when looking away.
    local margin=3.45+ST.HammerFocus*1.35
    return delta:LengthSqr()-depth*depth<margin*margin and ST.CanReach(p,device)
end
local held=false
hook.Add("Think","ST.Placement",function()
    local p=LocalPlayer()
    local ready=ST.Active(p) and not p:IsTyping() and not gui.IsGameUIVisible()
        and not vgui.CursorVisible() and system.HasFocus()
    local h=input.IsKeyDown(KEY_H)
    local focus=focusPhone(p)
    local zoom=ready and focus and input.IsMouseDown(MOUSE_RIGHT)
    ST.HammerFocus=math.Approach(ST.HammerFocus,focus and 1 or 0,FrameTime()*4.6)
    ST.HammerZoom=math.Approach(ST.HammerZoom,zoom and 1 or 0,FrameTime()*6.5)
    if not ST.Active(p) or not p:GetNW2Bool("st.placed") then
        ST.HammerFocus,ST.HammerZoom,ST.HammerSensitivity=0,0,1
    end
    if not ready or p:GetNW2Bool("st.away") or input.IsMouseDown(MOUSE_LEFT)
        or input.IsMouseDown(MOUSE_RIGHT) or input.IsKeyDown(KEY_X) then
        ST.Placing=false
    elseif h and not held then
        ST.Placing=true
    elseif not h and ST.Placing then
        ST.Placing=false
        net.Start("SmashTube.Place")
        net.SendToServer()
    end
    held=h
    if ST.Placing then ST.PlacePos,ST.PlaceAng=ST.PlaceTrace(p) end
end)

hook.Add("AdjustMouseSensitivity","ST.HammerZoom",function()
    if ST.HammerFocus>0 then return ST.HammerSensitivity end
end)
function ST.HammerCharge(p)
    local start=p:GetNW2Float("st.hammerStart")
    return start>0 and math.Clamp((CurTime()-start)/ST.Windup,0,1) or 0
end
local tint=Color(196,252,92,235)
hook.Add("PostDrawTranslucentRenderables","ST.HammerView",function(depth,sky,sky3d)
    if depth or sky or sky3d then return end
    local p=LocalPlayer()
    if not ST.Active(p) or GetViewEntity()~=p or p:ShouldDrawLocalPlayer() then return end
    if ST.Placing and ST.PlacePos then
        render.DrawWireframeBox(ST.PlacePos,ST.PlaceAng,-ST.Device.half,ST.Device.half,tint,false)
        return
    end
    local device=p:GetNW2Entity("st.device")
    if not p:GetNW2Bool("st.placed") or not IsValid(device) then return end
    local start=p:GetNW2Float("st.hammerSwing")
    local t=start>0 and CurTime()-start or nil
    if t and (t<0 or t>ST.SwingTime+ST.Recovery) then t=nil end
    local aim=ST.HammerAim(p,device)
    if t then
        local target=p:GetNW2Vector("st.hammerTarget")
        aim=target.z>0 and device:LocalToWorld(target) or nil
    end
    ST.DrawHammer(p,device,aim,ST.HammerCharge(p),t,p:GetNW2Float("st.hammerPower"))
end)
