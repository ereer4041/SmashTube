-- Only a cosmetic grip travels over the wire. No client world positions.
local channel = "SmashTube.Grip"
util.AddNetworkString(channel)

local function reset(ply)
    ply.STNextGrip = 0
    ply:SetNW2Vector("st.offset", vector_origin)
    ply:SetNW2Vector("st.rotation", vector_origin)
end
hook.Add("PlayerSpawn", "ST.Reset", reset)
hook.Add("PlayerDeath", "ST.Reset", reset)

net.Receive(channel, function(bits, ply)
    if bits ~= 40 or not ply:Alive() or ply:InVehicle() then return end
    local now = CurTime()
    if now < (ply.STNextGrip or 0) then return end
    ply.STNextGrip = now + 0.025

    local function axis()
        return math.Clamp(net.ReadInt(8) / 127, -1, 1)
    end
    local x, y, z, pitch, yaw = axis(), axis(), axis(), axis(), axis()
    ply:SetNW2Vector("st.offset", Vector(x, y, z))
    ply:SetNW2Vector("st.rotation", Vector(pitch, yaw, 0))
end)
