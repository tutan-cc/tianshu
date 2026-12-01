extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["walk_a", "walk_b", "bike"]:
		var ps := load("res://art/models/npc2/%s.glb" % f) as PackedScene
		if ps == null:
			print("[va] ", f, " 加载失败"); continue
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var sk := inst.find_children("*", "Skeleton3D", true, false)
		var ap := inst.find_children("*", "AnimationPlayer", true, false)
		var names: Array = []
		for a in ap:
			for n in (a as AnimationPlayer).get_animation_list():
				names.append(str(n))
		print("[va] ", f, " skel=", sk.size(), " bones=", (sk[0] as Skeleton3D).get_bone_count() if sk.size() > 0 else 0, " anim=", names)
		inst.queue_free()
	quit(0)