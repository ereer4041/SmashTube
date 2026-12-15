-- Clients only send normalized grip axes. Estimate release velocity here.
local channel = "SmashTube.Grip"
util.AddNetworkString(channel)

local function reset(ply)
    ply.STNextGrip = 0
    ply.STMotion = nil
    ply.STPreviousHand = nil
    ply:SetNW2Bool("st.dragging",false)
    ply.STGripAt = nil
    ply:SetNW2Vector("st.offset", vector_origin)
    ply:SetNW2Vector("st.rotation", vector_origin)
end
hook.Add("PlayerSpawn", "ST.Reset", reset)
hook.Add("PlayerDeath", "ST.Reset", reset)

function SmashTube.HandMotion(ply, now, offset)
    local dt = now - (ply.STGripAt or -1)
    if dt > 0.16 then dt = 0.07 end -- first update after resting
    local diff = offset - ply:GetNW2Vector("st.offset")
    local v = Vector(diff.x*8.6, diff.y*6.6, diff.z*4.3) / math.max(dt,0.04)
    if v:Length() > 185 then v = v:GetNormalized()*185 end
    ply.STMotion = v
    ply.STGripAt = now
end

net.Receive(channel, function(bits, ply)
    if bits ~= 41 or not ply:Alive() or ply:InVehicle() then return end
    local now = CurTime()
    if now < (ply.STNextGrip or 0) then return end
    ply.STNextGrip = now + 0.025

    local function axis()
        return math.Clamp(net.ReadInt(8) / 127, -1, 1)
    end
    local x, y, z, pitch, yaw = axis(), axis(), axis(), axis(), axis()
    local offset = Vector(x,y,z)
    local dragging=net.ReadBool()
    SmashTube.HandMotion(ply,now,offset)
    ply:SetNW2Bool("st.dragging",dragging)
    if dragging and SmashTube.Sweep then
        SmashTube.Sweep(ply,offset,now)
    else
        ply.STPreviousHand=nil
    end
    ply:SetNW2Vector("st.offset",offset)
    ply:SetNW2Vector("st.rotation", Vector(pitch, yaw, 0))
end)
