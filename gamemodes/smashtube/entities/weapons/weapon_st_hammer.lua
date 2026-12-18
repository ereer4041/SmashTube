if SERVER then AddCSLuaFile() end

SWEP.Base="weapon_base"
SWEP.PrintName="Молоток"
SWEP.Spawnable=false
SWEP.ViewModel="models/smashtube/v_hammer.mdl"
SWEP.WorldModel=""
SWEP.HammerFOV=60
SWEP.ViewModelFOV=SWEP.HammerFOV
SWEP.ViewModelFlip=false
SWEP.UseHands=false
SWEP.DrawAmmo=false
SWEP.DrawCrosshair=false
SWEP.BobScale=0
SWEP.SwayScale=0
SWEP.Primary={ClipSize=-1,DefaultClip=-1,Automatic=false,Ammo="none"}
SWEP.Secondary={ClipSize=-1,DefaultClip=-1,Automatic=false,Ammo="none"}

function SWEP:Initialize()
    self:SetHoldType("melee")
end

-- KeyPress/KeyRelease in sv_play own all impacts, including misses.
function SWEP:PrimaryAttack() end
function SWEP:SecondaryAttack() end
function SWEP:Reload() end
function SWEP:DrawWorldModel() end
function SWEP:DrawWorldModelTranslucent() end

if SERVER then return end

function SWEP:PreDrawViewModel(vm,weapon,p)
    return not p:GetNW2Bool("st.placed") or not IsValid(p:GetNW2Entity("st.device"))
end

-- The MDL root is the striking face. Project the stored contact into the
-- weapon camera, which has its own FOV even when the screen is magnified.
function SWEP:CalcViewModelView(vm,eye,view)
    local p=self:GetOwner()
    if not IsValid(p) then return end
    local device=p:GetNW2Entity("st.device")
    if not IsValid(device) then return end
    local ST=SmashTube
    local f,r,u=view:Forward(),view:Right(),view:Up()
    local now=CurTime()
    local start=p:GetNW2Float("st.hammerSwing")
    local t=now-start
    local reach,lift=0,ST.HammerCharge(p)
    if start>0 and t>=0 and t<ST.SwingTime+ST.Recovery then
        if t<ST.SwingTime then
            reach=(t/ST.SwingTime)^2
            lift=p:GetNW2Float("st.hammerPower")*(1-reach)
        else
            reach=(1-(t-ST.SwingTime)/ST.Recovery)^3
            lift=0
        end
    end
    local tangent=math.tan(math.rad(self.HammerFOV)*0.5)
    local depth=14
    local span=depth*tangent*0.75
    local rest=eye+f*depth+r*(span*(0.565+0.12*lift))
        +u*(span*(-0.15+lift*0.42+math.sin(now*1.93)*0.009))
    local target=eye+f*depth-u*(span*0.28)
    local normal=-f
    if reach>0 then
        local hit=p:GetNW2Vector("st.hammerTarget")
        if hit.z>0 then
            local delta=device:LocalToWorld(hit)-eye
            local forward=math.max(1,delta:Dot(f))
            local world=math.tan(math.rad(ST.HammerViewFOV or p:GetFOV())*0.5)
            local d=math.Clamp(forward*world/tangent,10,17)
            local k=d*tangent/(forward*world)
            target=eye+f*d+r*math.Clamp(delta:Dot(r)*k,-span,span)
                +u*math.Clamp(delta:Dot(u)*k,-span,span)
            normal=device:GetUp()
        end
    end
    local z=LerpVector(reach,r*0.80+u*(0.44+lift*0.27)-f*0.40,normal):GetNormalized()
    local x=r*0.58-u*0.88-f*0.52
    x=(x-z*x:Dot(z)):GetNormalized()
    return LerpVector(reach,rest,target)+u*(reach*(1-reach)*span*0.56),x:AngleEx(z)
end
