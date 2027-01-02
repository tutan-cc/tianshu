extends Node3D
@onready var eye:Camera3D=$Eye
@onready var site:Node3D=$Site
const SURFACE=preload("res://Surfaces.gdshader")
const GLASS=preload("res://Window.gdshader")
const TEX=preload("res://Fibres.png")
const WORLD=preload("res://Garden.png")
const MODES=["","wood","matte","hide","linen","stone","metal","gloss","emit","water","image","digit","print","tv"]
const VIEWS=[
 [Vector3(-.97,1.593,7.45),Vector3(.03,1.891,.03),49.8],
 [Vector3(-.345,1.464,.312),Vector3(.715,1.263,-2.821),67.],
 [Vector3(-3.843,1.155,-4.994),Vector3(-3.297,1.026,-2.647),65.],
 [Vector3(-.602,1.52,-3.227),Vector3(.595,1.379,-8.056),63.],
 [Vector3(1.672,1.118,-4.839),Vector3(3.076,.854,-7.101),58.],
 [Vector3(3.811,1.033,-7.232),Vector3(3.006,.639,-4.256),65.]]
var spec={}
var walls=[]
var spots=[]
var rooms=[]
var hinges=[]
var opened=[true,true,true]
var degrees=[1.,1.,1.]
var tv_set=[1,1,1]
var baths=[0,0,0]
var low=[false,false,false]
var groups=[]

var autoslide=0.
var shoes=false
var locker=0.
var seated=false
var seatroom=-1
var leave=Vector3.ZERO
var focus={}
var service=""
var atdesk=false
var quiet=false
var timer=0.
var speed=1.88

var testing=false
var path=""
var menu
var band
var notice
var prompt
var dot
var zoom=64.
var first_walk=false
func local(p,j):
 if j==2:return Vector3(-p.x,p.y,p.z+1.65)
 if j==1:return p+Vector3(0,0,4.042)
 return p
func world(p,j):
 if j==2:return Vector3(-p.x,p.y,p.z-1.65)
 if j==1:return p-Vector3(0,0,4.042)
 return p
func spot(key:String,p:Vector3,r:float,desc:String,j=-1):
 spots.append({"key":key,"p":world(p,j),"r":r,"desc":desc,"j":j})
var surfaces=preload("res://pbr/Materials.gd").new()
var reflections=preload("res://pbr/Mirror.gd").new()
func sync_reflections(_dt):
 reflections.update(self)

func paint(obj:MeshInstance3D,j:int,cache:Dictionary):
 obj.lod_bias=1.6 if obj.name=="Furnishings" else 100.
 for i in obj.mesh.get_surface_count():
  var name0=obj.mesh.surface_get_material(i).resource_name
  if not spec.materials.has(name0):
   push_error("Unknown material "+name0)
   continue
  var region=surfaces.zone(str(obj.name),j)
  var slot=name0 if j>=0 else region+"_"+name0
  if not cache.has(slot):
   var mat=ShaderMaterial.new()
   var kind=spec.materials[name0]
   if kind=="glass":
    mat.shader=GLASS
    mat.set_shader_parameter("outside",WORLD)
    mat.set_shader_parameter("rib",name0=="reed")
   else:
    mat.shader=SURFACE
    if kind=="image":
     mat.set_shader_parameter("ink",load("res://"+name0+".png"))
     if name0=="LiRiver":
      mat.set_shader_parameter("channel2",WORLD)
   if name0=="Digits" and j>=0:mat.set_shader_parameter("room_code",j)
   surfaces.emit_surface(mat,region,j,name0,kind)
   if kind!="glass":mat.set_shader_parameter("mode",13 if name0=="LiRiver" else (11 if name0=="Digits" else MODES.find(kind)))
   cache[slot]=mat
  obj.set_surface_override_material(i,cache[slot])
func setup():
 spec=JSON.parse_string(FileAccess.get_file_as_string("res://Design.json"))
 walls=spec.collisions
 for a in spec.zones:spot(a[0],Vector3(a[1][0],a[1][1],a[1][2]),a[2],a[3])
 var cache={}
 var source=[]
 site.get_node("HandCup").hide()
 for child in site.get_children():
  if child is MeshInstance3D:
   if child.name in ["Suite","Water","Leaf","Television","Furnishings"]:source.append(child)
   else:paint(child,-1,cache)
 print("Store groups ",site.get_child_count()," suite parts ",source.size())
 for j in range(3):
  var rm=Node3D.new()
  rm.name="PrivateRoom"+str(j+1)
  add_child(rm)
  rm.position=world(Vector3.ZERO,j)
  if j==2:rm.scale.x=-1.
  rooms.append(rm)
  var paints={}
  for child in source:
   var obj=child if j==0 else child.duplicate()
   if j==0:child.reparent(rm,false)
   else:
    rm.add_child(obj)
    obj.name=child.name
   paint(obj,j,paints)
   if child.name=="Leaf":hinges.append(obj)
  groups.append(paints)
  fittings.append(rm.get_node("Furnishings"))
  paints["LiRiver"].set_shader_parameter("program",tv_set[j])
  spot("door",Vector3(1.06,1.175,-4.936),.643,"包间门",j)
  spot("tv",Vector3(3.255,1.46,-4.221),.869,"电视换台",j)
  spot("tv",Vector3(3.17,.691,-4.417),.21,"电视遥控器",j)
  spot(LIGHT_CONTROL,Vector3(1.168,1.19,-5.736),.272,"调节灯光",j)
  spot("bell",Vector3(3.284,.847,-6.794),.136,"按铃服务",j)
  spot("tea",Vector3(3.002,.825,-7.04),.217,"喝茶",j)
  for x in [2.216,3.811]:
   spot("sit",Vector3(x,.794,-7.088),.58,"躺椅入座",j)
   spot("soak",Vector3(x,.269,-6.339),.417,"准备足浴",j)
  for x in [1.68,4.396]:spot(LIGHT_CONTROL,Vector3(x,1.685,-7.722),.282,"调节灯光",j)
 spot("desk",WELCOME+Vector3(0.,1.438,0.),.32,"与前台交谈")
 spots[2].desc="坐下换鞋"
 people_setup()
 for j in range(16):
  var i=j%4
  var cabinet=Vector3(-1.405,0,-2.072)+(Vector3(-1.638,2.143-floor(j/4.)*.452,-.53-i*.508)-Vector3(-1.676,0,-2.317)).rotated(Vector3.UP,-.645)
  spot("locker",cabinet,.232,"鞋柜  %02d"%(j+1),j+3)
 update_objects(1.)
func preset(i):
 reset_feet()
 on_bench=false
 shoe_lift=0.
 seated=i==5
 seatroom=0 if seated else -1
 atdesk=false
 eye.position=VIEWS[i][0]
 eye.look_at(VIEWS[i][1])
 eye.fov=VIEWS[i][2]
 zoom=eye.fov
 first_walk=not seated
 if i in [3,4,5]:
  opened[0]=true
  degrees[0]=1.
 if i==5:
  leave=world(Vector3(3.52,1.56,-5.331),0)
  look_down(0,3.811)
 else:pose_update()
 if i==1:autoslide=1.
 if i==0:autoslide=0.
 if menu:menu.hide()
 sitting_dir=eye.rotation.y
 sip=0.
 update_objects(0.)
func close_front(p):return abs(p.z)<1.64 and abs(p.x+.213)<1.97
var fittings=[]
var close_detail=[true,true,true]
var previous_slide=-1.
var previous_angle=[-1.,-1.,-1.]
var retain=[0.,0.,0.]
func visible_through_door(j,p,planes):
 if "--full-rooms" in OS.get_cmdline_user_args():return true
 # Walls, ceiling, door frame, leaf, water and TV are never culled with the furniture.
 if p.x>.78 and p.z< -3.88 and p.z> -8.12:return true
 if degrees[j]<=.00001 and !opened[j]:return false
 if p.x>1.27:return false
 # Project a conservative XZ box onto the opening. Reject only if fully behind plaster.
 if p.x<.78:
  var t=(1.05-p.x)/(1.59-p.x)
  if p.z> -4.24 and lerpf(p.z,-8.02,t)> -4.27:return false
  if p.z< -5.61 and lerpf(p.z,-4.06,t)< -5.60:return false
 var middle=world(Vector3(1.05,1.19,-4.925),j)
 for plane in planes:
  var n=plane.normal.abs()
  if plane.distance_to(middle)>n.x*.13+n.y*1.31+n.z*.683:return false
 return true
func update_objects(dt):
 var p=eye.position
 autoslide=move_toward(autoslide,float(close_front(p)),dt*1.75)
 if previous_slide!=autoslide:
  site.get_node("EntryL").position.x=-.71-autoslide*.925
  site.get_node("EntryR").position.x=.284+autoslide*.925
  previous_slide=autoslide
 var planes=eye.get_frustum()
 for j in range(3):
  var v=local(p,j)
  var next=move_toward(degrees[j],float(opened[j]),dt*1.38)
  if next!=previous_angle[j]:
   var a=-smoothstep(0.,1.,next)*PI*.492
   if not leaf_hit(v,a,.238):
    degrees[j]=next
    hinges[j].rotation.y=a
    previous_angle[j]=next
  var show_now=visible_through_door(j,v,planes)
  retain[j]=.14 if show_now else maxf(0.,retain[j]-dt)
  # Never cull the player's own seat, even on a camera jump during the input frame.
  var needed=(seated and j==seatroom) or show_now or retain[j]>0.
  if fittings[j].visible!=needed:fittings[j].visible=needed
  if needed:
   var portal=Vector3(1.05,1.19,-4.925).distance_to(v)
   var detail=v.x>.81 or portal<(.98 if close_detail[j] else .74)
   if detail!=close_detail[j]:
    close_detail[j]=detail
   var bias=1.6 if detail else lerpf(.23,.072,smoothstep(1.12,2.04,portal))
   if absf(fittings[j].lod_bias-bias)>.004:fittings[j].lod_bias=bias
func leaf_hit(p,a,r):
 var d=(p-Vector3(1.051,0,-4.395)).rotated(Vector3.UP,-a)
 return abs(d.x)<r and d.z<r-.02 and d.z> -1.055-r
func rect(v,x0,z0,x1,z1,r):
 var dx=maxf(0.,maxf(x0-v.x,v.x-x1))
 var dz=maxf(0.,maxf(z0-v.z,v.z-z1))
 return dx*dx+dz*dz<r*r
func valid(p):
 const R=.194
 if Vector2(p.x-WELCOME.x,p.z-WELCOME.z).length()<.425:return false
 if abs(p.x)>4.762 or p.z< -11.795 or p.z>7.82:return false
 if abs(p.z-.122)<.244 and abs(p.x+.213)+R>autoslide*.925:return false
 for b in walls:
  if rect(p,b[0],b[1],b[2],b[3],R):return false
 for j in range(3):
  var v=local(p,j)
  if v.x<.737 or v.z> -3.783 or v.z< -8.239:continue
  if rect(v,.992,-4.399,1.146,-4.005,R) or rect(v,.992,-8.04,1.146,-5.466,R):return false
  if rect(v,1.01,-4.116,5.1,-3.995,R) or rect(v,1.01,-8.039,5.11,-7.907,R):return false
  if leaf_hit(v,hinges[j].rotation.y,.226):return false
  if rect(v,2.154,-4.574,4.366,-4.078,R) or rect(v,1.672,-7.868,4.338,-6.624,R):return false
  for x in [2.216,3.811]:
   if Vector2(v.x-x,v.z+6.339).length()<.45 or Vector2(v.x-x-(0. if x<3. else .276),v.z+5.866).length()<.35:return false
 return true
var studio=preload("res://StudioPlayer.gd").new()
var quality_tier=0
func adjust_quality():
 var win=get_window()
 var scale=minf(win.size.x/1280.,win.size.y/720.)
 var target=[720.,900.,1080.][quality_tier]
 var factor=clampf(target/(720.*maxf(scale,1.)),.4,1.)
 win.scaling_3d_scale=factor
func _ready():
 get_window().size_changed.connect(adjust_quality)
 adjust_quality()
 studio.start(self,3)
 testing="--check" in OS.get_cmdline_user_args()
 setup()
 reflections.start(self,surfaces.floor_material)
 if "--eco" in OS.get_cmdline_user_args():reflections.set_quality(0)
 if "--fine" in OS.get_cmdline_user_args():reflections.set_quality(2)
 build_ui()
 preset(0)
 if testing:
  path=screenshot_folder()
  if OS.get_environment("SPA_CHECK_DIR")!="":path=OS.get_environment("SPA_CHECK_DIR").replace("\\","/")
  await verify()
 else:
  if "--spa" in OS.get_cmdline_user_args():preset(5)
  if "--reception" in OS.get_cmdline_user_args():reception_view()
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  refresh()
  sync_reflections(0.)
func capture(file):
 # Tests do not run _process. Synchronize camera-dependent visibility before drawing.
 update_objects(0.)
 sync_reflections(0.)
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png(path+"/"+file+".png")
func verify():
 for i in 6:
  preset(i)
  if i<5:expect(valid(eye.position),"standing preset "+str(i+1))
  else:expect(valid(leave),"clear place to stand up")
  await capture("View"+str(i+1))
 preset(0)
 eye.position=Vector3(-.18,1.475,2.014)
 eye.look_at(Vector3(-.05,1.26,.014))
 await capture("Porch")
 await flowtest()
 await check_people()
 print("Wave samples ",tub.count," avg microseconds ",float(tub.cost)/maxi(tub.count,1))
 expect(surfaces.maps.size()==37,"30 PBR maps and seven probes")
 expect(reflections.ready and reflections.proxies.size()>30,"floor reflection proxies")
 if failed_checks==0:print("SONGJIAN COMPLETE")
 get_tree().quit(0 if failed_checks==0 else 1)


var selected=-1
var shoe_anim=[]
var sip=0.
var elapsed=[0.,0.,0.]
var bell=[0.,0.,0.]
var sitting_dir=0.

var overlay
var lock_btn=[]

func textpanel(parent,x,y,w,h,sz,txt,padded=true,solid=true):
 var node=Label.new()
 node.position=Vector2(x,y)
 node.size=Vector2(w,h)
 node.text=txt
 node.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 node.add_theme_font_size_override("font_size",sz)
 node.add_theme_color_override("font_color",Color("f7f0db"))
 node.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var bg=StyleBoxFlat.new()
 if solid:
  bg.bg_color=Color(.052,.092,.075,.865)
  bg.set_corner_radius_all(7)
  bg.set_border_width_all(1)
  bg.border_color=Color(.81,.73,.51,.24)
  node.add_theme_stylebox_override("normal",bg)
 if padded:node.add_theme_constant_override("line_spacing",7)
 parent.add_child(node)
 return node
func build_ui():
 overlay=CanvasLayer.new()
 add_child(overlay)
 band=textpanel(overlay,24,650,568,44,15,"")
 notice=textpanel(overlay,364,30,552,46,18,"")
 prompt=textpanel(overlay,490,537,300,43,17,"")
 dot=textpanel(overlay,628,348,24,24,20,"•",false,false)
 dot.add_theme_color_override("font_shadow_color",Color(.08,.05,.02,.66))
 menu=Panel.new()
 menu.position=Vector2(22,160)
 menu.size=Vector2(522,376)
 var bg=StyleBoxFlat.new()
 bg.bg_color=Color(.055,.111,.088,.979)
 bg.set_corner_radius_all(14)
 bg.set_border_width_all(1)
 bg.border_color=Color("ac9263")
 menu.add_theme_stylebox_override("panel",bg)
 overlay.add_child(menu)
 textpanel(menu,0,23,522,52,28,"松 间 足 道",true,false).add_theme_color_override("font_color",Color("e4bf84"))
 textpanel(menu,0,75,522,30,17,"您好，欢迎光临。今天想试试哪一种足浴？",true,false)
 for i in 2:
  var button=Button.new()
  button.position=Vector2(42,127+i*86)
  button.size=Vector2(438,68)
  button.text=["1     温水舒缓      ·      原木足浴","2     草本舒缓      ·      艾草足浴"][i]
  button.add_theme_font_size_override("font_size",20)
  for t in ["hover","normal","pressed","focus"]:
   var style=StyleBoxFlat.new()
   style.bg_color=Color("795b36") if t!="normal" else Color("2d4338")
   style.set_corner_radius_all(6)
   button.add_theme_stylebox_override(t,style)
  button.focus_mode=Control.FOCUS_NONE
  button.pressed.connect(choose.bind(i+1))
  menu.add_child(button)
 textpanel(menu,0,308,522,43,16,"点击或按数字选择      ·      Esc 返回",true,false)
 for i in 16:
  shoe_anim.append(0.)
  lock_btn.append(site.get_node("Locker"+str(i+1)))
 menu.hide()
 overlay.visible=not testing
func tell(s,t=3.):
 timer=t
 notice.text=s
 notice.show()
func inroom(p):
 for j in 3:
  var q=local(p,j)
  if q.x>1.02 and q.z< -4.04 and q.z> -8.02:return j
 return -1
func choose(i):
 service="温水" if i==1 else "艾草"
 atdesk=false
 nod=1.
 menu.hide()
 if not testing and pointer_active:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 tell("已选"+service+"足浴   ·   沿走廊右手第一间，01 室",4)
# Timeline goes both ways so ending a bath mid-step never snaps the feet.
var tub=preload("res://Tub.gd").new()
var dip_time := 0.0
var leaving_bath := false
const FOOT_DURATION := 1.18
const FOOT_DELAY := .54

func reset_feet():
 tub.clear()
 dip_time=0.
 leaving_bath=false
 for mat in soak_materials:mat.set_shader_parameter("dip",Vector2.ZERO)
 for mat in water_mats:mat.set_shader_parameter("immersion",Vector2.ZERO)

func animate_feet(dt):
 if not seated or seatroom<0:return
 var goal := FOOT_DURATION+FOOT_DELAY if baths[seatroom]>0 and not leaving_bath else 0.
 if dip_time==goal and not leaving_bath:return
 dip_time=move_toward(dip_time,goal,dt)
 var phase=Vector2(clampf(dip_time/FOOT_DURATION,0.,1.),clampf((dip_time-FOOT_DELAY)/FOOT_DURATION,0.,1.))
 for mat in soak_materials:mat.set_shader_parameter("dip",phase)
 water_mats[seatroom].set_shader_parameter("immersion",Vector2(smoothstep(.69,.83,phase.x),smoothstep(.69,.83,phase.y)))
 if leaving_bath and dip_time<=0.:
  baths[seatroom]=0
  finish_exit()

func exit_seat():
 if seatroom>=0 and dip_time>0.:
  leaving_bath=true
  tell("收脚中…",.9)
  return
 finish_exit()

func finish_exit():
 reset_feet()
 if valid(leave):eye.position=leave
 elif seatroom>=0:eye.position=world(Vector3(2.72,1.56,-5.256),seatroom)
 else:eye.position=Vector3(-3.181,1.56,-4.435)
 eye.position.y=1.561
 seated=false
 on_bench=false
 shoe_lift=0.
 seatroom=-1
 pose_update()
 eye.rotation.x=-.13
 zoom=64
 first_walk=false
 tell("已起身",1.)
func seat(s):
 var j=s.j
 leave=eye.position
 seatroom=j
 on_bench=false
 seated=true
 first_walk=false
 if s.key=="sit":
  var a=local(s.p,j)
  look_down(j,a.x)
  if service!="" and baths[j]==0:start_bath(j,2 if service=="艾草" else 1)
  tell("已入座   ·   B 切换足浴    鼠标抬头看电视    空格起身",2.25)
 else:
  eye.position=Vector3(s.p.x,1.118,s.p.z)
  var heading=-PI*.5 if s.key=="sofa" else PI*.5
  eye.rotation=Vector3(-.55,heading-PI,0.)
  sitting_dir=eye.rotation.y
  zoom=68.
  eye.fov=zoom
  place_guest(heading)
  eye.position+=guest.basis.z*.207
  tell("已入座   ·   F 喝茶    空格起身",1.85)
func light_toggle(j):
 if j<0:return
 low[j]=not low[j]
 pose_update()
 for key in groups[j]:
  groups[j][key].set_shader_parameter("level",(.466 if key!="LiRiver" else .77) if low[j] else 1.)
 tell("已调至夜间灯光" if low[j] else "已恢复暖光")
func next_tv(j):
 tv_set[j]=(tv_set[j]+1)%4
 groups[j]["LiRiver"].set_shader_parameter("program",tv_set[j])
 tell(["电视已关闭","频道 01    /    江岸山水","频道 02    /    城市傍晚","频道 03    /    呼吸节奏"][tv_set[j]],1.8)
func start_bath(j,v):
 if leaving_bath:return
 baths[j]=v
 elapsed[j]=0.
 pose_update()
 tell(["足浴已结束","温水足浴    ·    开始计时","艾草足浴    ·    开始计时"][v])
func accessories(dt):
 site.get_node("GuestSlides").visible=not shoes
 var ceramic=site.get_node("HandCup")
 sip=maxf(0.,sip-dt)
 ceramic.visible=sip>0.
 if sip>0.:
  var strength=smoothstep(0.,.70,min(sip,2.2-sip))
  var loc=Vector3(.18-.144*strength,-.36+.257*strength,-.365+.172*strength)
  ceramic.global_transform=eye.global_transform*Transform3D(Basis(Vector3.RIGHT,.33*strength),loc)
func drink():
 sip=2.2
 tell("茶已斟好   ·   慢慢享用",2.2)
const LIGHT_CONTROL="lights"
func acknowledge(s):
 if seated or atdesk:return
 if s.has("p"):
  studio.touch_at(s.p)
 else:studio.touch()
func act(s):
 if leaving_bath:return
 if not s:return
 var j=s.j

 match s.key:
  "desk":
   atdesk=true
   nod=1.
   menu.position.x=22. if eye.unproject_position(WELCOME+Vector3(0,1.536,0)).x>=637. else 736.
   menu.show()
   if not testing:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  "shoe":
   if on_bench:switch_footwear()
   elif not seated:
    acknowledge(s)
    bench_seat(eye.position)
  "locker":
   acknowledge(s)
   var i=j-3
   selected=-1 if selected==i else i
   if selected>=0:
    shoes=true
    if not seated:bench_seat(eye.position)
    pose_update()
   tell(("已打开 %02d 号鞋柜，换上拖鞋"%(i+1)) if selected>=0 else "鞋柜已关好")
  "door":
   var pp=local(eye.position,j)
   if pp.x>.833 and pp.x<2.351 and pp.z< -4.219 and pp.z> -5.603:
    tell("请先让开门扇的位置")
   else:
    acknowledge(s)
    opened[j]=not opened[j]
    tell("%02d 室    ·    "%(j+1)+("开门" if opened[j] else "关门"),1.45)
  "sit","seat","sofa":
   if not seated:seat(s)
   else:exit_seat()
  "tea":drink()
  LIGHT_CONTROL:
   if j>=0 and j<3:
    light_toggle(j)
    acknowledge(s)
  "soak":
   var newval=(baths[j]+1)%3
   if baths[j]==0 and service=="艾草":newval=2
   start_bath(j,newval)
  "bell":
   bell[j]=3.25
   tell("已呼叫前台    ·    %02d 室"%(j+1),3.)
  "tv":next_tv(j)
func find_action():
 var best={}
 var high=9999.
 var player=eye.position
 var f=-eye.global_basis.z
 var room=inroom(player)
 if sip>.0:return {}
 if on_bench:return spots[2]
 for s in spots:
  var j=s.j
  var pt=s.p
  if s.key=="door":
   if room>=0 and room!=j:continue
   if degrees[j]>.28:
    var mid=world(hinges[j].position+hinges[j].basis*Vector3(0.,1.16,-.573),j)
    if (mid-player).normalized().dot(f)>(pt-player).normalized().dot(f):pt=mid
  elif j<3 and j!=room:continue
  if j>2 and (room>=0 or player.z< -2.235):continue
  if seated and s.key in ["seat","sit","sofa"]:continue
  if player.z>.46:continue
  if s.key in ["tea","sofa","seat"] and j<0 and player.x> -1.62:continue
  if s.key in ["shoe","locker"] and (player.x< -3.10 or player.z< -2.277):continue
  if s.key=="desk" and (player.z< -3.33 or player.x<-.585):continue
  var diff=pt-player
  var d=diff.length()
  if d> (4.4 if s.key in ["tv","desk"] else (3.27 if s.key in ["sit","soak","tea","lights","door","bell"] else 2.68)):continue
  var along=diff.dot(f)
  if along<0.:continue
  var off=(diff-f*along).length()
  if off>s.r+.061 or along<d*.614:continue
  var score=off/maxf(s.r,.111)+d*.057
  if s.key in ["locker","bell"]:score-=.141
  if score<high:
   high=score
   best=s
 return best
func refresh():
 var free=not testing and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED
 dot.visible=not (quiet or atdesk or free)
 focus=find_action()
 if on_bench:
  band.size.x=558
  band.text="换鞋区   /   "+("店内拖鞋" if shoes else "日常便鞋")+"      E / 点击 换鞋      鼠标 环视      空格 起身      H 隐藏"
 elif seated and seatroom>=0:
  var m=baths[seatroom]
  var st=int(elapsed[seatroom])
  var desc="未开始" if m==0 else (("艾草" if m==2 else "温水")+"   %02d:%02d"%[floor(st/60.),st%60])
  if leaving_bath or (m==0 and dip_time>0.):desc="收脚中"
  elif m>0 and dip_time<FOOT_DURATION+FOOT_DELAY:desc="双脚入水中"
  band.size.x=793
  band.text="  %02d 室   /   "%(seatroom+1)+desc+"      B 足浴      T 换台      L 灯光      C 呼叫      F 喝茶      空格 起身      H 隐藏"
 elif seated:
  band.size.x=441
  band.text="茶歇    /    F 喝茶      鼠标 环视      空格 起身      H 隐藏"
 else:
  band.size.x=831
  band.text="   WASD 行走     鼠标 环视     E / 左键 互动     1–5 场景    6 足浴    7 换鞋    8 接待     H 隐藏     F11 全屏     Esc 释放   "
 if free and not atdesk:
  band.text="单击画面开始操作     /     Esc 释放鼠标     /     F5 地面反射"
  band.size.x=550
 band.visible=(not quiet or free) and not atdesk
 prompt.visible=not (quiet or atdesk or free or on_bench or (seated and focus.get("key","")=="soak")) and not focus.is_empty()
 if prompt.visible:
  var lbl=focus.desc
  if focus.key=="door":lbl=("%02d 室   "%(focus.j+1))+("关门" if opened[focus.j] else "开门")
  if focus.key=="locker" and selected==focus.j-3:lbl="关闭鞋柜"
  if focus.key=="shoe" and on_bench:lbl="换回便鞋" if shoes else "换上拖鞋"
  if focus.key=="soak" and seated:lbl="开始足浴"
  if focus.key=="soak" and baths[focus.j]>0:lbl="切换足浴 / 结束"
  prompt.text="E   /   "+lbl
 notice.visible=timer>0. and not atdesk and not quiet
func _input(e):
 if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F8:
  quality_tier=(quality_tier+1)%3
  adjust_quality()
  get_window().title=ProjectSettings.get_setting("application/config/name")+"   /   "+str([720,900,1080][quality_tier])+"p"
  return
 if testing:return
 if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F5:
  reflections.set_quality((reflections.quality+1)%3)
  tell(["地面反射 · 节能（关闭）","地面反射 · 标准","地面反射 · 精细"][reflections.quality],1.55)
  return
 if atdesk:
  if e is InputEventKey and e.pressed and not e.echo:
   if e.keycode==KEY_ESCAPE:
    atdesk=false
    menu.hide()
    if pointer_active:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
   elif e.keycode in [KEY_1,KEY_2]:choose(e.keycode-KEY_1+1)
  return
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  eye.rotation.y-=e.relative.x*.00198
  if seated:eye.rotation.y=sitting_dir+clampf(wrapf(eye.rotation.y-sitting_dir,-PI,PI),-1.421,1.421)
  eye.rotation.x=clampf(eye.rotation.x-e.relative.y*.00198,-1.426,1.255)
 if e is InputEventMouseButton and e.pressed:
  if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
   if e.button_index==MOUSE_BUTTON_LEFT:capture_pointer()
  elif e.button_index==MOUSE_BUTTON_LEFT:act(find_action())
  elif e.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=maxf(32,zoom-4)
  elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=minf(81,zoom+4)
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode>=KEY_1 and e.keycode<=KEY_6:
   preset(e.keycode-KEY_1)
   timer=0.
   sitting_dir=eye.rotation.y
  if e.keycode==KEY_8:
   reception_view()
  if e.keycode==KEY_7:
   bench_seat(Vector3(-.617,1.56,-.594))
  if e.keycode==KEY_F11:
   DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED else DisplayServer.WINDOW_MODE_WINDOWED)
  if e.keycode==KEY_ESCAPE:release_pointer()
  if e.keycode==KEY_H:quiet=not quiet
  if e.keycode==KEY_E:act(find_action())
  if e.keycode==KEY_SPACE and seated:exit_seat()
  if seated and not on_bench and e.keycode==KEY_F:drink()
  var j=inroom(eye.position)
  if j>=0:
   if e.keycode==KEY_L:act({"key":LIGHT_CONTROL,"j":j})
   if e.keycode==KEY_T:next_tv(j)
   if e.keycode==KEY_B:act({"key":"soak","j":j})
   if e.keycode==KEY_C:act({"key":"bell","j":j})
func step_walk(dir,dt):
 var v=dir*minf(.056,dt)*speed
 if dir.length()>.01:
  if valid(eye.position+Vector3(v.x,0,0)):eye.position.x+=v.x
  if valid(eye.position+Vector3(0,0,v.z)):eye.position.z+=v.z
  first_walk=false
 if not first_walk:eye.position.y=lerpf(eye.position.y,1.558,minf(1.,dt*3.72))
func _process(dt):
 if testing:return
 timer-=dt
 attend(dt)
 guest_motion(dt)
 accessories(dt)
 update_objects(dt)
 eye.fov=lerpf(eye.fov,zoom,minf(1.,dt*11.))
 for i in 16:
  if shoe_anim[i]==float(selected==i):continue
  shoe_anim[i]=move_toward(shoe_anim[i],float(selected==i),dt*1.94)
  lock_btn[i].rotation.y=-1.483*smoothstep(0.,1.,shoe_anim[i])
 for i in 3:
  if baths[i]>0:elapsed[i]+=dt
  if bell[i]>0:
   bell[i]-=dt
   if bell[i]<=0.:tell("前台已收到 %02d 室的呼叫"%(i+1),2.8)
 if not seated and not atdesk and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  var dir=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))).normalized().rotated(Vector3.UP,eye.rotation.y)
  step_walk(dir,dt)
 sync_reflections(dt)
 refresh()

var failed_checks=0
func expect(ok,msg):
 if not ok:
  failed_checks+=1
  push_error("CHECK FAILED "+msg)
func route(points):
 for i in range(points.size()-1):
  var start=Vector3(points[i][0],1.558,points[i][1])
  var end=Vector3(points[i+1][0],1.558,points[i+1][1])
  eye.position=start
  var count=int(ceil(start.distance_to(end)*32.))
  for k in count:
   update_objects(1./60.)
   step_walk((end-start).normalized(),start.distance_to(end)/(speed*count))
  expect(eye.position.distance_to(end)<.013,"path "+str(start)+" to "+str(end)+" stopped "+str(eye.position))
func aim_action(key,p):
 eye.look_at(p)
 refresh()
 if focus.get("key","")!=key:expect(false,key+" at "+str(eye.position)+" got "+str(focus))
 else:act(focus)
func flowtest():
 preset(0)
 for i in 244:
  update_objects(1./60.)
  var ahead=-eye.basis.z
  ahead.y=0
  step_walk(ahead.normalized(),1./60.)
 expect(eye.position.z<-.035,"walk forward through automatic doors")
 preset(0)
 overlay.show()
 refresh()
 await capture("Play")
 route([[0,7.34],[0,.02],[0,-.723]])
 aim_action("shoe",spots[2].p)
 expect(seated and on_bench,"sitting on shoe bench")
 refresh()
 await capture("Bench")
 act(find_action())
 guest_motion(.48)
 expect(shoes and guest.get_node("Sliders").visible,"slippers")
 refresh()
 await capture("Slippers")
 exit_seat()
 aim_action("locker",spots[spots.size()-6].p)
 expect(selected>=0 and on_bench,"locker")
 exit_seat()
 route([[0,-.724],[1.226,-.633]])
 aim_action("desk",WELCOME+Vector3(0.,1.47,0.))
 attend(.3)
 expect(atdesk,"service menu")
 refresh()
 await capture("Order")
 choose(2)
 route([[1.226,-.633],[0,-.748],[0,-4.677],[-2.986,-4.677]])
 aim_action("sofa",Vector3(-2.45,.667,-3.196))
 expect(seated and guest.visible,"tea seat")
 eye.rotation.x=-.96
 refresh()
 await capture("TeaSeat")
 eye.rotation.x=-.33
 drink()
 accessories(.53)
 refresh()
 await capture("Drink")
 accessories(3.)
 exit_seat()
 route([[-2.986,-4.677],[0,-4.677],[0,-4.98]])
 aim_action("door",Vector3(1.06,1.175,-4.936))
 update_objects(1.)
 expect(not valid(Vector3(1.032,1.6,-4.91)),"door shut")
 aim_action("door",Vector3(1.06,1.175,-4.936))
 update_objects(1.)
 route([[0,-4.98],[2.763,-4.98],[2.782,-5.557]])
 aim_action("sit",Vector3(3.811,.794,-7.088))
 expect(seatroom==0 and baths[0]==2,"room seat and mugwort")
 refresh()
 animate_feet(2.)
 await capture("Sit")
 aim_action("tv",Vector3(3.255,1.46,-4.221))
 expect(tv_set[0]==2,"television")
 light_toggle(0)
 act({"key":"bell","j":0})
 expect(low[0] and bell[0]>0,"lights and bell")
 update_objects(.04)
 refresh()
 await capture("Service")
 exit_seat()
 animate_feet(2.)
 route([[2.782,-5.557],[2.781,-4.971],[0,-4.971],[0,-6.624],[-3.194,-6.624],[0,-6.624],[0,-8.99],[3.44,-8.99],[0,-8.99],[0,-11.342],[0,6.5]])
 print("Walk, entry, tea, locker, front desk, 3 rooms, doors, seat, service, lighting, media and exit checked")


# Both guests and the attendant use real meshes, fixed in the room as the camera pans.
const PERSON=preload("res://Person.gdshader")
const PORTRAIT=preload("res://Host.png")
const BASIN=preload("res://Basin.gdshader")
const FORMS=preload("res://People.glb")
const FABRICS=["plain","cotton","skin","leather","metal","portrait","ear","tunic","silk"]
const WELCOME=Vector3(3.049,0.,-2.361)
const BENCH_YAW=PI/2.-.645
var guest=Node3D.new()
var host=Node3D.new()
var neck=Node3D.new()
var host_mats={}
var guest_mats={}
var on_bench=false
var shoe_lift=0.
var nod=0.
var age=0.
var next_blink=3.84
var water_mats=[]
var gaze=0.
var soak_materials=[]
func people_setup():
 add_child(guest)
 guest.name="Guest"
 add_child(host)
 host.name="Reception"
 host.position=WELCOME
 host.rotation.y=-.537
 host.add_child(neck)
 neck.position=Vector3(0,1.461,.016)
 var models=FORMS.instantiate()
 for ob in models.get_children():
  var staff=ob.name in [&"Face",&"Hair",&"Uniform",&"HostShadow"]
  var parent=host if staff else guest
  var mats=host_mats if staff else guest_mats
  ob.owner=null
  models.remove_child(ob)
  if ob.name in [&"Hair",&"Face"]:
   neck.add_child(ob)
   ob.position=-neck.position
  else:parent.add_child(ob)
  for k in ob.mesh.get_surface_count():
   var item=ob.mesh.surface_get_material(k).resource_name
   if not mats.has(item):
    var mat=ShaderMaterial.new()
    if item=="shadow":
     var pen=Shader.new()
     pen.code="shader_type spatial; render_mode unshaded,cull_disabled,depth_draw_never; void fragment(){ALBEDO=vec3(.063,.041,.024);ALPHA=.65*(1.-smoothstep(.35,1.,UV.x));}"
     mat.shader=pen
    else:
     assert(FABRICS.has(item),"Missing fabric")
     mat.shader=PERSON
     mat.set_shader_parameter("portrait",PORTRAIT)
     mat.set_shader_parameter("fibers",TEX)
     mat.set_shader_parameter("mode",FABRICS.find(item))
     if item in ["cotton","leather","metal","tunic"]:
      surfaces.set_maps(mat,{"cotton":"linen","leather":"hide","metal":"alloy","tunic":"linen"}[item])
     if item in ["leather","metal","skin"]:surfaces.set_probe(mat,"desk" if staff else "locker",-1)
    mats[item]=mat
   if ob.name=="Soak":
    var moving=mats[item].duplicate()
    if item=="shadow":
     moving.shader=Shader.new()
     moving.shader.code="shader_type spatial; uniform vec2 dip; varying float amount; void vertex(){amount=smoothstep(.92,1.,VERTEX.x<0.?dip.x:dip.y);} void fragment(){ALBEDO=vec3(.06,.04,.02);ALPHA=.52*amount*(1.-smoothstep(.35,1.,UV.x));}"
    else:moving.set_shader_parameter("moving_legs",true)
    soak_materials.append(moving)
    ob.set_surface_override_material(k,moving)
   else:ob.set_surface_override_material(k,mats[item])
 models.free()
 guest.hide()
 for j in 3:
  var water=ShaderMaterial.new()
  water.shader=BASIN
  surfaces.set_probe(water,"tub",j)
  water.set_shader_parameter("immersion",Vector2.ZERO)
  rooms[j].get_node("Water").set_surface_override_material(0,water)
  water_mats.append(water)
func attend(dt):
 age+=dt
 var to_player=eye.position-WELCOME
 var aim=wrapf(atan2(to_player.x,to_player.z)+.537,-PI,PI)
 var watch=(1.-smoothstep(1.27,1.75,absf(aim)))*(1.-smoothstep(4.6,5.85,to_player.length()))
 var goal=lerpf(-.084,clampf(aim,-1.16,1.16),watch)
 gaze=lerpf(gaze,goal,1.-exp(-4.9*dt))
 host.rotation.y=-.537+.42*gaze
 neck.rotation.y=.58*gaze+.013*sin(age*1.09)
 neck.rotation.x=.025+.012*sin(age*1.62)+.135*sin(PI*nod)
 neck.rotation.z=.009*sin(age*.7)
 nod=maxf(0.,nod-dt*1.12)
 neck.position.y=1.461+.0013*sin(age*1.62)
 if age>next_blink+.152:next_blink=age+3.09+1.34*cos(age*.37)
 host_mats["portrait"].set_shader_parameter("blink",1.-smoothstep(.006,.109,abs(age-next_blink)))
func pose_update():
 guest.visible=seated
 var bathing=seated and seatroom>=0
 guest.get_node("Soak").visible=bathing
 guest.get_node("Seated").visible=not bathing
 guest.get_node("Sliders").visible=not bathing and shoes
 guest.get_node("LaceUps").visible=not bathing and not shoes
 guest.get_node("Contact").visible=not bathing
 guest.get_node("Seated").scale.y=1.084 if on_bench else .961
 site.get_node("GuestSlides").visible=not shoes
 var illumination=.5 if bathing and low[seatroom] else 1.
 for moving in soak_materials:
  moving.set_shader_parameter("light_level",illumination)
  if bathing and moving.shader==PERSON and moving.get_shader_parameter("mode")==2:
   surfaces.set_probe(moving,"tub",seatroom)
 for k in guest_mats:
  if k!="shadow":guest_mats[k].set_shader_parameter("light_level",illumination)
 for j in 3:
  var here=bathing and j==seatroom
  var water=water_mats[j]
  for side in [-1.,1.]:
   var anchor=guest.get_node("Soak").to_global(Vector3(side*.094,0.,.752))
   water.set_shader_parameter("left_ankle" if side<0 else "right_ankle",anchor if here else Vector3(0.,-1.,100.))
  water.set_shader_parameter("activity",float(baths[j]>0))
  water.set_shader_parameter("serving",float(baths[j]==2))
  water.set_shader_parameter("light_level",.466 if low[j] else 1.)
func place_guest(angle):
 reset_feet()
 guest.position=Vector3(eye.position.x,0.,eye.position.z)
 guest.rotation.y=angle
 shoe_lift=0.
 guest.get_node("Sliders").position.y=0.
 guest.get_node("LaceUps").position.y=0.
 pose_update()
func switch_footwear():
 if shoe_lift>0.:return
 shoe_lift=.44
func guest_motion(dt):
 animate_feet(dt)
 if seated and seatroom>=0:
  tub.tick(dt,water_mats[seatroom],Vector2(guest.position.x,guest.position.z+.835))
 if shoe_lift<=0.:return
 var before=shoe_lift
 shoe_lift=maxf(0.,shoe_lift-dt)
 if before>.22 and shoe_lift<=.22:
  shoes=not shoes
  pose_update()
  tell("已换上拖鞋   ·   空格起身" if shoes else "已换回便鞋   ·   空格起身",1.9)
 var h=.035*sin(PI*shoe_lift/.44)
 guest.get_node("Sliders").position.y=h
 guest.get_node("LaceUps").position.y=h
func bench_seat(origin):
 leave=origin
 on_bench=true
 seatroom=-1
 seated=true
 first_walk=false
 sip=0.
 var p=spots[2].p
 eye.position=Vector3(p.x,1.16,p.z)
 eye.rotation=Vector3(-1.236,BENCH_YAW-PI,0.)
 sitting_dir=eye.rotation.y
 zoom=56.
 eye.fov=zoom
 place_guest(BENCH_YAW)
 eye.position+=guest.basis.z*.39
 tell("已坐在换鞋凳上    ·    按 E 或点击换鞋",2.25)
func look_down(j,x):
 eye.position=world(Vector3(x,1.221,-7.174),j)
 eye.rotation=Vector3(-1.175,PI,0.)
 sitting_dir=eye.rotation.y
 zoom=62.
 eye.fov=zoom
 place_guest(0.)
 eye.position.z+=.369
 # Bring back the detailed wooden tub before its water draws, in all 3 room instances.
 update_objects(0.)


func reception_view():
 preset(1)
 eye.position=Vector3(1.997,1.558,-.839)
 eye.look_at(WELCOME+Vector3(0.,1.402,0.))
 zoom=44.
 eye.fov=zoom
 timer=0.


func check_people():
 expect(not guest.visible,"hidden body on exit")
 expect(valid(Vector3(-.617,1.56,-.594)),"shoe bench leave")
 overlay.hide()
 for j in 3:
  for x in [2.216,3.811]:
   preset(4)
   eye.position=world(Vector3(2.783,1.558,-5.557),j)
   var a=world(Vector3(x,.794,-7.088),j)
   aim_action("sit",a)
   expect(guest.visible and seatroom==j,"seat in each suite")
   expect(fittings[j].is_visible_in_tree() and close_detail[j],"full tub and chair on jump to room "+str(j+1))
   expect(abs(guest.position.x-a.x)<.001,"occupy chosen chair")
   if low[j]:light_toggle(j)
   start_bath(j,2 if x<3. else 1)
   if j==0 and x<3.:
    await capture("Rest")
    guest_motion(.57)
    await capture("OverRim")
    guest_motion(.34)
    guest_motion(.13)
    expect(tub.age.x<.2 and tub.age.y>2.,"first foot contact")
    if tub.engine:expect(tub.count>0 and water_mats[j].get_shader_parameter("live_water"),"first foot ripple")
    else:expect(not water_mats[j].get_shader_parameter("live_water"),"shader-only water")
    await capture("OneIn")
   for step in 60:guest_motion(1./30.)
   expect(tub.current==water_mats[j] and tub.wet==Vector2.ONE,"live wave field on occupied seat")
   expect(dip_time>1.7,"both feet submerged")
   if j==1:
    start_bath(j,0)
    animate_feet(.4)
    expect(dip_time>0. and dip_time<1.7,"reverse in progress")
    start_bath(j,1)
    animate_feet(2.)
   var old=guest.global_transform
   eye.rotation.x=-1.023
   eye.rotation.y+=.05
   expect(guest.global_transform==old,"independent head and legs")
   await capture("Feet"+str(j)+("A" if x<3. else "B"))
   exit_seat()
   expect(leaving_bath and seated,"withdraw before standing")
   guest_motion(.45)
   expect(tub.strength.y<0. and tub.age.y<.1,"withdrawal ripple")
   guest_motion(2.)
   expect(tub.current==null,"release wave map")
   expect(valid(eye.position) and not guest.visible,"stand up")
 bench_seat(Vector3(-.617,1.56,-.594))
 expect(on_bench and guest.visible,"bench shortcut")
 await capture("Slides")
 switch_footwear()
 guest_motion(.47)
 expect(not shoes and guest.get_node("LaceUps").visible,"both footwear directions")
 await capture("Shoes")
 exit_seat()
 expect(not guest.visible and valid(eye.position),"leave bench shortcut")
 preset(5)
 eye.position.z+=.411
 eye.position.y=1.478
 eye.rotation.x=-1.557
 await capture("Top")
 preset(1)
 attend(.32)
 await capture("Lobby")
 reception_view()
 expect(valid(eye.position),"reception approach")
 expect(find_action().get("key","")=="desk","reception shortcut")
 attend(.33)
 await capture("Host")
 overlay.show()
 aim_action("desk",WELCOME+Vector3(0.,1.515,0))
 expect(atdesk,"welcome")
 refresh()
 await capture("Welcome")
 overlay.hide()
 choose(1)
 eye.fov=33.
 eye.look_at(WELCOME+Vector3(0,1.485,0))
 await capture("Portrait")
 eye.position=Vector3(.51,1.54,-2.117)
 eye.look_at(WELCOME+Vector3(0,1.326,0))
 attend(.32)
 await capture("Side")
 expect(not valid(WELCOME),"attendant collision")
 print("Seated body, both shoe meshes, host, desk and six seats checked")


func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
  release_pointer()

var pointer_active=false
func capture_pointer():
 if get_window().has_focus() and not OS.get_cmdline_user_args().has("--no-capture"):
  pointer_active=true
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func release_pointer():
 pointer_active=false
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func screenshot_folder() -> String:
 var folder = ProjectSettings.globalize_path("user://screenshots")
 var err = DirAccess.make_dir_recursive_absolute(folder)
 if err != OK:
  push_error("Failed to create screenshot directory: " + folder)
 return folder
