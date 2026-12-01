extends SceneTree

func _init() -> void:
	await process_frame
	var ps := load("res://art/models/city/bakery.glb") as PackedScene
	if ps == null:
		print("[bakery] 加载失败"); quit(1); return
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
	print("[bakery] meshes=", inst.find_children("*", "MeshInstance3D", true, false).size(), " size=", bb.size, " pos=", bb.position)
	quit(0)