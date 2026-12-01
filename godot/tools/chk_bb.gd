extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["new2/u_bigben", "new2/u_ministry"]:
		var ps := load("res://art/models/city/%s.glb" % f) as PackedScene
		if ps == null:
			print("[bb] ", f, " 加载失败"); continue
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var bb := AABB()
		var first := true
		var mats := []
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
			var mat := mi.get_active_material(0) as StandardMaterial3D
			if mat != null:
				mats.append("%s tex=%s col=%s" % [mat.resource_name, mat.albedo_texture != null, mat.albedo_color])
		print("[bb] ", f, " size=", bb.size, " mats=", mats)
		inst.queue_free()
	quit(0)