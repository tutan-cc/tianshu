extends SceneTree

func _init() -> void:
	await process_frame
	for f in ["free_1972_datsun_240k_gt", "free_1975_porsche_911_930_turbo", "free_gmc_motorhome_reimagined_low_poly", "free_porsche_911_carrera_4s"]:
		var ps := load("res://art/models/cars2/%s.glb" % f) as PackedScene
		if ps == null:
			print("[car] ", f, " 加载失败"); continue
		var inst := ps.instantiate() as Node3D
		get_root().add_child(inst)
		await process_frame
		await process_frame
		var bb := AABB()
		var first := true
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		print("[car] ", f, " size=", bb.size, " meshes=", inst.find_children("*", "MeshInstance3D", true, false).size())
		inst.queue_free()
	# police station
	var ps2 := load("res://art/models/city/police.glb") as PackedScene
	var pinst := ps2.instantiate() as Node3D
	get_root().add_child(pinst)
	await process_frame
	await process_frame
	var b2 := AABB()
	var f2 := true
	for m in pinst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		b2 = b if f2 else b2.merge(b)
		f2 = false
	print("[police] size=", b2.size, " meshes=", pinst.find_children("*", "MeshInstance3D", true, false).size())
	quit(0)