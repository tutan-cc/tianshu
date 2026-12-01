extends SceneTree

func _init() -> void:
	await process_frame
	var ps := load("res://art/models/npc2/walk_a.glb") as PackedScene
	if ps == null:
		print("[wa] 加载失败"); quit(1); return
	var inst := ps.instantiate()
	get_root().add_child(inst)
	await process_frame
	var sk := inst.find_children("*", "Skeleton3D", true, false)
	var ap := inst.find_children("*", "AnimationPlayer", true, false)
	var names: Array = []
	for a in ap:
		for n in (a as AnimationPlayer).get_animation_list():
			names.append(str(n))
	print("[wa] skeletons=", sk.size(), " bones=", (sk[0] as Skeleton3D).get_bone_count() if sk.size() > 0 else 0, " anims=", names)
	quit(0)