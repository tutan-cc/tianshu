extends SceneTree
var h
var fails=0
func _initialize():
 run.call_deferred()
func check(cond,what):
 print(what," ",cond)
 if not cond:fails+=1
func aim(p,goal):
 h.player.position=Vector3(p.x,.01,-p.y)
 h.player.rotation=Vector3.ZERO
 h.eyes.look_at(goal)
func run():
 h=load("res://Home.tscn").instantiate()
 root.add_child(h)
 await physics_frame
 await physics_frame
 for test in [[0,Vector2(1.417,1.36),Vector3(.636,.403,-1.665)],[1,Vector2(1.365,1.4),Vector3(.8,1.12,-2.23)],[2,Vector2(1.071,4.087),Vector3(.714,1.34,-4.56)],[3,Vector2(1.165,1.459),Vector3(1.69,1.32,-1.857)],[4,Vector2(1.246,.786),Vector3(.221,1.13,-.88)]]:
  var i=test[0]
  aim(test[1],test[2])
  await physics_frame
  check(h.pick()==i,"aim "+str(i)+" hit "+str(h.pick()))
  h.interact()
  h.update_parts(1.)
  await physics_frame
  check(h.opened[i] and h.amount[i]==1,"open "+str(i))
  if i==0:test[2]=h.washer.to_global(Vector3(0,0,.21))
  if i==1:test[2]=h.panel.global_position
  if i==2:test[2]=h.closet.to_global(Vector3(.08,0,0))
  aim(test[1],test[2])
  await physics_frame
  check(h.pick()==i,"re-aim "+str(i)+" hit "+str(h.pick()))
  h.interact()
  h.update_parts(1.)
  await physics_frame
  check(not h.opened[i] and h.amount[i]==0,"close "+str(i))
  h.opened[i]=false
  h.update_parts(1.)
 await physics_frame
 h.opened[1]=true
 h.update_parts(1.)
 await physics_frame
 h.player.position=Vector3(1.28,.014,-1.62)
 check(h.player.test_move(h.player.global_transform,Vector3(0,0,-1)),"closed door blocks")
 h.opened[1]=false
 h.update_parts(1.)
 await physics_frame
 check(not h.player.test_move(h.player.global_transform,Vector3(0,0,-1.56)),"open door pass")
 h.player.position=Vector3(1.27,.014,-2.26)
 check(h.blocked(1),"door safeguard")
 h.player.position=Vector3(1.14,.014,-1.2)
 check(not h.player.test_move(h.player.global_transform,Vector3(1.14,0,0)),"bathroom pass")
 check(h.player.test_move(h.player.global_transform,Vector3(-1,0,0)),"cabinet blocks")
 h.player.position=Vector3(1.84,.014,-3.35)
 check(h.player.test_move(h.player.global_transform,Vector3(0,0,-1.5)),"bed blocks")
 print("FAILURES ",fails)
 quit(fails)
