extends Node

func _ready() -> void:
	var ps := load("res://art/models/city/caffe.glb") as PackedScene
	if ps == null:
		print("[caffe] 加载失败"); get_tree().quit(1); return
	var inst: Node3D = ps.instantiate()
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	var bb := AABB()
	var first := true
	var mats := {}
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat != null:
			mats[str(mat.resource_name)] = mat.albedo_texture != null
	print("[caffe] meshes=", inst.find_children("*", "MeshInstance3D", true, false).size())
	print("[caffe] size=", bb.size, " pos=", bb.position)
	for k in mats.keys():
		print("[caffe] mat=", k, " tex=", mats[k])
	get_tree().quit(0)