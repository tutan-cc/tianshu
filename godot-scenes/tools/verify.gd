extends SceneTree
## Run in a fresh headless Godot process for each project. No screenshot or pointer capture.
var failed := 0

func check(value: bool, description: String):
 if not value:
  failed += 1
  push_error(description)

func _initialize():
 run.call_deferred()

func key(sc, code):
 var event := InputEventKey.new()
 event.pressed = true
 event.keycode = code
 sc._input(event)

func check_rack(sc):
 sc.shots(2)
 for position in [sc.cam.position, Vector3(-1.235,1.53,-1.45), Vector3(-.35,1.56,-.9)]:
  sc.cam.position = position
  for row in 2:
   for i in 10:
    var local := Vector3(-.873+i*.194,-.137+row*.279,.052)
    sc.cam.look_at(Vector3(-1.235,1.208,-2.306)+local.rotated(Vector3.RIGHT,-.455))
    check(sc.focus()=="pick", "Ticket hit at %s, row %d, slot %d" % [position,row,i])
 for point in [Vector3(.23,1.59,-2.94),Vector3(.83,.88,-1.967)]:
  sc.cam.position = Vector3(0,1.58,-1.1)
  sc.cam.look_at(point)
  check(sc.focus()=="talk","Clerk and checkout remain accessible")
 for id in 9:
  sc.take(id)
  sc.arrival = 0.
  sc.rub(Vector2(465,259))
  sc.rub(Vector2(817,571))
  var previous = sc.progress
  sc.close_menu()
  sc.menu("scratch")
  sc.arrival = 0.
  sc.rub(Vector2(489,551))
  check(sc.card==id and sc.progress>previous,"Resume ticket %d" % id)
  for y in range(252,601,23):
   sc.rub(Vector2(441,y))
   sc.rub(Vector2(846,y))
  var total = sc.points
  sc.rub(Vector2(600,421))
  check(sc.result!="" and total==sc.points,"Settle only once")
  sc.close_menu()

func check_spa(sc):
 var count := 0
 for j in 3:
  for zone in sc.spots:
   if zone.key=="lights" and zone.j==j:
    sc.eye.position = zone.p+Vector3(.7,.32,0.)
    sc.eye.look_at(zone.p)
    for _step in 2:
     sc.studio.actor.touch = 0.
     var old = sc.low[j]
     sc.act(zone)
     check(old!=sc.low[j] and sc.studio.actor.touch>0.,"Room light and reach")
     count += 1
    break
 check(count==6,"Missing room switch")
 check(sc.surfaces.maps.size()==37,"PBR maps and local probes")
 check(sc.reflections.ready and sc.reflections.proxies.size()>30,"Planar reflection geometry")
 for mode in [2,0,1]:
  key(sc,KEY_F5)
  check(sc.reflections.quality==mode,"F5 reflection quality")
 sc.preset(5)
 sc.start_bath(0,2)
 sc.studio._process(.03)
 check(sc.guest.visible and !sc.studio.actor.visible,"Seated body replaces standing body")
 sc.guest_motion(.94)
 check(sc.tub.wet.x>0. and sc.tub.wet.y==0.,"First foot contacts the water first")
 sc.guest_motion(1.)
 check(sc.tub.current==sc.water_mats[0] and sc.tub.wet==Vector2.ONE,"Both feet submerged in selected tub")
 if sc.tub.engine:
  check(sc.tub.count>0 and sc.tub.current.get_shader_parameter("live_water"),"SpaWave map active")
 elif "--require-wave" in OS.get_cmdline_user_args():
  check(false,"Native SpaWave extension required but unavailable")
 else:
  check(not sc.tub.current.get_shader_parameter("live_water"),"Shader water fallback")
 sc.exit_seat()
 check(sc.leaving_bath and sc.seated,"Withdraw feet before standing")
 sc.guest_motion(.45)
 check(sc.tub.strength.y<0.,"Second foot exits first")
 sc.guest_motion(2.)
 sc.pose_update()
 check(!sc.guest.visible and sc.tub.current==null,"Stand up and release water map")

func check_nova(sc):
 sc.jump(1)
 sc._process(.02)
 var frames = sc.reflected_frames
 sc._process(.02)
 check(frames==sc.reflected_frames,"Idle reflection should stay cached")
 sc.switch_light()
 sc._process(.02)
 check(sc.reflected_frames>frames,"Light should invalidate reflection")
 key(sc, KEY_ESCAPE)
 check(!sc.can_walk(),"Released cursor must stop movement")
 var seats := 0
 for item in sc.items:
  if item.kind=="seat":
   sc.focus = item
   sc.act()
   sc._process(.02)
   check(sc.board.visible,"Training screen at seat %s" % item.title)
   sc.act()
   seats += 1
 check(seats==30,"Expected all 30 computers")

func run():
 var name := ProjectSettings.globalize_path("res://").trim_suffix("/").get_file()
 var sc = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
 root.add_child(sc)
 current_scene = sc
 await process_frame
 await process_frame
 var initial = sc.quality_tier
 for step in 3:
  key(sc,KEY_F8)
  check(sc.quality_tier==(initial+step+1)%3,"F8 quality cycle")
 match name:
  "home25":
   for pair in [[KEY_1,39.],[KEY_2,61.],[KEY_R,70.]]:
    key(sc,pair[0])
    check(is_equal_approx(sc.eyes.fov,pair[1]),"Bedroom preset")
   check(!sc.tap_in_mirror(Vector3(1.5,1.53,-1.25)),"Kitchen water outside mirror")
  "starshop":
   check_rack(sc)
   sc.sound.stop()
   # Let the dummy audio driver retire the last scratch sound before quitting.
   await create_timer(.8).timeout
  "atelier":
   sc.goto_view(8)
   sc.animate_guide(.15)
   check(sc.mip_ready==3,"Precomputed face and ear textures")
   check(sc.near and sc.full_detail,"Guide reachable in full detail")
  "songjian":check_spa(sc)
  "office":
   for j in 3:check(sc.team.jump(j),"Visit employee %d" % j)
   for j in 2:
    var start = sc.pivots[j]+Vector3(.62,1.58,.851 if j==0 else -.78)
    sc.eye.position = start
    sc.doors[j].rotation.y = 0
    check(sc.team.screened(start-Vector3(1.26,0,0)),"Door blocks employee card")
  "nova":check_nova(sc)
  _:check(false,"Unknown project folder "+name)
 var music=root.get_node_or_null("Serenade")
 if music:await music.retire_audio()
 print("VERIFY ",name," failures=",failed)
 quit(int(failed>0))
