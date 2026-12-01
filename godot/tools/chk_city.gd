extends Node

func _ready() -> void:
	var ps := load("res://art/models/city/citypack.fbx") as PackedScene
	if ps == null:
		print("[city] 加载失败"); get_tree().quit(1); return
	var inst: Node3D = ps.instantiate()
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	print("[city] meshes=", meshes.size())
	var bb := AABB()
	var first := true
	for m in meshes:
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	print("[city] 整体尺寸=", bb.size, " 位置=", bb.position)
	# 直接子节点（通常是建筑/区域）
	var idx := 0
	for c in inst.get_children():
		var n := c as Node3D
		if n == null:
			continue
		var cnt := n.find_children("*", "MeshInstance3D", true, false).size()
		if cnt > 0 and idx < 40:
			print("[city] 顶层: ", n.name, " meshes=", cnt)
			idx += 1
	get_tree().quit(0)