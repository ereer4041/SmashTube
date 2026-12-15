DeriveGamemode("base")

GM.Name = "SmashTube"
GM.Author = "SmashTube"
GM.Website = "https://github.com/ereer4041/SmashTube"

SmashTube = SmashTube or {}
SmashTube.Version = "0.0.2-dev"

function SmashTube.CanReach(ply, phone)
    local eye = ply:EyePos()
    local delta = phone:GetPos() - eye
    local dist = delta:Length()
    if dist > 88 or delta:Dot(ply:GetAimVector()) < dist * 0.55 then return false end
    return not util.TraceLine({start=eye, endpos=phone:GetPos(), filter={ply,phone}, mask=MASK_SOLID}).Hit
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
            phys:Wake()
        end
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
