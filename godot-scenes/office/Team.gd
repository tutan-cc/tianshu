extends Control
var office
var cards=[
 ["阿澈","空间设计","校准工位与通道净宽","核对工位间距|检查玻璃门开启范围|验证主通道通行|输出动线检查记录",42.0,"运行中"],
 ["米粒","视觉开发","优化玻璃和木饰面反射","比对日间采样|检查玻璃透光|等待确认夜景亮度|复核铭牌清晰度",65.0,"待确认"],
 ["小川","质量测试","回归测试办公室交互","检查入口碰撞|复测会议室屏幕|验证灯光和座椅|整理复测记录",86.0,"运行中"]]
var colors=[Color("6febc4"),Color("ffca76"),Color("84caff")]
var units=[]
var selected=-1
var opened=false
var focus=-1
var flow=0.
var timer=0.
var external=false
var bad=false
var path=""
var previous=""
var font=ThemeDB.fallback_font
var pale=Color("eaf3f2")
var dim=Color("a9bfc4")
var spots=[10.927,14.087,17.249]
var paints={}
func oval(parent,p,r,c):
 var m=MeshInstance3D.new()
 var shape=SphereMesh.new()
 shape.radius=1.
 shape.height=2.
 shape.radial_segments=24
 shape.rings=14
 m.mesh=shape
 m.scale=r
 m.position=p
 if not paints.has(c):
  var a=StandardMaterial3D.new()
  a.albedo_color=c
  a.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  a.vertex_color_use_as_albedo=false
  var sh=Shader.new()
  sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 paint:source_color;
uniform float night;
void fragment(){
 vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
 float k=max(0.,dot(n,normalize(vec3(.34,.86,-.42))));
 float spec=pow(max(0.,dot(reflect(-VIEW,NORMAL),mat3(VIEW_MATRIX)*normalize(vec3(.2,.87,-.35)))),22.);
 ALBEDO=(paint*(.63+.33*k+.105*n.y)+vec3(.023*spec+.046*pow(1.-abs(dot(NORMAL,VIEW)),3.)))*(1.-.46*night);
}"""
  var mat=ShaderMaterial.new()
  mat.shader=sh
  mat.set_shader_parameter("paint",c)
  paints[c]=mat
 m.material_override=paints[c]
 parent.add_child(m)
 return m
func setup(home):
 office=home
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 path=OS.get_executable_path().get_base_dir().path_join("team.json") if OS.has_feature("template") else ProjectSettings.globalize_path("res://team.json")
 for i in 3:
  var node=Node3D.new()
  office.add_child(node)
  node.position=Vector3(spots[i]-1.051,0.,3.065)
  var ink=colors[i]
  var h=Node3D.new()
  node.add_child(h)
  h.position=Vector3(.063,1.25,0)
  var eyes=[]
  var wrists=[]
  person(node,h,i,eyes,wrists)
  var screen=MeshInstance3D.new()
  var q=QuadMesh.new()
  q.size=Vector2(.357,.245)
  screen.mesh=q
  node.add_child(screen)
  screen.position=Vector3(.809,1.060,0.)
  screen.rotation=Vector3(-.108,-PI*.5,0.)
  var chip=ShaderMaterial.new()
  var code=Shader.new()
  code.code="""shader_type spatial;
render_mode unshaded;
uniform float progress;
uniform vec3 accent:source_color;
void fragment(){
 vec3 c=vec3(.063,.123,.166);
 if(UV.y<.145)c=vec3(.12,.21,.26);
 if(UV.x>.065&&UV.x<.93){
  if(UV.y>.805&&UV.y<.883)c=UV.x<.065+progress*.865?accent:vec3(.21,.29,.33);
  if(UV.y>.218&&UV.y<.74){
   float row=floor((UV.y-.218)*12.);
   float len=.41+.42*fract(row*.618+.34);
   if(fract((UV.y-.218)*12.)<.38&&UV.x<len)c=UV.x<.17?accent:vec3(.47,.59,.63);
  }
 }
 ALBEDO=c;
}"""
  chip.shader=code
  chip.set_shader_parameter("accent",ink)
  screen.material_override=chip
  units.append([node,h,eyes,wrists,chip])
 sync()
func sync():
 if !FileAccess.file_exists(path):
  bad=external
  return
 var raw=FileAccess.get_file_as_string(path)
 if raw==previous and previous!="":
  bad=false
  return
 bad=true
 var parser=JSON.new()
 if parser.parse(raw)!=OK:return
 var data=parser.data
 if typeof(data)!=TYPE_ARRAY or data.size()!=3:return
 var next=[]
 for row in data:
  if typeof(row)!=TYPE_DICTIONARY:return
  for k in ["name","role","task","status","steps"]:
   if typeof(row.get(k))!=TYPE_STRING or row[k].strip_edges()=="":return
  if typeof(row.get("progress")) not in [TYPE_INT,TYPE_FLOAT] or row.progress<0 or row.progress>100 or row.steps.split("|").size()!=4:return
  next.append([row.name.left(7),row.role.left(8),row.task.left(23),row.steps,row.progress,row.status.left(6)])
 cards=next
 external=true
 previous=raw
 bad=false
func jump(i):
 office.stand()
 var p=Vector3(spots[i]-1.27,1.49,4.72)
 if not office.clear(p):return false
 office.warp(p,units[i][0].position+Vector3(.27,1.04,0),56.)
 office.remain=0.
 return true
func toggle(i):
 opened=!opened
 selected=i
 office.release_pointer()
 if !opened:office.remain=0.
 queue_redraw()
func operate(i):
 if external or bad:return
 var d=cards[i]
 if d[5]=="已完成":d[4]=0.
 d[5]="已暂停" if d[5]=="运行中" else "运行中"
 if d[3].contains("等待确认"):d[3]=d[3].replace("等待确认","校准")
func handle(e):
 if e is InputEventKey and e.pressed and !e.echo:
  if e.keycode==KEY_TAB or (opened and e.keycode==KEY_ESCAPE):
   toggle(-1)
   return true
  if opened:
   if e.keycode in [KEY_1,KEY_2,KEY_3]:selected=e.keycode-KEY_1
   if e.keycode==KEY_ENTER and selected>=0:
    if jump(selected):toggle(-1)
   return true
  if e.keycode==KEY_8:jump(1);return true
  if e.keycode==KEY_E and focus>=0:
   toggle(focus)
   return true
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
  if opened:
   var p=get_local_mouse_position()-Vector2(220,128)
   if Rect2(758,10,70,58).has_point(p):toggle(-1);return true
   for i in 3:
    if Rect2(24,99+i*100,274,92).has_point(p):selected=i
   if Rect2(336,355,200,62).has_point(p):
    if jump(maxi(0,selected)):toggle(-1)
   if Rect2(567,355,230,62).has_point(p):operate(maxi(0,selected))
   return true
  if focus>=0 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
   toggle(focus)
   return true
 return opened
var card_state=[]
var blockers=[]
var prepared=false
var draws=0
func screened(point):
 # Only full height architecture, moving leaves and monitor strips block name tags.
 if !prepared:
  for r in office.spec.collisions:
   if minf(r[2],r[3])<.15 or (r[0]<8. and r[3]>1.4):
    blockers.append([Transform3D(Basis(Vector3.UP,r[4]),Vector3(r[0],0.,r[1])).affine_inverse(),AABB(Vector3(-r[2],0.,-r[3]),Vector3(2*r[2],2.8,2*r[3]))])
  for x in spots:
   blockers.append([Transform3D.IDENTITY,AABB(Vector3(x-.29,.81,.96),Vector3(.58,.56,2.83))])
  prepared=true
 var a=office.eye.global_position
 for obj in blockers:
  if obj[1].intersects_segment(obj[0]*a,obj[0]*point)!=null:return true
 for j in 2:
  var inv=Transform3D(Basis(Vector3.UP,office.doors[j].rotation.y),office.pivots[j]).affine_inverse()
  var door=AABB(Vector3(-.04,0.,0. if j==0 else -1.57),Vector3(.08,2.4,1.70 if j==0 else 1.57))
  if door.intersects_segment(inv*a,inv*point)!=null:return true
 return false
func tick(dt):
 flow+=dt
 timer-=dt
 if timer<=0:
  timer=1.
  sync()
  for mat in paints.values():mat.set_shader_parameter("night",office.dark)
 var eye=office.eye
 focus=-1
 var best=.925
 for i in 3:
  var d=cards[i]
  var run=d[5]=="运行中"
  if run and not external and not bad:
   d[4]=minf(100.,d[4]+dt*(.61+.17*i))
   if d[4]>=100:d[5]="已完成"
  var u=units[i]
  u[4].set_shader_parameter("progress",float(d[4])*.01)
  var delta=eye.position-u[0].position-Vector3(.13,1.15,0)
  var angle=delta.normalized().dot(eye.global_basis.z)
  var near=delta.length()<2.55 and eye.position.z<5.65 and eye.position.x<spots[i]-.04 and eye.position.x>spots[i]-2.35
  if near and angle>best and !screened(u[0].position+Vector3(.13,1.22,0.)):focus=i;best=angle
  var h=u[1]
  var t=flow+2.13*i
  var watch=near and angle>.90
  h.rotation.y=lerpf(h.rotation.y,clampf(-atan2(delta.z,delta.x),-1.42,1.42) if watch else -.035+.06*sin(t),1.-exp(-6.*dt))
  h.rotation.x=.037*sin(t*1.8)
  h.rotation.z=lerpf(h.rotation.z,.07 if watch else -.115+.02*cos(3.*t),1.-exp(-6.*dt))
  h.position.y=(1.249 if i==1 else 1.247)+.003*sin(t*2.4)
  var blink=1.-smoothstep(.0,.112,abs(fmod(t,3.77)-2.5))
  for mat in u[2]:
   mat.set_shader_parameter("blink" if i==1 else "shut",blink)
   mat.set_shader_parameter("light_level",1.-.46*office.dark)
  for k in 2:
   u[3][k].rotation.z=-.08+(.057*sin(t*14.+k*3.) if run and !watch else 0.)
 var key=[office.hud,office.directory.visible,opened,focus,selected,bad,external,size]
 if opened or (office.hud and !office.directory.visible):
  if !opened:key.append_array([eye.global_transform,eye.fov,office.progress[0],office.progress[1]])
  for d in cards:key.append_array([d[0],d[1],d[2],d[3],int(d[4]),d[5]])
 if card_state!=key:
  card_state=key
  queue_redraw()
func box(x,y,w,h,c,r=8):
 var s=StyleBoxFlat.new()
 s.bg_color=c
 s.set_corner_radius_all(r)
 draw_style_box(s,Rect2(x,y,w,h))
func txt(x,y,t,n=16,c=pale,w=-1):
 draw_string(font,Vector2(x,y),str(t),HORIZONTAL_ALIGNMENT_LEFT,w,n,c)
func _draw():
 draws+=1
 if not office or office.directory.visible:return
 var stamp="数据异常 · 已保留快照" if bad else ("本地数据" if external else "演示")
 if !opened:
  if not office.hud:return
  box(22,21,222,40,Color("10212aeb"))
  txt(37,47,"Tab   团队进度    /    "+stamp,15,colors[1] if bad else pale,196)
  var eye=office.eye
  if eye.position.z>7. or eye.position.x<7.4:return
  var occupied=[]
  for i in 3:
   var p=units[i][0].position+Vector3(0,1.69,0)
   if eye.is_position_behind(p) or p.distance_to(eye.position)>7.2:continue
   var q=eye.unproject_position(p)
   var rect=Rect2(q.x-91,q.y-26,182,54)
   if rect.position.x<0 or rect.end.x>1279 or rect.position.y<67 or rect.end.y>620 or screened(p):continue
   if occupied.any(func(old):return old.intersects(rect)):continue
   occupied.append(rect.grow(4.))
   var d=cards[i]
   box(q.x-91,q.y-26,182,54,Color("10222bee"))
   txt(q.x-76,q.y-4,d[0]+" · "+d[1],14,pale,128)
   txt(q.x+38,q.y-4,str(int(d[4]))+"%",14,colors[i])
   txt(q.x-76,q.y+17,d[5],13,dim,65)
   box(q.x-9,q.y+9,83,4,Color("516067"),2)
   box(q.x-9,q.y+9,.83*d[4],4,colors[i],2)
  if focus>=0:
   box(503,597,274,38,Color("13272bef"))
   txt(522,622,"E    查看 "+cards[focus][0]+" 的任务详情",16)
  return
 draw_rect(Rect2(0,0,1280,720),Color("07111b8a"))
 draw_set_transform(Vector2(220,128))
 box(0,0,840,456,Color("10212bfc"),19)
 txt(30,47,"图坦科技    /    智能体工作台",23)
 txt(414,45,stamp+"    ·    3 个工位",15,colors[1])
 txt(749,45,"Esc   ×",17)
 draw_line(Vector2(24,72),Vector2(816,72),Color("34434d"))
 var id=maxi(selected,0)
 for i in 3:
  var y=99+100*i
  var d=cards[i]
  box(24,y,274,92,Color("304651") if id==i else Color("192f3c"))
  draw_circle(Vector2(47,y+30),5,colors[i])
  txt(62,y+36,d[0]+"    "+d[1],17,pale,192)
  txt(62,y+67,d[5],14,colors[i])
  txt(227,y+67,str(int(d[4]))+"%",14)
 var d=cards[id]
 txt(338,123,"0"+str(id+1)+"    /    "+d[1],15,colors[id])
 txt(338,164,d[2],22,pale,470)
 box(338,183,452,6,Color("354b55"),3)
 if d[4]>0:box(338,183,4.52*d[4],6,colors[id],3)
 for k in 4:
  var y=224+32*k
  var completed=d[4]>=(k+1)*25
  var now=int(d[4]/25)==k
  txt(339,y,"完成" if completed else ("当前" if now else "待办"),14,colors[id] if now else dim)
  txt(405,y,d[3].split("|")[k],16,pale if now else dim,389)
 box(338,360,196,48,colors[id])
 txt(384,391,"前往工位  ↵",17,Color("12242a"))
 box(567,360,223,48,Color("304550"))
 txt(615,391,"外部数据只读" if external or bad else {"运行中":"暂停演示","已暂停":"继续演示","待确认":"确认并继续","已完成":"重新演示"}.get(d[5],"继续演示"),16)
 txt(29,434,"1 – 3   切换工位        Enter   前往        Tab   关闭",13,dim)
func cloth(parent,rows,c,axis=0):
 var m=oval(parent,Vector3.ZERO,Vector3.ONE,c)
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in rows.size():
  var a=rows[j]
  for k in 32:
   var t=k*TAU/32.
   var f=cos(t)
   var g=sin(t)
   var b=Vector3(a[0],a[1],a[2])
   var fold=1.+.016*sin(7.*t+j*.73)+.012*sin(4.*t-j*.71)
   var v=Vector3(f*a[3],0,g*a[4]) if axis==0 else Vector3(0,-f*a[3],g*a[4])
   st.add_vertex(b+v*fold)
   if j>0:
    var l=(j-1)*32+k
    var r=(j-1)*32+(k+1)%32
    for x in [l,r,l+32,l+32,r,r+32]:st.add_index(x)
 st.generate_normals()
 m.mesh=st.commit()
 return m
func rod(parent,a,b,r,c):
 var m=oval(parent,(a+b)*.5,Vector3(r,a.distance_to(b)*.5+r*.48,r),c)
 m.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
 return m
func person(node,h,i,eyes,wrists):
 var woman=i==1
 var skin=Color("efb995") if !woman else Color("f1c2a4")
 var top=[Color("31605f"),Color("f1e6d4"),Color("8b4240")][i]
 var trim=top.darkened(.17)
 var denim=[Color("344356"),Color("45414a"),Color("273140")][i]
 var torso=Node3D.new()
 node.add_child(torso)
 torso.scale=Vector3(1.,1.,.89 if woman else 1.)
 cloth(torso,[[0,.518,0,.12,.158],[0,.57,0,.146,.185],[0,.65,0,.143,.185],[.014,.68,0,.146,.18],[.003,.705,0,.132,.172],[.013,.738,0,.137,.176],[.012,.79,0,.122,.158],[.023,.87,0,.12,.163],[.032,.947,0,.129,.179],[.038,1.016,0,.125,.193],[.044,1.061,0,.109,.201],[.045,1.092,0,.081,.194],[.046,1.118,0,.07,.091],[.046,1.12,0,.052,.059]],top)
 cloth(torso,[[.046,1.105,0,.077,.098],[.047,1.116,0,.078,.097],[.052,1.125,0,.066,.077],[.052,1.128,0,.056,.064]],trim)
 if woman:rod(node,Vector3(.046,1.067,0),Vector3(.068,1.225,0),.047,Color("ffceac"))
 if i==2:
  oval(torso,Vector3(-.054,1.036,0),Vector3(.099,.098,.166),trim)
  oval(torso,Vector3(-.091,.973,0),Vector3(.069,.103,.149),top)
 if i==0:
  for j in 4:
   oval(torso,Vector3(.161,1.044-.032*j,0),Vector3(.005,.005,.005),Color("efe3ca"))
 for s in [-1,1]:
  var z=s*.101
  cloth(node,[[-.143,.54,z,.007,.007],[-.114,.55,z,.072,.076],[-.033,.565,z,.108,.096],[.062,.561,z,.106,.093],[.17,.55,z,.093,.094],[.289,.544,z,.081,.087],[.355,.538,z,.078,.079],[.404,.537,z,.069,.072],[.441,.533,z,.035,.048],[.449,.533,z,.002,.002]],denim,1)
  cloth(node,[[.334,.084,z,.058,.059],[.332,.137,z,.063,.063],[.332,.157,z,.069,.067],[.335,.18,z,.059,.061],[.342,.201,z,.065,.065],[.35,.37,z,.075,.073],[.361,.437,z,.066,.071],[.367,.466,z,.077,.076],[.37,.491,z,.074,.078],[.369,.536,z,.077,.076]],denim)
  oval(node,Vector3(.396,.033,z),Vector3(.144,.028,.065),Color("c7c2b6"))
  oval(node,Vector3(.392,.063,z),Vector3(.139,.045,.064),Color("353536"))
  oval(node,Vector3(.342,.098,z),Vector3(.088,.059,.062),Color("343437"))
  for j in 4:rod(node,Vector3(.4+.015*j,.127-.007*j,z-.033),Vector3(.4+.015*j,.127-.007*j,z+.033),.003,Color("b3afaa"))
  var a=.202*s
  cloth(torso,[[.138,.77,a,.035,.041],[.132,.789,a,.064,.059],[.122,.828,a,.065,.06],[.107,.851,a,.062,.055],[.103,.864,a,.069,.06],[.083,.912,a,.07,.061],[.067,.98,a,.077,.065],[.056,1.033,a,.076,.064],[.049,1.069,a,.063,.056],[.046,1.09,.19*s,.04,.045],[.045,1.099,.178*s,.009,.012]],top)
  var b=a*torso.scale.z
  var w=.123*s
  cloth(node,[[.079,.803,b,.007,.008],[.111,.801,b,.052,.054],[.147,.8,b,.059,.057],[.201,.81,b,.057,.054],[.23,.812,b*.97,.051,.05],[.256,.816,b*.94,.056,.054],[.338,.822,lerpf(b,w,.6),.046,.047],[.37,.827,w*1.17,.048,.046],[.445,.837,w*1.12,.039,.039],[.47,.84,w*1.07,.037,.038]],top,1)
  cloth(node,[[.442,.837,w*1.12,.04,.041],[.471,.84,w*1.07,.039,.039],[.474,.84,w*1.07,.029,.032]],trim,1)
  var hand=Node3D.new()
  node.add_child(hand)
  hand.position=Vector3(.465,.842,w*.83)
  wrists.append(hand)
  oval(hand,Vector3(.046,0,0),Vector3(.065,.024,.043),skin)
  rod(hand,Vector3(.026,-.002,-s*.025),Vector3(.083,-.014,-s*.058),.013,skin)
  for j in 4:
   var dz=(j-1.5)*.019*s
   var l=[.146,.155,.146,.13][j]
   rod(hand,Vector3(.074,0,dz),Vector3(l-.018,.001,dz*1.11),.010,skin)
   rod(hand,Vector3(l-.018,.001,dz*1.11),Vector3(l,-.022,dz*1.12),.009,skin)
  if i==2:
   rod(node,Vector3(.126,1.104,s*.059),Vector3(.171,.936,s*.048),.004,Color("e1c5a7"))
 var root=Node3D.new()
 h.add_child(root)
 root.rotation.y=PI*.5
 root.scale=Vector3.ONE*(1.04 if woman else .93)
 if i==2:root.scale.x*=1.09
 var source=(preload("res://People.glb") if woman else preload("res://LinYue.glb")).instantiate()
 for mesh in source.get_children():
  var label=str(mesh.name)
  if label not in ["Face","Hair","Groom","Portrait","Auricle_L","Auricle_R"]:continue
  mesh.owner=null
  source.remove_child(mesh)
  root.add_child(mesh)
  mesh.position=Vector3(0,-1.568,0) if woman else Vector3(0,-1.659,0)
  if i==2 and label=="Groom":
   mesh.scale=Vector3(.94,.89,.92)
   mesh.position.y=-1.659*.89
  for k in mesh.mesh.get_surface_count():
   var src=mesh.mesh.surface_get_material(k)
   var mat=ShaderMaterial.new()
   if woman:
    mat.shader=preload("res://Person.gdshader")
    mat.set_shader_parameter("portrait",preload("res://Host.png"))
    mat.set_shader_parameter("fibers",preload("res://Grain.png"))
    mat.set_shader_parameter("mode",["plain","cotton","skin","leather","metal","portrait","ear","tunic","silk"].find(src.resource_name))
   else:
    mat.shader=preload("res://Portrait.gdshader")
    mat.set_shader_parameter("turn",Basis.IDENTITY)
    mat.set_shader_parameter("detail",0 if label=="Portrait" else (2 if label=="Groom" else 1))
    if label!="Groom":mat.set_shader_parameter("atlas",src.albedo_texture)
   eyes.append(mat)
   mesh.set_surface_override_material(k,mat)
 source.free()
 if i==2:
  var cap=Color("25334a")
  cloth(h,[[0,.061,0,.129,.112],[0,.07,0,.13,.113],[0,.101,0,.124,.111],[-.007,.137,0,.103,.091],[-.012,.165,0,.065,.059],[-.012,.179,0,.003,.003]],cap)
  oval(h,Vector3(.123,.065,0),Vector3(.095,.009,.112),cap)
  oval(h,Vector3(-.012,.179,0),Vector3(.01,.006,.01),cap)
  for s in [-1,1]:
   rod(h,Vector3(-.009,.018,s*.085),Vector3(.109,.016,s*.078),.003,Color("271e1b"))
   for j in 20:
    var t=j*TAU/20
    var v=(j+1)*TAU/20
    rod(h,Vector3(.109,.004+.023*cos(t),s*(.039+.032*sin(t))),Vector3(.109,.004+.023*cos(v),s*(.039+.032*sin(v))),.0024,Color("241f1b"))
  rod(h,Vector3(.112,.013,-.011),Vector3(.112,.013,.011),.003,Color("241f1b"))
