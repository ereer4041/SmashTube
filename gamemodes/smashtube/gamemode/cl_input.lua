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

function ST.Editing()
    return ST.Active(LocalPlayer()) and not LocalPlayer():GetNW2Bool("st.away") and input.IsKeyDown(KEY_LALT)
        and not gui.IsGameUIVisible() and not vgui.CursorVisible()
end

local function limit(v)
    return math.Clamp(v, -1, 1)
end

hook.Add("InputMouseApply", "ST.Drag", function(cmd, dx, dy, angles)
    if not ST.Editing() then return end
    if input.IsMouseDown(MOUSE_RIGHT) then
        ST.Rotation.x = limit(ST.Rotation.x + dy / 230)
        ST.Rotation.y = limit(ST.Rotation.y - dx / 260)
    else
        ST.Offset.x = limit(ST.Offset.x + dx / 300)
        ST.Offset.y = limit(ST.Offset.y - dy / 230)
    end
    cmd:SetViewAngles(angles)
    return true
end)

hook.Add("PlayerBindPress", "ST.Reach", function(_, bind, pressed)
    if not ST.Editing() then return end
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
    if not ST.Editing() then
        local decay = math.exp(-FrameTime() * 9)
        ST.Offset:Mul(decay)
        ST.Rotation:Mul(decay)
        if ST.Offset:LengthSqr() + ST.Rotation:LengthSqr() < 0.00002 then reset() end
    end

    local now = CurTime()
    if now < nextUpdate then return end
    nextUpdate = now + 0.05
    local d, r = ST.Offset, ST.Rotation
    local data = {d.x, d.y, d.z, r.x, r.y}
    for i, value in ipairs(data) do data[i] = math.Round(value * 127) end
    local key = table.concat(data, ",")
    if previous == key and now < retryAt then return end
    previous, retryAt = key, now + 2
    net.Start("SmashTube.Grip")
    for _, value in ipairs(data) do net.WriteInt(value, 8) end
    net.SendToServer()
end)

-- Support the default +drop bind even on base gamemode without Sandbox.
local function requestDrop()
    local p=LocalPlayer()
    if not ST.Active(p) or p:GetNW2Bool("st.away") then return end
    net.Start("SmashTube.Drop")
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
