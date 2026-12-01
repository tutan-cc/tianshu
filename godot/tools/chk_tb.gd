extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["new2/t_bigben", "new2/u_bigben"]:
		var ps := load("res://art/models/city/%s.glb" % f) as PackedScene
		if ps == null:
			print("[tb] ", f, " 加载失败"); continue
		var inst := ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var mat := mi.get_active_material(0) as StandardMaterial3D
			print("[tb] ", f, " mesh=", mi.name, " tex=", (mat.albedo_texture != null) if mat else false, " col=", (mat.albedo_color if mat else Color.WHITE))
		inst.queue_free()
	quit(0)