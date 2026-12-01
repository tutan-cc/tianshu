extends SceneTree

func _init() -> void:
	for path in ["res://art/models/npc/people.glb", "res://art/models/npc/people2.glb"]:
		var ps := load(path) as PackedScene
		if ps == null:
			print("[chk] ", path, " 加载失败"); continue
		var inst: Node3D = ps.instantiate()
		get_root().add_child(inst)
		await process_frame
		var seen := {}
		var persons: Array = []
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var par := (m as Node).get_parent()
			if par != null and par != inst and not seen.has(par):
				seen[par] = true
				persons.append(par)
		print("[chk] ", path, " 人物数=", persons.size())
		for p2 in persons:
			var bb := AABB()
			var first := true
			for m2 in (p2 as Node).find_children("*", "MeshInstance3D", true, false):
				var mi := m2 as MeshInstance3D
				var b: AABB = mi.global_transform * mi.get_aabb()
				bb = b if first else bb.merge(b)
				first = false
			print("[chk]   高=", snappedf(bb.size.y, 0.01), " 宽=", snappedf(bb.size.x, 0.01))
		inst.queue_free()
	quit(0)