extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["fachada_gohyard", "fachada_rosa", "fachada_hermes_faubourg_saint-honore"]:
		var ps := load("res://art/models/city/new1/%s.glb" % f) as PackedScene
		if ps == null:
			print("[mat2] ", f, " 加载失败"); continue
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var seen := {}
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var mat := mi.get_active_material(0) as StandardMaterial3D
			if mat == null:
				continue
			var k := str(mat.resource_name)
			if seen.has(k):
				continue
			seen[k] = true
			print("[mat2] ", f, " mat=", k, " tex=", mat.albedo_texture != null, " vcol=", mat.vertex_color_use_as_albedo, " col=", mat.albedo_color)
		print("[mat2] ", f, " 材质数=", seen.size())
		inst.queue_free()
	quit(0)