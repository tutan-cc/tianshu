extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/npc/people2.glb") as PackedScene
	var inst: Node3D = ps.instantiate()
	get_root().add_child(inst)
	await process_frame
	print("[p2] root=", inst.name, " scale=", inst.scale, " children=", inst.get_child_count())
	var depth := 0
	var stack: Array = [[inst, 0]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var d: int = item[1]
		if d <= 3:
			print("[p2] ", "  ".repeat(d), n.name, " (", n.get_class(), ") scale=", (n as Node3D).scale if n is Node3D else "-")
		for c in n.get_children():
			stack.append([c, d + 1])
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		print("[p2] mesh=", mi.name, " aabb=", mi.get_aabb().size, " gscale=", mi.global_transform.basis.get_scale())
		break
	quit(0)