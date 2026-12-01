extends SceneTree

func _init() -> void:
	await process_frame
	var ps := load("res://art/models/cars2/free_porsche_911_carrera_4s.glb") as PackedScene
	var inst := ps.instantiate() as Node3D
	get_root().add_child(inst)
	await process_frame
	var n := 0
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if n < 24:
			print("[m] ", mi.name, " | mat=", (mat.resource_name if mat else "null"), " | col=", (mat.albedo_color if mat else Color.WHITE))
		n += 1
	print("[m] total=", n)
	quit(0)