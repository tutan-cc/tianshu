extends SceneTree
var sc
var folder:String
var mode:String
var cam
var report={}
func _initialize():
 run.call_deferred()

func run():
 var args=OS.get_cmdline_user_args()
 folder=args[0]
 mode=args[1]
 sc=load("res://Main.tscn").instantiate()
 root.add_child(sc)
 current_scene=sc
 var music=root.get_node_or_null("Serenade")
 if music:await music.retire_audio()
 sc.set_process(false)
 sc.overlay.hide()
 await RenderingServer.frame_post_draw
 sc.studio.set_process(false)
 sc.studio.actor.hide()
 cam=sc.eye
 print("Device ",RenderingServer.get_video_adapter_name()," ",root.get_texture().get_size()," ",ProjectSettings.get_setting("application/config/name"))
 if mode=="playtest":
  await playtest()
 elif mode=="verify":
  await verify()
 elif mode=="probes":
  await probes()
 else:
  await survey()
 print("INSPECTION COMPLETE ",mode)
 quit()
func frame():
 if sc.has_method("sync_reflections"):sc.sync_reflections(.04)
 await RenderingServer.frame_post_draw
func view(p,q,f):
 cam.position=p
 cam.look_at(q)
 cam.fov=f
 sc.update_objects(1.0)
func seat():
 sc.preset(5)
 sc.start_bath(0,1)
 for i in 46:sc.guest_motion(1./30.)
func pose(tag):
 sc.preset(1)
 match tag:
  "street":sc.preset(0)
  "arrival":sc.preset(1)
  "tea":sc.preset(2)
  "hall":sc.preset(3)
  "suite":sc.preset(4)
  "bath":seat()
  "counter":view(Vector3(1.3,1.45,-.49),Vector3(2.66,1.,-1.67),58.)
  "lockers":view(Vector3(.08,1.28,-.75),Vector3(-1.7,1.28,-1.39),58.)
  "lobby":view(Vector3(-.45,1.5,-1.02),Vector3(.1,.74,-6.15),65.)
  "hall_low":view(Vector3(.45,1.14,-4.28),Vector3(-.25,.63,-7.22),65.)
  "lounge":view(Vector3(-2.92,1.47,-4.81),Vector3(-3.51,.62,-2.95),56.)
  "basins":view(Vector3(2.68,1.02,-5.017),Vector3(2.65,.38,-6.77),58.)
  "cup":view(Vector3(3.02,1.31,-6.31),Vector3(3.05,.83,-6.96),43.)
  "seat":view(Vector3(3.06,1.18,-5.85),Vector3(2.26,.66,-7.07),48.)
  "bucket":view(Vector3(3.279,.617,-5.868),Vector3(3.784,.195,-6.342),49.)
  "tv":view(Vector3(2.98,1.12,-6.54),Vector3(3.39,1.19,-4.2),54.)
  "glass":view(Vector3(-.3,1.5,-1.98),Vector3(-.687,1.33,.08),66.)
  "water":view(Vector3(3.468,.691,-6.162),Vector3(3.823,.202,-6.33),50.)
  "light":view(Vector3(1.21,1.37,-4.836),Vector3(2.823,.55,-7.646),61.)
  "finish":view(Vector3(1.921,1.5,-2.267),Vector3(3.8,1.65,-2.941),48.)
  "lounge_low":view(Vector3(-2.921,1.12,-4.293),Vector3(-3.673,.681,-2.72),48.)
  "ta":seat()
  "herbs":
   seat()
   sc.start_bath(0,2)
   for i in 19:sc.guest_motion(1./30.)
  "foot":
   seat()
   cam.fov=42.
  "jars":view(Vector3(3.16,1.087,-6.59),Vector3(2.998,.81,-6.821),51.)
  "low":
   sc.preset(4)
   sc.light_toggle(0)
  "mirror":view(Vector3(-1.655,1.118,-6.489),Vector3(-3.076,.854,-8.751),58.)
 sc.update_objects(1.0)
 sc.overlay.hide()
func survey():
 var perf=mode in ["perf","fineperf","ecoperf"]
 if mode=="fineperf":sc.reflections.set_quality(2)
 if mode=="ecoperf":sc.reflections.set_quality(0)
 var tags=["arrival","suite","hall","bath","lobby","bucket","cup","tea","lockers","counter","basins","seat","hall_low","lounge","glass","tv","street","mirror","low"]
 if mode=="view":tags=tags.slice(0,-1)+["water","light","lounge_low","jars","foot","herbs","low"]
 if mode=="close":tags=["bath","bucket","water","light","lounge_low","jars","foot","herbs","low"]
 if perf:tags=["arrival","suite","hall","bath","pan"]
 if mode=="quick":tags=tags.slice(0,8)
 if mode=="detail":tags=["hall_low","basins","lounge","cup","bucket","glass","counter","seat","tv","mirror","low"]
 if mode=="env":tags=["arrival","hall","bath","bucket","cup","lounge","street"]
 for tag in tags:
  pose(tag)
  for i in (15 if perf else 4):await frame()
  if perf:
   var prev=Time.get_ticks_usec()
   var values=[]
   var yaw=cam.rotation.y
   for i in 105:
    if tag=="pan":
     cam.rotation.y=yaw+.41*sin(float(i)*TAU/105.)
     sc.update_objects(.016)
    if tag=="bath":sc.guest_motion(.016)
    await frame()
    var now=Time.get_ticks_usec()
    values.append((now-prev)/1000.)
    prev=now
   var item={"frames":values,"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"tri":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"texMB":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.}
   report[tag]=item
   values=values.duplicate()
   values.sort()
   print(tag," median_ms ",values[52]," p95_ms ",values[99]," draws ",item.draws," tri ",item.tri," tex ",item.texMB)
  else:
   var image=root.get_texture().get_image()
   image.save_png(folder+"/"+tag+".png")
   image.resize(512,288,Image.INTERPOLATE_LANCZOS)
   image.save_jpg(folder+"/"+tag+"_sm.jpg",.95)
 var f=FileAccess.open(folder+"/"+mode+".json",FileAccess.WRITE)
 f.store_string(JSON.stringify(report))
 f.close()
func probes():
 sc.studio.plate.hide()
 sc.studio.layer.hide()
 sc.host.hide()
 sc.preset(1)
 sc.autoslide=0.
 sc.update_objects(1.)
 var pts={
  "desk":Vector3(1.78,1.54,-1.12),
  "tea":Vector3(-3.41,1.3,-3.02),
  "hall":Vector3(.03,1.27,-7.3),
  "room":Vector3(3.022,1.28,-5.95),
  "tub":Vector3(3.811,.395,-6.339),
  "front":Vector3(-.3,1.46,1.35),
  "locker":Vector3(-.6,1.42,-1.84)
 }
 var dirs=[Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
 var vp=SubViewport.new()
 vp.size=Vector2i(384,384)
 vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 vp.world_3d=sc.get_world_3d()
 sc.add_child(vp)
 var c=Camera3D.new()
 c.fov=90
 c.cull_mask=1
 c.near=.018
 c.far=48.
 vp.add_child(c)
 c.current=true
 for obj in sc.fittings:obj.show()
 for tag in pts:
  c.position=pts[tag]
  for k in 6:
   var up=Vector3.UP
   if k==2:up=Vector3.FORWARD
   if k==3:up=Vector3.BACK
   c.look_at(c.position+dirs[k],up)
   for frame_id in 3:await RenderingServer.frame_post_draw
   var image=vp.get_texture().get_image()
   image.convert(Image.FORMAT_RGB8)
   var raw=FileAccess.open(folder+"/"+tag+str(k)+".rgb",FileAccess.WRITE)
   raw.store_buffer(image.get_data())
   raw.close()
   if tag=="room":image.save_png(folder+"/"+tag+str(k)+".png")
  print("Probe ",tag," ",pts[tag])
 vp.queue_free()

func verify():
 var m=sc.reflections
 print("loaded textures ",sc.surfaces.maps.size()," finishes ",sc.surfaces.all_finishes.size())
 var out={}
 for tag in ["arrival","lobby","suite","hall_low","bucket","bath","counter","tv","glass","mirror"]:
  pose(tag)
  m.set_quality(1)
  for i in 4:await frame()
  var img=root.get_texture().get_image()
  img.save_png(folder+"/"+tag+".png")
  var mirror=m.vp.get_texture().get_image()
  mirror.save_png(folder+"/"+tag+"_reflection.png")
  var changes=m.changes
  for i in 5:await frame()
  if m.changes!=changes:push_error("Repainting still scene "+tag)
  m.set_quality(0)
  for i in 3:await frame()
  root.get_texture().get_image().save_png(folder+"/"+tag+"_off.png")
  m.set_quality(2)
  for i in 4:await frame()
  root.get_texture().get_image().save_png(folder+"/"+tag+"_fine.png")
  if m.vp.size!=Vector2i(512,288):push_error("Resolution")
  out[tag]=[m.changes,m.vp.size]
 print("Checks ",out)
 sc.preset(4)
 sc.light_toggle(0)
 for i in 5:await frame()
 root.get_texture().get_image().save_png(folder+"/dim.png")
 m.vp.get_texture().get_image().save_png(folder+"/dim_reflection.png")
 sc.light_toggle(0)
 pose("tv")
 sc.tv_set[0]=0
 sc.groups[0]["LiRiver"].set_shader_parameter("program",0)
 for i in 4:await frame()
 root.get_texture().get_image().save_png(folder+"/tv_off_glass.png")
 pose("lobby")
 var count=m.changes
 sc.opened[0]=false
 for i in 20:
  sc.update_objects(.05)
  await frame()
 if m.changes<=count:push_error("Missing door update")
 print("Door refresh count ",m.changes-count)
 m.vp.get_texture().get_image().save_png(folder+"/door_closed_reflection.png")

func key_event(code):
 var e=InputEventKey.new()
 e.keycode=code
 e.pressed=true
 sc._input(e)
func advance(n):
 for i in n:
  sc._process(.01666667)
  sc.studio._process(.01666667)
  await RenderingServer.frame_post_draw
func snap(tag):
 root.get_texture().get_image().save_png(folder+"/"+tag+".png")
func playtest():
 for filename in DirAccess.get_files_at(folder):
  if filename.ends_with(".png"):
   var still=Image.load_from_file(folder+"/"+filename)
   still.resize(448,252,Image.INTERPOLATE_LANCZOS)
   still.save_jpg(folder+"/"+filename.get_basename()+"_sm.jpg",.94)
 var m=sc.reflections
 # Exercise event handlers directly, independent of OS focus and pointer capture.
 key_event(KEY_2)
 await advance(12)
 var n=m.changes
 await advance(18)
 sc.expect(n==m.changes,"static reflection cache")
 print("static 18 frames, refreshes ",m.changes-n)
 for q in [2,0,1]:
  key_event(KEY_F5)
  await advance(3)
  sc.expect(q==m.quality,"quality toggle")
  snap("f5_"+str(q))
 key_event(KEY_1)
 sc.eye.position=Vector3(0.,1.558,2.452)
 sc.eye.look_at(Vector3(.1,1.39,-7.))
 var start=m.changes
 var times=[]
 var prev=Time.get_ticks_usec()
 for i in 263:
  sc.step_walk(Vector3.FORWARD,1./60.)
  await advance(1)
  var t=Time.get_ticks_usec()
  times.append((t-prev)/1000.)
  prev=t
  if i in [28,74,151,211,250]:
   snap("entry_"+str(i))
   prev=Time.get_ticks_usec()
 times.sort()
 sc.expect(cam.position.z< -5.35,"automatic opening and walk")
 sc.expect(m.changes-start>=250,"motion tracked")
 print("walk median_ms ",times[131]," p95_ms ",times[249]," reflection updates ",m.changes-start," z=",cam.position.z)
 key_event(KEY_6)
 key_event(KEY_B)
 await advance(114)
 sc.expect(sc.seatroom==0 and sc.baths[0]==1 and sc.tub.wet==Vector2.ONE,"6 B water")
 snap("warm")
 key_event(KEY_B)
 await advance(5)
 sc.expect(sc.baths[0]==2,"B herbal")
 snap("herbal")
 key_event(KEY_L)
 await advance(5)
 sc.expect(sc.low[0] and m.floor_mat.get_shader_parameter("room_lights").x<.5,"L dim")
 snap("dim_bath")
 key_event(KEY_L)
 for pr in [2,3,0,1]:
  key_event(KEY_T)
  await advance(4)
  sc.expect(sc.tv_set[0]==pr,"T channel")
  snap("bath_tv"+str(pr))
 key_event(KEY_SPACE)
 await advance(145)
 sc.expect(not sc.seated and sc.tub.current==null and sc.valid(cam.position),"stand and exit")
 key_event(KEY_7)
 await advance(4)
 key_event(KEY_E)
 await advance(41)
 sc.expect(sc.shoes,"7 E shoes")
 key_event(KEY_SPACE)
 key_event(KEY_8)
 await advance(3)
 key_event(KEY_E)
 await advance(4)
 sc.expect(sc.atdesk,"8 E staff")
 key_event(KEY_ESCAPE)
 print("HOTKEY TEST count ",sc.failed_checks)
 if sc.failed_checks>0:push_error("Playtest has failures")
