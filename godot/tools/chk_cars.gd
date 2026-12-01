extends SceneTree

func _init() -> void:
	for f in ["Classic Car_9", "Sport Car_39", "N Van_10", "Police Car N_4", "Pick Up_11"]:
		var ps := load("res://art/models/cars/%s.fbx" % f) as PackedScene
		if ps == null:
			print("[car] ", f, " load fail"); continue
		var n: Node3D = ps.instantiate()
		get_root().add_child(n)
		await process_frame
		var bb := AABB()
		var first := true
		var mats := 0
		var tex := 0
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b := mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
			var mat := mi.get_active_material(0) as StandardMaterial3D
			if mat != null:
				mats += 1
				if mat.albedo_texture != null:
					tex += 1
		print("[car] ", f, " aabb=", bb.size, " pos=", bb.position, " meshes=", n.find_children("*", "MeshInstance3D", true, false).size(), " mats=", mats, " tex=", tex)
		n.queue_free()
	quit(0)