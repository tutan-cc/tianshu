extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/plants/oak.glb") as PackedScene
	if ps == null:
		print("[oak] 加载失败"); quit(1); return
	var inst: Node3D = ps.instantiate()
	get_root().add_child(inst)
	await process_frame
	await process_frame
	var bb := AABB()
	var first := true
	var mats := {}
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
		var mat := mi.get_active_material(0)
		if mat != null:
			mats[str(mat.resource_name)] = true
	print("[oak] size=", bb.size, " pos=", bb.position)
	print("[oak] meshes=", inst.find_children("*", "MeshInstance3D", true, false).size(), " materials=", mats.keys().size())
	for k in mats.keys():
		print("[oak] mat: ", k)
	quit(0)