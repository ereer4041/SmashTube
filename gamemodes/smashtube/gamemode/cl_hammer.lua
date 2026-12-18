-- Local X runs down the shaft. The striking face is centred at the
-- origin, perpendicular to +Z, so the end of a swing needs no offsets.
local ST=SmashTube
local mat=CreateMaterial("st_hammer_finish","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$model"]="1",
    ["$vertexcolor"]="1",["$nocull"]="1"
})
local steel={135,149,164}
local gunmetal={56,67,81}
local rubber={32,39,47}
local amber={235,135,32}
local glove={59,65,68}
local sleeve={46,62,81}
local function build(arm)
    local tris={}
    local function triangle(a,b,c,color,shade)
        tris[#tris+1]={a,b,c,color,shade}
    end
    -- Loft bevelled octagonal sections. Each row gives distance, two
    -- half-widths, finish of the preceding band and optional lateral shift.
    local function loft(axis,origin,rows)
        local prev
        for _,row in ipairs(rows) do
            local p,r,h,col,shift=row[1],row[2],row[3],row[4],row[5] or 0
            local ring={}
            local bevel=axis=="z" and 0.75 or 0.45
            local function point(x,y)
                if axis=="z" then return origin+Vector(x*r,y*h,p) end
                return origin+Vector(p,x*r+shift,y*h)
            end
            for i,v in ipairs({{-bevel,-1},{bevel,-1},{1,-bevel},{1,bevel},
                    {bevel,1},{-bevel,1},{-1,bevel},{-1,-bevel}}) do
                ring[i]=point(v[1],v[2])
            end
            for i=1,8 do
                local j=i%8+1
                if prev then
                    local a,b,c,d=prev[i],prev[j],ring[j],ring[i]
                    local normal=(b-a):Cross(d-a):GetNormalized()
                    local shade=0.76+normal:Dot(Vector(-0.15,-0.28,0.31))
                    if col==steel or col==gunmetal then
                        shade=shade+0.58*math.abs(normal:Dot(Vector(-0.69,-0.71,0.11)))^8
                    end
                    triangle(a,b,c,col,shade)
                    triangle(a,c,d,col,shade)
                end
                if not prev or row==rows[#rows] then
                    triangle(point(0,0),ring[i],ring[j],col,prev and 1.08 or 0.75)
                end
            end
            prev=ring
        end
    end
    if arm then
        loft("x",vector_origin,{
            {0,0.82,0.91,rubber},{0.055,1.08,1.14,rubber},
            {0.064,1.09,1.15,amber},{0.12,1.14,1.23,rubber},
            {0.14,1.43,1.52,sleeve},{0.18,1.37,1.46,sleeve},
            {0.23,1.56,1.65,sleeve},{1,1.96,2.1,sleeve}
        })
    else
        -- Hardened striking face, dark forged waist, tapered cross peen.
        loft("z",vector_origin,{
            {0,0.46,0.46,steel},{0.06,0.51,0.51,steel},
            {0.41,0.51,0.51,steel},{0.48,0.45,0.45,steel},
            {0.94,0.42,0.42,gunmetal},{1.31,0.62,0.53,gunmetal},
            {2.35,0.62,0.53,gunmetal},{2.54,0.49,0.45,gunmetal},
            {3.55,0.13,0.55,gunmetal},{3.77,0.09,0.55,steel},
            {3.83,0.055,0.51,steel}
        })
        loft("x",Vector(0,0,1.82),{
            {-0.68,0.29,0.38,amber},{-0.64,0.32,0.41,amber},
            {0.56,0.32,0.41,amber},{0.63,0.42,0.49,rubber},
            {1.33,0.38,0.46,rubber},{1.46,0.32,0.40,amber},
            {4.75,0.33,0.42,amber},{4.88,0.39,0.48,rubber},
            {5.02,0.39,0.48,amber},{5.11,0.40,0.48,rubber},
            {9.8,0.43,0.53,rubber},{10.02,0.47,0.59,amber},
            {10.3,0.45,0.55,rubber},{10.4,0.34,0.45,rubber}
        })
        -- Padded work glove. Knuckles wrap around the shaft, the thumb
        -- crosses the forefinger and the cuff continues into the sleeve.
        loft("x",Vector(0,0,2.37),{
            {5.88,0.38,0.37,glove},{6.33,0.92,0.66,glove},
            {8.6,1.03,0.75,glove},{9.52,0.89,0.74,rubber}
        })
        for i=0,3 do
            local x=6.3+i*0.77
            loft("z",Vector(x,-0.02,1.78),{
                {-0.86,0.26,0.37,rubber},{-0.71,0.35,0.72,rubber},
                {-0.33,0.38,0.91,glove},{0.26,0.37,0.94,rubber},
                {0.66,0.37,0.92,glove},{0.96,0.29,0.65,glove}
            })
        end
        loft("x",Vector(0,0,2.16),{
            {5.49,0.19,0.22,rubber,-0.58},{5.76,0.35,0.4,rubber,-0.65},
            {6.27,0.38,0.41,glove,-0.81},{7.4,0.42,0.48,glove,-0.87},
            {8.4,0.43,0.52,glove,-0.58}
        })
    end
    local result=Mesh()
    mesh.Begin(result,MATERIAL_TRIANGLES,#tris)
    for _,tri in ipairs(tris) do
        local col,k=tri[4],tri[5]
        for i=1,3 do
            mesh.Position(tri[i])
            mesh.Color(math.min(col[1]*k,255),math.min(col[2]*k,255),math.min(col[3]*k,255),255)
            mesh.TexCoord(0,0,0)
            mesh.AdvanceVertex()
        end
    end
    mesh.End()
    return result
end
if ST.HammerMesh then ST.HammerMesh:Destroy() ST.SleeveMesh:Destroy() end
ST.HammerMesh,ST.SleeveMesh=build(false),build(true)
local function draw(model,pos,ang,scale)
    local m=Matrix()
    m:SetTranslation(pos)
    m:SetAngles(ang)
    m:Scale(scale)
    cam.PushModelMatrix(m)
        model:Draw()
    cam.PopModelMatrix()
end

function ST.DrawHammer(p,device,aim,charge,t,power)
    local eye,view=EyePos(),EyeAngles()
    local f,r,u=view:Forward(),view:Right(),view:Up()
    local ray=gui.ScreenToVector(ScrW()*0.5,0)
    local fov=math.Clamp(ray:Dot(u)/math.max(0.1,ray:Dot(f)),0.13,1.2)
    local reach,lift=0,charge
    if t then
        if t<ST.SwingTime then
            reach=math.Clamp(t/ST.SwingTime,0,1)^2
            lift=power*(1-reach)
        else
            reach=math.max(0,1-(t-ST.SwingTime)/ST.Recovery)^3
            lift=0
        end
    end
    local depth=math.Clamp(eye:Distance(device:GetPos())*0.61,8,19)
    local span=depth*fov
    local size=span/9.6
    local bob=math.sin(CurTime()*1.93)*0.012
    local rest=eye+f*depth+r*(span*(0.55+lift*0.10))+u*(span*(-0.15+bob+lift*0.47))
    local normal=device:GetUp()
    local target=aim or (eye+f*depth-u*span*0.31)
    local z=LerpVector(reach,r*0.8+u*(0.44+lift*0.32)-f*0.42,normal):GetNormalized()
    local x=r*0.54-u*0.86-f*0.49
    x=(x-z*x:Dot(z)):GetNormalized()
    local ang=x:AngleEx(z)
    local s=Lerp(reach,size,aim and math.min(1,size*2.7) or size)
    local pos=LerpVector(reach,rest,target)+normal*(reach*(1-reach)*span*0.59)
    local wrist=pos+(x*8.34+z*2.23)*s
    local fore=eye+f*5.5+r*(7*fov)-u*(10*fov)-wrist
    local gain=math.Clamp(0.65+render.GetLightColor(device:GetPos()):Length()*0.26,0.65,1.08)
    mat:SetVector("$color2",Vector(gain,gain,gain))
    render.SetMaterial(mat)
    draw(ST.HammerMesh,pos,ang,Vector(s,s,s))
    draw(ST.SleeveMesh,wrist,fore:AngleEx(z),Vector(fore:Length(),s,s))
end
