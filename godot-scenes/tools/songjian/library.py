"""Run in a separate Blender 5.2 --background --factory-startup process.
Audits the real glTF, then builds a portable PBR material library for authoring.
No dependency on add-ons or external font files. Does not write to the original glTF.
"""
import bpy, math, json, os, sys
from pathlib import Path
from mathutils import Vector
assert bpy.app.background, 'Background Blender only'
root=Path(__file__).resolve().parents[2]
out=root/'build/songjian-materials'
out.mkdir(parents=True,exist_ok=True)
review=root/'build/songjian-review'
review.mkdir(parents=True,exist_ok=True)
src=root/'songjian'
maps=src/'pbr/maps'
manifest=json.loads((maps/'manifest.json').read_text())
library=out/'Songjian-PBR.blend'
def audit():
    sc=bpy.context.scene
    data=dict(blender=bpy.app.version_string,units=sc.unit_settings.system,scale=sc.unit_settings.scale_length,
        engine=sc.render.engine,camera=sc.camera.name if sc.camera else None,objects=[o.name for o in sc.objects])
    print("Factory scene",data)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(src/'Songjian.glb'),import_pack_images=False)
    rows=[]
    for o in bpy.context.scene.objects:
        if o.type!='MESH':continue
        mesh=o.data
        rows.append(dict(mesh=o.name,dimensions=[round(d,4) for d in o.dimensions],
            uv=len(mesh.uv_layers),colors=len(mesh.color_attributes),vertices=len(mesh.vertices),
            normals=len(mesh.vertex_normals),faces=len(mesh.polygons),materials=[m.name for m in mesh.materials if m]))
    data.update(store=rows,count=len(rows),uv=sum(m['uv']>0 for m in rows),
        colors=sum(m['colors']>0 for m in rows),triangles=sum(m['faces'] for m in rows))
    assert len(rows)>=35 and data['uv']==len(rows) and data['colors']==len(rows)
    (review/'blender-audit.json').write_text(json.dumps(data,indent=2,ensure_ascii=False),encoding='utf8')
    print('AUDIT',len(rows),'meshes;',data['triangles'],'triangles',data['uv'],'UVs',data['colors'],'with irradiance')
palette=[
 ('walnut','Walnut','胡桃木',(.31,.121,.053)),('cedar','Cedar','香柏木',(.71,.352,.129)),
 ('limestone','Limestone','石灰石',(.407,.338,.269)),('marble','Marble','浅色大理石',(.95,.823,.674)),
 ('plaster','Plaster','灰泥',(.62,.533,.423)),('hide','Leather','焦糖色皮革',(.495,.192,.066)),
 ('linen','Linen','亚麻织物',(.44,.515,.612)),('alloy','Bronze','拉丝铜',(.97,.513,.163)),
 ('glaze','Glaze','陶瓷釉面',(.268,.479,.383)),('glass','Glass','玻璃',(.94,1.,.98))]
def mapped(key,label,num,tint):
    name=f'{num:02d}   {label}'
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    mat.use_fake_user=True
    mat['map']=key
    mat['tile_metres']=manifest[key]['metres']
    mat.diffuse_color=(*tint,1)
    mat.asset_mark()
    mat.asset_data.description=f'Songjian {key} · sRGB Base | OpenGL Normal | AO / Roughness / Metal'
    mat.asset_data.tags.new('Songjian')
    mat.asset_data.tags.new('PBR')
    nt=mat.node_tree
    nt.nodes.clear()
    link=nt.links.new
    def n(typ,x,y,name):
        a=nt.nodes.new('ShaderNode'+typ)
        a.location=(x,y)
        a.label=name
        return a
    target=n('OutputMaterial',580,180,'Surface')
    shader=n('BsdfPrincipled',244,180,'Songjian  /  '+label)
    link(shader.outputs[0],target.inputs[0])
    coord=n('TexCoord',-1310,40,'UV')
    repeat=n('VectorMath',-1080,40,'Metres per repeat')
    repeat.operation='MULTIPLY'
    repeat.inputs[1].default_value=tuple(.40/x for x in manifest[key]['metres'])+(1.,)
    link(coord.outputs['UV'],repeat.inputs[0])
    def bitmap(suffix,y):
        node=n('TexImage',-800,y,key+' / '+suffix)
        img=bpy.data.images.load(str(maps/(key+'_'+suffix+'.png')))
        img.colorspace_settings.name='sRGB' if suffix=='base' else 'Non-Color'
        img.pack()
        node.image=img
        link(repeat.outputs[0],node.inputs['Vector'])
        return node.outputs['Color']
    base=bitmap('base',530)
    orm=bitmap('orm',150)
    norm=bitmap('normal',-245)
    split=n('SeparateColor',-423,90,'AO   /   Roughness   /   Metalness')
    link(orm,split.inputs[0])
    mul=n('MixRGB',-431,474,'Material tint')
    mul.blend_type='MULTIPLY'
    mul.inputs[0].default_value=1
    mul.inputs[2].default_value=(*tint,1.)
    link(base,mul.inputs[1])
    ao=n('MixRGB',-125,422,'Cavity')
    ao.blend_type='MULTIPLY'
    ao.inputs[0].default_value=1.
    link(mul.outputs[0],ao.inputs[1])
    link(split.outputs[0],ao.inputs[2])
    link(ao.outputs[0],shader.inputs['Base Color'])
    link(split.outputs[1],shader.inputs['Roughness'])
    link(split.outputs[2],shader.inputs['Metallic'])
    normal=n('NormalMap',-191,-221,'Tangent  +Y')
    link(norm,normal.inputs['Color'])
    link(normal.outputs[0],shader.inputs['Normal'])
    if key=='glass':
        shader.inputs['Transmission Weight'].default_value=.91
        shader.inputs['IOR'].default_value=1.49
    if key=='hide':shader.inputs['Coat Weight'].default_value=.12
    if key=='linen':shader.inputs['Sheen Weight'].default_value=.24
    if key=='glaze':shader.inputs['Coat Weight'].default_value=.55
    return mat
def flat(name,rgb):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    m.diffuse_color=(*rgb,1)
    m.node_tree.nodes.get('Principled BSDF').inputs[0].default_value=(*rgb,1)
    return m
def tile(name,x,y,z,dims,mat,edge):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    o=bpy.context.object
    o.name=name
    o.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    for uv in o.data.uv_layers.active.data:
        uv.uv=uv.uv*4
    mod=o.modifiers.new('Rolled edge','BEVEL')
    mod.width=edge
    mod.segments=8
    mod.harden_normals=True
    o.modifiers.new('Weighted edges','WEIGHTED_NORMAL')
    o.data.materials.append(mat)
    return o
def label(txt,x,y,z,size,mat,alignment='CENTER'):
    cv=bpy.data.curves.new(txt,'FONT')
    cv.body=txt
    cv.size=size
    cv.space_character=1.085
    cv.align_x=alignment
    cv.align_y='CENTER'
    o=bpy.data.objects.new(txt,cv)
    bpy.context.collection.objects.link(o)
    o.location=(x,y,z)
    cv.materials.append(mat)
def light(name,p,energy,sz,sz2,color):
    data=bpy.data.lights.new(name,'AREA')
    data.energy=energy
    data.shape='RECTANGLE'
    data.size=sz
    data.size_y=sz2
    data.color=color
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    obj.location=p
    obj.rotation_euler=(-Vector(p)).to_track_quat('-Z','Y').to_euler()
def create():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene
    sc.name='松间足道 · PBR 材质样板'
    sc.unit_settings.system='METRIC'
    sc.world=bpy.data.worlds.new('Studio')
    sc.world.color=(.195,.193,.184)
    sc.render.engine='CYCLES'
    sc.cycles.samples=12
    sc.cycles.use_denoising=True
    sc.cycles.max_bounces=5
    sc.render.resolution_x=1440
    sc.render.resolution_y=860
    sc.render.resolution_percentage=100
    sc.render.image_settings.file_format='PNG'
    sc.render.filepath='//Sheet.png'
    bg=flat('Studio | Ground',(.043,.046,.046))
    type0=flat('Studio | Caption',(.76,.652,.539))
    tile('Sample surface',0,0,-.025,(4,4,.05),bg,.005)
    for i,(key,en,zh,c) in enumerate(palette):
        x=(i%5-2)*.473
        y=.269-(i//5)*.588
        mat=mapped(key,zh+'  '+en,i+1,c)
        tile(en,x,y,.032,(.388,.39,.055),mat,.023)
        label(f'{i+1:02d}    '+en.upper(),x,y-.256,.0001,.030,type0)
        if key=='glass':
            for u in range(-2,3):
                tile('Refraction | stripe',x+u*.046,y,.001,(.01,.27,.001),type0,.0004)
    label('SONGJIAN',-1.145,.643,.001,.071,type0,'LEFT')
    label('SPA   /   MATERIAL LIBRARY       01  -  10',1.145,.635,.001,.028,type0,'RIGHT')
    tile('Hairline',0,.552,.001,(2.29,.001,.001),type0,.0001)
    light('Window',(-1.71,1.13,2.32),115,1.45,1.05,(1.,.893,.778))
    light('Fill',(1.55,-.12,1.936),74,.96,1.42,(.85,.90,1.))
    light('Strip',(.65,1.26,.86),45,1.6,.103,(1.,.883,.69))
    bpy.ops.object.camera_add(location=(0,-1.55,5.5))
    cam=bpy.context.object
    cam.data.type='ORTHO'
    cam.data.ortho_scale=2.595
    cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.camera=cam
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.region_3d.view_perspective='CAMERA'
            sp.overlay.show_overlays=False
            sp.shading.color_type='MATERIAL'
            sp.shading.show_shadows=True
            sp.shading.show_cavity=True
    bpy.ops.object.select_all(action='DESELECT')
    sc.render.threads_mode='AUTO'
    bpy.ops.wm.save_as_mainfile(filepath=str(library),compress=True)
def check():
    bpy.ops.wm.open_mainfile(filepath=str(library),load_ui=False)
    sc=bpy.context.scene
    valid=[m for m in bpy.data.materials if m.asset_data and m.get('map')]
    images=[i for i in bpy.data.images if i.packed_file]
    assert len(images)==30 and len(valid)==10
    for m in valid:
        nt=m.node_tree
        sh=next(t for t in nt.nodes if t.type=='BSDF_PRINCIPLED')
        assert all(sh.inputs[i].is_linked for i in ['Normal','Roughness','Metallic','Base Color'])
    print('LIBRARY OK',len(valid),'materials',len(images),'embedded maps')
    sc.render.threads_mode='FIXED'
    sc.render.threads=4
    bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    if '--check' not in sys.argv:
        audit()
        create()
    check()
