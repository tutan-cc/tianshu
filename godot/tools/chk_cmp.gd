extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["new1/u_fachada_gohyard", "new1/u_fachada_rosa", "new1/u_fachada_hermes_faubourg_saint-honore", "new1/u3_u_fachada_gohyard", "new1/fachada_gohyard"]:
		var ps := load("res://art/models/city/%s.glb" % f) as PackedScene
		if ps == null:
			print("[cmp] ", f, " 加载失败"); continue
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var tex := 0
		var notex := 0
		var meshes := 0
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
			var mi := m as MeshInstance3D
			var mat := mi.get_active_material(0) as StandardMaterial3D
			if mat == null:
				continue
			if mat.albedo_texture != null:
				tex += 1
			else:
				notex += 1
		print("[cmp] ", f, " meshes=", meshes, " 有贴图材质=", tex, " 无贴图=", notex)
		inst.queue_free()
	quit(0)