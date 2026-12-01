extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/plants/oak.glb") as PackedScene
	var inst: Node3D = ps.instantiate()
	get_root().add_child(inst)
	await process_frame
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null:
			print("[mat] ", mi.name, " 非 StandardMaterial3D"); continue
		print("[mat] ", mi.name, " tex=", mat.albedo_texture != null,
			" alpha=", mat.transparency, " cull=", mat.cull_mode,
			" color=", mat.albedo_color, " rough=", mat.roughness, " shading=", mat.shading_mode)
		break
	quit(0)