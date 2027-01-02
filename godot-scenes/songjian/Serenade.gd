extends Node
# One non-spatial player for the shop. Let interaction sounds keep their own bus.
const ROOM="Spa"
const START=12.
const LEVEL=-11.
const CFG="user://serenade_v1.cfg"
var player=AudioStreamPlayer.new()
var quiet=false
var offset=0
var in_background=false
var hud=Label.new()
var ttl=0.
var gain=0.
var probe=false
var refresh=0.
var dip=0.
func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 probe="--score-test" in OS.get_cmdline_user_args()
 if not probe:
  var cfg=ConfigFile.new()
  if cfg.load(CFG)==OK:
   quiet=bool(cfg.get_value("music","mute",false))
   offset=clampi(int(cfg.get_value("music","trim",0)),-15,6)
  in_background=not get_window().has_focus()
 player.stream=load("res://Aria.ogg")
 player.stream.loop=true
 player.volume_db=-80.
 add_child(player)
 var layer=CanvasLayer.new()
 layer.layer=95
 add_child(layer)
 layer.add_child(hud)
 hud.set_anchors_preset(Control.PRESET_CENTER_TOP)
 hud.position=Vector2(-157,28)
 hud.size=Vector2(314,39)
 hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 hud.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var style=StyleBoxFlat.new()
 style.bg_color=Color(.075,.075,.068,.84)
 style.set_corner_radius_all(9)
 hud.add_theme_stylebox_override("normal",style)
 hud.add_theme_font_size_override("font_size",16)
 hud.modulate.a=0.
 # Screenshot tests run separately from the full audio loop test.
 if probe or not ("--test" in OS.get_cmdline_user_args() or "--check" in OS.get_cmdline_user_args()):
  player.play(START)
 if probe:verify.call_deferred()
func _notification(n):
 if probe:return
 if n==NOTIFICATION_APPLICATION_FOCUS_OUT:in_background=true
 if n==NOTIFICATION_APPLICATION_FOCUS_IN:in_background=false
func _input(e):
 if not (e is InputEventKey and e.pressed and not e.echo):return
 if e.alt_pressed or e.ctrl_pressed or e.meta_pressed:return
 match e.keycode:
  KEY_F9:quiet=not quiet
  KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
   offset=clampi(offset+(3 if e.keycode==KEY_BRACKETRIGHT else -3),-15,6)
   quiet=false
  _:return
 get_viewport().set_input_as_handled()
 hud.text="店内音乐   ·   已静音     F9 恢复" if quiet else "店内音乐   ·   %d / 8      [ －   ＋ ]    F9 静音"%[6+int(offset/3.)]
 ttl=2.
 if not probe:
  var cfg=ConfigFile.new()
  cfg.set_value("music","trim",offset)
  cfg.set_value("music","mute",quiet)
  if cfg.save(CFG)!=OK:push_warning("Music preferences unavailable")
func attenuation(scene):
 if not scene:return 0.
 if scene.atdesk:return -6.
 if scene.seated and scene.seatroom>=0 and scene.baths[scene.seatroom]>0:return -2.5
 return 0.
func _process(delta):
 ttl=maxf(0.,ttl-delta)
 hud.modulate.a=clampf(ttl*3.,0.,1.)
 refresh-=delta
 if refresh<=0.:
  refresh=.1
  dip=attenuation(get_tree().current_scene)
 var goal=0. if quiet or in_background else db_to_linear(LEVEL+offset+dip)
 var rate=6.2 if goal<gain else 1.22
 gain=lerpf(gain,goal,1.-exp(-rate*delta))
 player.volume_db=linear_to_db(maxf(.0001,gain))
 player.stream_paused=goal==0. and gain<.00015
func key(code):
 var ev=InputEventKey.new()
 ev.keycode=code
 ev.pressed=true
 _input(ev)
func verify():
 var bus=AudioServer.bus_count
 AudioServer.add_bus()
 AudioServer.set_bus_name(bus,"SerenadeTest")
 player.bus="SerenadeTest"
 await get_tree().create_timer(1.9).timeout
 var peak=AudioServer.get_bus_peak_volume_left_db(bus,0)
 var ok=player.playing and peak> -70.
 print("AUDIO ",ROOM," length=",player.stream.get_length()," peak=",peak," playing=",player.playing)
 var main=get_tree().current_scene
 var previous=main.atdesk
 main.atdesk=true
 var dip_test=attenuation(main)
 main.atdesk=previous
 ok=ok and dip_test<0.
 key(KEY_BRACKETLEFT)
 ok=ok and offset==-3
 key(KEY_BRACKETRIGHT)
 ok=ok and offset==0
 key(KEY_F9)
 await get_tree().create_timer(1.7).timeout
 ok=ok and quiet and player.stream_paused
 key(KEY_F9)
 player.stream_paused=false
 player.seek(player.stream.get_length()-.45)
 await get_tree().create_timer(1.35).timeout
 var pos=player.get_playback_position()
 print("LOOP ",pos," duck_db=",dip_test," gain=",player.volume_db)
 ok=ok and not quiet and player.playing and pos<3.5 and pos>.05
 print("MUSIC PASS" if ok else "MUSIC FAIL")
 await retire_audio()
 get_tree().quit(0 if ok else 1)

func retire_audio():
 # Let the audio driver release the last Vorbis buffers before a scripted quit.
 set_process(false)
 player.stop()
 player.stream=null
 await get_tree().create_timer(.65).timeout
