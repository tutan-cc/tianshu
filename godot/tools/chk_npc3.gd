extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["business_casual_portrait", "japanese_student__bicycle_v2", "my_story_has_no_end_shirt"]:
		var ps := load("res://art/models/npc2/%s.glb" % f) as PackedScene
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var skels := inst.find_children("*", "Skeleton3D", true, false)
		var info := []
		for s in skels:
			var sk := s as Skeleton3D
			info.append("%s bones=%d" % [sk.name, sk.get_bone_count()])
		var names: Array = []
		if skels.size() > 0:
			var sk2 := skels[0] as Skeleton3D
			for i in range(mini(12, sk2.get_bone_count())):
				names.append(sk2.get_bone_name(i))
		print("[sk] ", f, " skeletons=", skels.size(), " info=", info, " bones=", names)
		inst.queue_free()
	quit(0)