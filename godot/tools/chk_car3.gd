extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["free_gmc_motorhome_reimagined_low_poly", "free_1972_datsun_240k_gt"]:
		var ps := load("res://art/models/cars2/%s.glb" % f) as PackedScene
		var inst := ps.instantiate() as Node3D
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
			print("[mm] ", f.substr(0, 12), " ", k, " col=", mat.albedo_color, " metal=", snappedf(mat.metallic, 0.01))
		inst.queue_free()
	quit(0)