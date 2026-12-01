extends SceneTree

func _init() -> void:
	await process_frame
	var mesh := load("res://art/models/cars2/free_porsche_911_carrera_4s_merged.res") as ArrayMesh
	if mesh == null:
		print("[mg] 加载失败"); quit(1); return
	print("[mg] surfaces=", mesh.get_surface_count(), " aabb=", mesh.get_aabb().size)
	for i in range(mini(6, mesh.get_surface_count())):
		var m := mesh.surface_get_material(i) as StandardMaterial3D
		print("[mg] surf", i, " mat=", (m.resource_name if m else "null"), " col=", (m.albedo_color if m else Color.WHITE), " verts=", (mesh.surface_get_array_len(i)))
	quit(0)