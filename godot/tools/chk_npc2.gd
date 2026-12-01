extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["business_casual_portrait", "japanese_student__bicycle_v2", "my_story_has_no_end_shirt"]:
		var ps := load("res://art/models/npc2/%s.glb" % f) as PackedScene
		if ps == null:
			print("[an]", f, " 加载失败"); continue
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var bb := AABB()
		var first := true
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		var anims: Array = []
		for n in inst.find_children("*", "AnimationPlayer", true, false):
			var ap := n as AnimationPlayer
			for a in ap.get_animation_list():
				anims.append(str(a))
		print("[an] ", f, " size=", bb.size, " anims=", anims)
		inst.queue_free()
	quit(0)