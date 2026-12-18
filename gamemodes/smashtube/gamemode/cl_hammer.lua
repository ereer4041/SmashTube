-- Local X runs down the shaft. The striking face is centred at the
-- origin, perpendicular to +Z, so the end of a swing needs no offsets.
local ST=SmashTube
local mat=CreateMaterial("st_hammer_finish","UnlitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$model"]="1",
    ["$vertexcolor"]="1",["$nocull"]="1"
})
-- Wooden Hammer 01 by James Ray Cock, Poly Haven (CC0).
-- Decode the packed glTF once, retaining the original UVs and vertex normals.
local diffuse=Material("smashtube/wooden_hammer_01.jpg","smooth mips")
local tool=CreateMaterial("st_hammer_oak_01","VertexLitGeneric",{
    ["$basetexture"]="models/debug/debugwhite",["$model"]="1",["$nocull"]="1",
    ["$halflambert"]="1"
})
if not diffuse:IsError() then tool:SetTexture("$basetexture",diffuse:GetTexture("$basetexture")) end
local function buildTool()
    local data=util.Decompress(util.Base64Decode(include("cl_hammer_mesh.lua")))
    local cursor=1
    local function word()
        local a,b=data:byte(cursor,cursor+1)
        cursor=cursor+2
        return a+b*256
    end
    local function coord() return (word()-4096)/2540 end
    local function component()
        local n=data:byte(cursor)
        cursor=cursor+1
        return (n>=128 and n-256 or n)/127
    end
    local vertices={}
    for i=1,word() do
        vertices[i]={Vector(coord(),coord(),coord()),Vector(component(),component(),component()),
            word()/65535,word()/65535}
    end
    local body=Mesh(tool)
    mesh.Begin(body,MATERIAL_TRIANGLES,(#data-cursor+1)/6)
    while cursor<=#data do
        local v=vertices[word()]
        mesh.Position(v[1])
        mesh.Normal(v[2])
        mesh.Color(255,255,255,255)
        mesh.TexCoord(0,v[3],v[4])
        mesh.AdvanceVertex()
    end
    mesh.End()
    return body
end
local rubber={32,39,47}
local trim={112,91,62}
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
            {0.064,1.09,1.15,trim},{0.12,1.14,1.23,rubber},
            {0.14,1.43,1.52,sleeve},{0.18,1.37,1.46,sleeve},
            {0.23,1.56,1.65,sleeve},{1,1.96,2.1,sleeve}
        })
    else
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
if ST.GloveMesh then ST.GloveMesh:Destroy() end
ST.HammerMesh,ST.GloveMesh,ST.SleeveMesh=buildTool(),build(false),build(true)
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
    local fov=math.tan(math.rad(ST.HammerViewFOV or p:GetFOV())*0.5)*0.75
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
    local depth=math.Clamp(eye:Distance(device:GetPos())*0.72,6,math.min(66,15/fov))
    local span=depth*fov
    local size=math.min(1.05,span/8.2)
    local bob=math.sin(CurTime()*1.93)*0.012
    local rest=eye+f*depth+r*(span*(0.54+lift*0.08))+u*(span*(-0.16+bob+lift*0.50))
    local normal=device:GetUp()
    local target=aim or (eye+f*depth-u*span*0.31)
    local z=LerpVector(reach,r*0.8+u*(0.44+lift*0.32)-f*0.42,normal):GetNormalized()
    local x=r*0.54-u*0.86-f*0.49
    x=(x-z*x:Dot(z)):GetNormalized()
    local ang=x:AngleEx(z)
    local s=Lerp(reach,size,aim and 1 or size)
    local pos=LerpVector(reach,rest,target)+normal*(reach*(1-reach)*span*0.59)
    local wrist=pos+(x*8.34+z*2.54)*s
    -- Keep the sleeve outside the sight line even with a narrow telephoto FOV.
    local fore=(r*0.85-u*1.35-f*0.78)*(s*6.8)
    local gain=math.Clamp(0.65+render.GetLightColor(device:GetPos()):Length()*0.26,0.65,1.08)
    mat:SetVector("$color2",Vector(gain,gain,gain))
    render.SetMaterial(mat)
    draw(ST.GloveMesh,pos+z*(0.31*s),ang,Vector(s,s,s))
    draw(ST.SleeveMesh,wrist,fore:AngleEx(z),Vector(fore:Length(),s,s))
    render.SuppressEngineLighting(true)
    render.ResetModelLighting(gain*0.32,gain*0.34,gain*0.4)
    render.SetModelLighting(4,gain*1.74,gain*1.71,gain*1.6)
    render.SetModelLighting(1,gain*0.83,gain*0.91,gain*1.06)
    render.SetModelLighting(2,gain*0.68,gain*0.65,gain*0.62)
    render.SetMaterial(tool)
    draw(ST.HammerMesh,pos,ang,Vector(s,s,s))
    render.SuppressEngineLighting(false)
    render.ResetModelLighting(1,1,1)
end
