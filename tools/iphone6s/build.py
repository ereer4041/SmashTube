"""SmashTube iPhone 6s. One Blender unit = 1 mm, display faces +Z."""
import bpy, math, json, base64, lzma, struct
from math import sin, cos, pi
from pathlib import Path
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt, intersect_point_tri_2d

scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 0.001
scene.unit_settings.length_unit = 'MILLIMETERS'
root = bpy.data.collections.new("iPhone 6s | Space Gray")
scene.collection.children.link(root)
parts = {}
mats = {}

def material(name, rgb, metal=0, rough=.35):
    m = bpy.data.materials.new(name)
    if bpy.app.version<(5,0,0): m.use_nodes=True
    c = [((int(rgb[i:i+2],16)/255)**2.2) for i in (0,2,4)] + [1]
    m.diffuse_color = [min(1,v*1.72) for v in c]
    m.metallic, m.roughness = metal, rough
    m["srgb"]=rgb
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs['Base Color'].default_value = c
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = rough
    mats[name] = m
    return m

alloy = material("Space gray", "a6a6ab", .65, .34)
edge = material("Diamond cut", "d2d3d9", .9, .18)
band = material("Antenna", "79797f", .1, .48)
glass = material("Black glass", "111216", .15, .12)
coal = material("Gasket", "26262c", .05, .43)
hole = material("Recess", "07080b", .1, .3)
steel = material("Steel", "62636a", .78, .2)
mirror = material("Polished graphite", "282931", .85, .13)
lens = material("Sapphire", "172546", .44, .1)
sky = material("Coating", "5777ab", .3, .15)
flash = material("Flash", "f7e6bd")


def obj(name, verts, faces, mat, group="Housing", smooth=False):
    if group not in parts:
        parts[group] = bpy.data.collections.new(group)
        root.children.link(parts[group])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.materials.append(mat)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = len(p.vertices)==4
        mesh.set_sharp_from_angle(angle=math.radians(42))
    ob = bpy.data.objects.new(name, mesh)
    parts[group].objects.link(ob)
    return ob

def ring(w,h,r,n):
    r=min(w/2,h/2,r)
    for k,(i,j) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for a in range(n+1):
            t=(k+a/n)*pi/2
            yield (i*(w/2-r)+cos(t)*r,j*(h/2-r)+sin(t)*r)

def loft(name,x,y,w,h,r,profile,mat,group="Housing",axis="Z",n=8,caps=(True,True),inset_sides=False):
    verts,faces=[],[]
    for z,b in profile:
        if w==h and w==2*r:
            outline=[((r-b)*cos(pi*i/(2*n)),(r-b)*sin(pi*i/(2*n))) for i in range(4*n)]
        else:
            outline=list(ring(w-2*b,h-2*b,r-b,n))
            outline=[p for i,p in enumerate(outline) if math.dist(p,outline[i-1])>1e-5]
        count=len(outline)
        for u,v in outline:
            a,c=x+u,y+v
            verts.append((a,c,z) if axis=='Z' else (z,c,-a) if axis=='X' else (a,-z,c))
    if caps[0]: faces.append(tuple(reversed(range(count))))
    for start in range(0,len(verts)-count,count):
        for i in range(count):
            a=start+i
            b=start+(i+1)%count
            if inset_sides:
                # The long sides and bottom are generated with their own inlays.
                dx,dy=verts[b][0]-verts[a][0],verts[b][1]-verts[a][1]
                if abs(dy)>h/2 or (abs(dx)>w/2 and verts[a][1]<0): continue
            faces.append((a,b,b+count,a+count))
    if caps[1]: faces.append(tuple(range(len(verts)-count,len(verts))))
    return obj(name,verts,faces,mat,group,True)

# Subdivide each flat face at material boundaries. A triangle belongs to
# exactly one finish, even in a nested detail like the Home button or lens.
class Inlays:
    def __init__(self,z,group):
        self.z,self.group=z,group
        self.xy,self.loops,self.tags=[],[],[]

    def add(self,name,mat,outline):
        xy=[(p[0],p[1]) for p in outline]
        area=sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(xy,xy[1:]+xy[:1]))
        if area<0: xy.reverse()
        self.loops.append(tuple(range(len(self.xy),len(self.xy)+len(xy))))
        self.xy.extend(Vector(p) for p in xy)
        self.tags.append((name,mat))

    def rounded(self,name,mat,x,y,w,h,r,n=5):
        self.add(name,mat,[(x+dx,y+dy) for dx,dy in ring(w,h,r,n)])

    def circle(self,name,mat,x,y,d,n=32):
        self.add(name,mat,[(x+d/2*cos(2*pi*i/n),y+d/2*sin(2*pi*i/n)) for i in range(n)])

    def build(self,project=None,creases=()):
        edges=[]
        for a,b in creases:
            edges.append((len(self.xy),len(self.xy)+1))
            self.xy.extend((Vector(a),Vector(b)))
        points,_,tris,_,_,owners=delaunay_2d_cdt(self.xy,edges,self.loops,1,1e-5,True)
        groups={}
        for tri,ids in zip(tris,owners):
            if 0 not in ids: continue
            name,mat=self.tags[max(ids)]
            if mat is None: continue  # actual cutout for a separate part
            groups.setdefault((name,mat),[]).append(tri if self.z>0 else tri[::-1])
        for (name,mat),faces in groups.items():
            index={i:j for j,i in enumerate(sorted({i for face in faces for i in face}))}
            verts=[project(*points[i]) if project else (*points[i],self.z) for i in index]
            obj(name,verts,[tuple(index[i] for i in f) for f in faces],mat,self.group)

profile=[(-3.55,3.55),(-3.48,2.85),(-3.28,2.2),(-2.95,1.58),
         (-2.51,1.04),(-1.97,.60),(-1.36,.27),(-.69,.07),(0,0),
         (.7,.07),(1.36,.27),(1.97,.6),(2.43,1.0)]
loft("01 | Unibody",0,0,67.1,138.3,10.8,profile,alloy,n=12,caps=(False,False),inset_sides=True)
# Join perimeter rings edge to edge. Avoid internal caps behind the LCD:
# at a distance even a 1 mm gap can collapse to one depth value in Source.
loft("02 | Rim",0,0,65.1,136.3,9.8,[(2.43,0),(2.65,.2)],edge,n=12,caps=(False,False))
loft("03 | Seal",0,0,64.7,135.9,9.6,[(2.65,0),(2.85,.1)],coal,n=12,caps=(False,False))
loft("04 | Curved cover",0,0,64.5,135.7,9.5,[(2.85,0),(3.1,.15),(3.37,.52),(3.51,1.04),(3.55,1.42)],glass,"Front",n=12,caps=(False,False))

front=Inlays(3.55,"Front")
front.rounded("Cover border",glass,0,0,61.66,132.86,8.08,12)
screen_w,screen_h=58.42,104.0
u,v=screen_w/2,screen_h/2
front.add("LCD window",None,[(-u,-v),(u,-v),(u,v),(-u,v)])
front.circle("Home bezel",steel,0,-60.65,11.3,56)
front.circle("Touch ID",glass,0,-60.65,10.22,56)
front.rounded("Receiver lip",coal,0,60.25,11.25,1.62,.81)
front.rounded("Receiver",hole,0,60.25,10.8,1.18,.59)
front.circle("FaceTime HD",coal,-10.5,60.25,2.46)
front.circle("Front lens",lens,-10.5,60.25,1.69)
front.circle("Ambient sensor",hole,0,64.2,1.78)
front.build()

rear=Inlays(-3.55,"Back")
rear.rounded("Back plate",alloy,0,0,60,131.2,7.25,12)
for s in (-1,1):
    y=s*57.15
    rear.rounded("Antenna",band,0,y,60.5,2.1,.1)
cx,cy=24.9,62.05
loft("Lens barrel",cx,cy,7.65,7.65,3.825,[(-4.38,.34),(-4.24,.14),(-3.77,.02),(-3.44,0)],edge,"Camera",n=12,caps=(False,True))
optics=Inlays(-4.38,"Camera")
optics.circle("Barrel rim",edge,cx,cy,6.97,48)
for i,(d,m) in enumerate([(6.85,mirror),(6.1,hole),(3.7,lens),(2.6,hole)]):
    optics.circle("Rear optics %d"%i,m,cx,cy,d,40)
optics.circle("Lens reflection",sky,cx+.8,cy+.9,.8)
optics.build()
rear.circle("Rear mic",hole,19.55,cy,1.25)
rear.circle("Flash rim",steel,14.95,cy,4.48)
rear.circle("True Tone flash",flash,14.95,cy,3.92)

# Partition the curved edges in (length, height), then wrap the triangles
# around the same profile as the corners. Don't span a bevel with a flat face.
def side_panel(width,normal,group):
    part=Inlays(normal,group)
    a,b=profile[0][0],profile[-1][0]
    part.add("Shell",alloy,[(-width,a),(width,a),(width,b),(-width,b)])
    return part

def inset(z):
    for (a,i),(b,j) in zip(profile,profile[1:]):
        if z<=b: return i+(j-i)*(z-a)/(b-a)
    return profile[-1][1]

def creases(width):
    return [((-width,z),(width,z)) for z,_ in profile[1:-1]]

for side in (-1,1):
    part=side_panel(58.35,side,"Controls")
    for y in (-57.15,57.15):
        part.rounded("Antenna edge",band,y,0,2.1,8,.1)
    if side==1:
        part.rounded("SIM outline",steel,6.5,0,15.9,2.95,1.47)
        part.rounded("Nano SIM",alloy,6.5,0,15.53,2.58,1.29)
        part.circle("Ejector",hole,.43,0,.96,16)
    keys=[("Lock",35.6,10.6)] if side==1 else [
        ("Volume +",35.6,10.6),("Volume -",21.8,10.6),("Silent",49.1,6.1)]
    for name,y,length in keys:
        part.rounded(name+" seat",coal,y,0,length+.56,2.95,1.475)
        a,b=sorted((side*33.26,side*34.06))
        loft(name,0,y,2.28,length,1.14,[(a,0),(b,0)],alloy,"Controls","X",5)
    part.build(lambda y,z: (side*(33.55-inset(z)),y,z),creases(58.35))

bottom=side_panel(22.75,1,"Ports")
for name,x,w,h in [("Lightning",0,8.35,2.64),("Headphones",-20.6,3.54,3.54)]:
    bottom.rounded(name+" rim",steel,x,0,w+.55,h+.55,(h+.55)/2)
    bottom.rounded(name,hole,x,0,w,h,h/2)
for x in (-7.35,7.35):
    bottom.circle("Pentalobe",steel,x,0,1.65,16)
    bottom.circle("Screw drive",hole,x,0,.68,12)
for i in range(6):
    bottom.circle("Loudspeaker",hole,10.18+i*2.29,0,1.63,16)
bottom.circle("Mic",hole,-14.7,0,1.48,16)
bottom.build(lambda x,z: (x,inset(z)-69.15,z),creases(22.75))

# Draw the two outlines in coordinates as seen from the rear.
def emblem(name,start,curves):
    contour=[]
    p=start
    for q,r,t in curves:
        for i in range(6):
            a=i/6
            uv=[(1-a)**3*p[k]+3*(1-a)**2*a*q[k]+3*(1-a)*a*a*r[k]+a**3*t[k] for k in (0,1)]
            contour.append((-uv[0],32-uv[1],-3.61))
        p=t
    rear.add(name,mirror,contour)

emblem("Badge",(0,-3.7),[
    ((2,-4.32),(4.34,-5.3),(6.27,-2.8)),
    ((3.85,-1.54),(3.68,1.85),(6.63,3.02)),
    ((5.83,5.25),(4.3,7.71),(3,7.71)),
    ((2,7.71),(1.32,7.05),(0,7.05)),
    ((-1.42,7.05),(-1.95,7.88),(-3.01,7.75)),
    ((-4.9,7.65),(-7.12,3.42),(-7.0,.38)),
    ((-7,-3.38),(-4.22,-5.4),(-1.8,-4.34)),
    ((-1.3,-4.19),(-.42,-3.7),(0,-3.7))])
emblem("Leaf",(.04,-4.6),[
    ((-.11,-6.59),(1.82,-8.51),(3.56,-8.62)),
    ((3.66,-6.47),(1.71,-4.56),(.04,-4.6))])

parts["Branding"]=bpy.data.collections.new("Branding")
root.children.link(parts["Branding"])

def inscription(body,y,size):
    font=bpy.data.curves.new('Engraving','FONT')
    font.body=body
    font.align_x='CENTER'
    font.align_y='CENTER'
    font.size=size
    font.resolution_u=4
    tmp=bpy.data.objects.new('Lettering',font)
    parts['Branding'].objects.link(tmp)
    bpy.context.view_layer.update()
    mesh=bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp,do_unlink=True)
    label=bpy.data.objects.new(body,mesh)
    label.rotation_euler.y=pi
    label.location=(0,y,-3.62)
    mesh.materials.append(steel)
    parts['Branding'].objects.link(label)
    return label

def engrave(text,y,size):
    label=inscription(text,y,size)
    label.data.calc_loop_triangles()
    for triangle in label.data.loop_triangles:
        rear.add(text,steel,[(-p.x,p.y+y) for p in (label.data.vertices[i].co for i in triangle.vertices)])
    bpy.data.objects.remove(label,do_unlink=True)

engrave("iPhone",-31.8,5.45)
rear.rounded("S frame",steel,0,-37.4,3.8,3.8,.85)
rear.rounded("S inset",alloy,0,-37.4,3.24,3.24,.57)
engrave("S",-37.4,3.25)
rear.build()
inscription("Designed by Apple in California   Assembled in China",-44.25,1.16)
inscription("Model A1688",-45.76,1.1)
bpy.context.view_layer.update()

# Layered, original lock-screen wallpaper. Its vertex colours are also exported.
scene.view_settings.view_transform='Standard'
colors=['12203f','194386','3152c1','148fe0','50daf5','a1f2ff',
        '343a99','7a3ecd','d0559c','ff785c','ffbd7a','381943','170f2d']
rows=[(52,0,0),(34,-3,3),(18,13,-4),(12,17,-6),(8,19,-6),(7,19,-6),
      (6,19,-6),(-1,20,-7),(-10,22,-9),(-14,21,-8),(-15,21,-8),(-17,21,-8),(-52,0,0)]
points,faces=[],[]
steps=24
for j,(y,slope,curve) in enumerate(rows):
    for k in range(steps+1):
        t=k/steps*2-1
        points.append((screen_w/2*t,y+slope*t+curve*sin(t*3),front.z))
        if k and j:
            i=len(points)-1
            faces.append((i-1,i,i-steps-1,i-steps-2))
wall=material("Aurora","ffffff")
wallObj=obj("Aurora",points,faces,wall,"Screen")
mesh=wallObj.data
attr=mesh.color_attributes.new(name="Aurora",type='FLOAT_COLOR',domain='POINT')
for i,c in enumerate(attr.data):
    rgb=colors[i//(steps+1)]
    c.color=[(int(rgb[k:k+2],16)/255)**2.2 for k in (0,2,4)]+[1]
nodes=wall.node_tree.nodes
vc=nodes.new("ShaderNodeVertexColor")
vc.layer_name="Aurora"
shader=nodes.get("Principled BSDF")
wall.node_tree.links.new(vc.outputs['Color'],shader.inputs['Base Color'])
wall.node_tree.links.new(vc.outputs['Color'],shader.inputs['Emission Color'])
shader.inputs['Emission Strength'].default_value=.85
ink=material("Clock","ffffff")
text_shader=ink.node_tree.nodes.get('Principled BSDF')
text_shader.inputs['Emission Color'].default_value=(1,1,1,1)
text_shader.inputs['Emission Strength'].default_value=1.5
for text,y,size in (("9:41",32,14.4),("Friday, September 25",23,3.05),("slide to unlock",-41,3.6)):
    label=inscription(text,y,size)
    parts['Branding'].objects.unlink(label)
    parts['Screen'].objects.link(label)
    label.location.z=3.68
    label.rotation_euler.y=0
    label.data.materials[0]=ink

for ob in root.all_objects:
    if ob==wallObj: continue
    mesh=ob.data
    tint=mesh.materials[0].diffuse_color
    colors=mesh.color_attributes.new(name="Finish",type="FLOAT_COLOR",domain="POINT")
    for v in colors.data: v.color=tint

for area in bpy.context.screen.areas if bpy.context.screen else []:
    if area.type=='VIEW_3D':
        sh=area.spaces.active.shading
        sh.color_type='VERTEX'
        sh.show_specular_highlight=True

# A simple product camera and softboxes for F12. Non-mesh objects are
# excluded from the game export and hidden from the modelling viewport.
def studio(name, data, location):
    if 'Studio' not in parts:
        parts['Studio']=bpy.data.collections.new('Studio')
        root.children.link(parts['Studio'])
    ob=bpy.data.objects.new(name,data)
    parts['Studio'].objects.link(ob)
    ob.location=location
    ob.rotation_euler=(-Vector(location)).to_track_quat('-Z','Y').to_euler()
    ob.hide_viewport=True
    return ob

camera=bpy.data.cameras.new("Product camera")
camera.type="ORTHO"
camera.ortho_scale=164
camera.clip_end=2000
scene.camera=studio("Product camera",camera,(-110,45,380))
for i,(position,energy,size) in enumerate([((-120,80,170),370000,130),((145,110,-115),510000,160),((115,-175,120),165000,85)]):
    light=bpy.data.lights.new("Softbox","AREA")
    light.energy=energy
    light.shape='RECTANGLE'
    light.size=size
    light.size_y=size*1.6
    studio("Softbox "+str(i+1),light,position)
scene.render.engine='CYCLES'
scene.cycles.samples=10
scene.cycles.use_denoising=True
scene.render.resolution_x=900
scene.render.resolution_y=1440
scene.render.resolution_percentage=100
scene.render.film_transparent=True

# Bake per-vertex shading for the cached runtime meshes. Blender is right-handed,
# while the Source triangle list expects the winding reversed.
def export(path):
    vertices,indices,lookup,display=[],[],{},[]
    for ob in root.all_objects:
        if ob.type!="MESH": continue
        mesh=ob.data
        m=mesh.materials[0]
        if m==ink or ob.name.startswith(("Designed by","Model A")): continue
        rgb=[int(m["srgb"][i:i+2],16) for i in (0,2,4)]
        mesh.calc_loop_triangles()
        wm=ob.matrix_world
        for tri in mesh.loop_triangles:
            for loop in reversed(tri.loops):
                index=mesh.loops[loop].vertex_index
                p=wm@mesh.vertices[index].co
                n=wm.to_3x3()@mesh.corner_normals[loop].vector
                gain=1+.07*(p.y/69)+.045*(p.x/34)
                if m in (alloy,edge,band,steel,mirror):
                    gain+=.14*n.y-.19*n.x-.17*(1-abs(n.z))+.29*max(0,n.dot(Vector((-.84,.05,.54))))**8
                color=[min(255,round(v*gain)) for v in rgb]
                if m==wall:
                    color=[round(255*v**(1/2.2)) for v in mesh.color_attributes["Aurora"].data[index].color[:3]]
                key=tuple(round(c*100) for c in p)+tuple(color)
                if key not in lookup:
                    vertices.append(key)
                    lookup[key]=len(vertices)
                (display if m==wall else indices).append(lookup[key])
    # Catch hidden caps even when they are buried below the cover. Test the
    # quantized geometry that the game actually loads, not the Blender view.
    samples=[Vector((x,y)) for x in (-2700,17,2700) for y in (-4950,11,4950)]
    def coverage(stream):
        counts=[0]*len(samples)
        for start in range(0,len(stream),3):
            tri=[vertices[i-1] for i in stream[start:start+3]]
            if min(p[2] for p in tri)<0: continue
            xy=[Vector(p[:2]) for p in tri]
            for i,point in enumerate(samples):
                if intersect_point_tri_2d(point,*xy): counts[i]+=1
        return counts
    assert not any(coverage(indices)), "Another face spans the LCD cutout"
    assert all(n==1 for n in coverage(display)), "Missing or overlapping LCD triangles"
    assert len(indices)<65535
    data=json.dumps([vertices,indices,display],separators=(',',':')).encode('ascii')
    blob=lzma.compress(data,format=lzma.FORMAT_ALONE,preset=6)
    blob=blob[:5]+struct.pack('<Q',len(data))+blob[13:]
    encoded=base64.b64encode(blob).decode()
    print("SmashTube",len(vertices),(len(indices)+len(display))//3,len(encoded))
    assert len(encoded)<62000
    path.write_text("-- Generated by tools/iphone6s/build.py. Positions in 0.01 mm, RGB, indices.\nreturn \""+encoded+"\"\n",encoding="ascii")

bpy.context.view_layer.update()
export(Path(__file__).resolve().parents[2]/"gamemodes/smashtube/gamemode/cl_6s_mesh.lua")
