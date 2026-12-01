extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["edificio_parisino", "fachada_y_edificio_historico_en_ladrillo_1920s", "stylized_medieval_fantasy_house_low_poly"]:
		var ps := load("res://art/models/city/new3/%s.glb" % f) as PackedScene
		if ps == null:
			print("[n3] ", f, " 加载失败"); continue
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var bb := AABB()
		var first := true
		var tex := 0
		var ntex := 0
		var meshes := 0
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
			var mat := mi.get_active_material(0) as StandardMaterial3D
			if mat != null:
				if mat.albedo_texture != null:
					tex += 1
				else:
					ntex += 1
		print("[n3] ", f, " meshes=", meshes, " size=", bb.size, " tex=", tex, " notex=", ntex)
		inst.queue_free()
	quit(0)