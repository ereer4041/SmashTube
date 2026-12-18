AddCSLuaFile("shared.lua")
AddCSLuaFile("sh_screen.lua")
AddCSLuaFile("sh_spall.lua")
AddCSLuaFile("sh_place.lua")
AddCSLuaFile("cl_place.lua")
resource.AddFile("models/smashtube/v_hammer.mdl")
resource.AddFile("materials/models/smashtube/hammer.vmt")
AddCSLuaFile("cl_shards.lua")
AddCSLuaFile("cl_glass.lua")
AddCSLuaFile("cl_damage.lua")
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("cl_input.lua")
AddCSLuaFile("cl_pose.lua")
AddCSLuaFile("cl_6s_mesh.lua")
AddCSLuaFile("cl_phone.lua")
AddCSLuaFile("cl_hud.lua")
include("shared.lua")
include("sv_pose.lua")

function GM:PlayerSetModel(ply)
    ply:SetModel("models/player/Group01/male_07.mdl")
end

function GM:PlayerLoadout(ply)
    ply:StripWeapons()
    return true
end

include("sv_play.lua")
