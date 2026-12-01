extends SceneTree

func _init() -> void:
	await process_frame
	var ps := load("res://art/models/cars2/free_1972_datsun_240k_gt.glb") as PackedScene
	var inst := ps.instantiate() as Node3D
	get_root().add_child(inst)
	await process_frame
	var seen := {}
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null:
			continue
		var key := str(mat.resource_name)
		if seen.has(key):
			continue
		seen[key] = true
		print("[mat] ", key, " tex=", mat.albedo_texture != null, " color=", mat.albedo_color, " metal=", mat.metallic, " rough=", mat.roughness)
	print("[mat] 材质数=", seen.size())
	quit(0)