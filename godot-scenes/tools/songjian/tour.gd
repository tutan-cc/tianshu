extends SceneTree
# Capture real Godot framebuffer at fixed 30 Hz. No interpolated images and no desktop capture.
# sample = time, x, y, z, heading, pitch, vertical field of view.
const KEYS=[
 [0.,-.345,1.464,.312,.326,-.065,67.],
 [1.25,-.29,1.477,-.846,.249,-.119,66.],
 [2.45,-.218,1.474,-2.49,.145,-.138,64.],
 [3.66,-.17,1.464,-4.135,.205,-.15,63.],
 [4.44,-.096,1.453,-4.82,.631,-.157,64.],
 [5.38,.435,1.413,-4.962,1.168,-.186,64.],
 [6.25,1.307,1.328,-4.973,1.048,-.164,63.],
 [7.12,1.962,1.242,-4.978,.525,-.169,60.],
 [8.08,2.433,1.159,-5.041,.309,-.248,58.],
 [8.87,2.828,1.037,-5.172,.335,-.312,57.],
 [9.86,3.182,.802,-5.56,.635,-.478,54.],
 [10.94,3.319,.646,-5.899,.819,-.587,50.],
 [11.77,3.427,.674,-5.969,.797,-.69,49.],
 [12.,3.443,.677,-5.983,.794,-.716,49.]]
var sc
var folder
var cam
var hits=0
func _initialize(): run.call_deferred()
func sample(t):
 var j=0
 while j<KEYS.size()-2 and KEYS[j+1][0]<t:j+=1
 var a=KEYS[maxi(j-1,0)]
 var b=KEYS[j]
 var c=KEYS[j+1]
 var d=KEYS[mini(j+2,KEYS.size()-1)]
 var dt=c[0]-b[0]
 var u=clampf((t-b[0])/dt,0.,1.)
 var q=[]
 for i in range(1,7):
  var m0=(c[i]-a[i])*dt/(c[0]-a[0])
  var m1=(d[i]-b[i])*dt/(d[0]-b[0])
  q.append(lerpf(b[i],c[i],smoothstep(0.,1.,u))+u*(1.-u)*((1.-u)*m0-u*m1))
 cam.position=Vector3(q[0],q[1],q[2])
 cam.rotation=Vector3(q[4],-q[3],0.)
 sc.zoom=q[5]
 cam.fov=q[5]
 if not sc.valid(cam.position):
  if hits<3:print("collision at ",t," ",cam.position)
  hits+=1
func run():
 var args=OS.get_cmdline_user_args()
 folder=args[0]
 var preview=args.has("preview")
 sc=load("res://Main.tscn").instantiate()
 root.add_child(sc)
 current_scene=sc
 var music=root.get_node_or_null("Serenade")
 if music:await music.retire_audio()
 sc.set_process(false)
 sc.quality_tier=2
 sc.adjust_quality()
 cam=sc.eye
 sc.preset(1)
 sc.overlay.hide()
 await RenderingServer.frame_post_draw
 sc.studio.actor.hide()
 sc.studio.set_process(false)
 for i in 8:
  sc._process(1./30.)
  await RenderingServer.frame_post_draw
 print("Capture ",root.get_texture().get_size()," floor ",sc.reflections.vp.size)
 for frame in 465:
  var t=frame/30.
  if frame<360:
   sample(t)
  else:
   if frame==360:sc.preset(5)
   if frame==372:sc.start_bath(0,1)
   var f=smoothstep(12.,15.5,t)
   sc.zoom=lerpf(58.,46.,f)
   cam.fov=sc.zoom
   cam.rotation.x=-1.175-.015*f
  sc._process(1./30.)
  if preview and frame%15!=0:continue
  await RenderingServer.frame_post_draw
  var img=root.get_texture().get_image()
  if not preview:
   if img.save_jpg(folder+"/frame_%04d.jpg"%frame,.978)!=OK:
    push_error("Capture failed")
    quit(2)
    return
  if frame%15==0:
   img.resize(384,216,Image.INTERPOLATE_LANCZOS)
   img.save_jpg(folder+"/still_%03d.jpg"%frame,.95)
 print("Captured ",465," frames. Collisions ",hits," wave samples ",sc.tub.count)
 quit(0 if hits==0 else 1)
