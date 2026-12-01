extends Node

func _ready() -> void:
	var out_dir := "res://art/models/npc"
	var count := 0
	for path in ["res://art/models/npc/people.glb", "res://art/models/npc/people2.glb"]:
		var ps := load(path) as PackedScene
		if ps == null:
			print("[proto] 加载失败 ", path); continue
		var probe := ps.instantiate() as Node3D
		add_child(probe)
		await get_tree().process_frame
		await get_tree().process_frame
		var persons := _collect_persons(probe)
		var infos: Array = []
		for p in persons:
			var bb := _aabb(p)
			infos.append({"h": maxf(bb.size.y, 0.001), "w": maxf(bb.size.x, bb.size.z), "c": bb.get_center(), "miny": bb.position.y})
		print("[proto] ", path, " 人物=", persons.size(), " 首个高=", snappedf(float(infos[0]["h"]), 0.01))
		remove_child(probe)
		probe.queue_free()
		for idx in range(persons.size()):
			var info: Dictionary = infos[idx]
			var h: float = float(info["h"])
			var w: float = float(info["w"])
			if h < 0.03 or w > h * 0.95:
				print("[proto]   跳过 idx=", idx, " h=", snappedf(h, 0.01), " w=", snappedf(w, 0.01))
				continue
			var inst := ps.instantiate() as Node3D
			add_child(inst)
			await get_tree().process_frame
			var ins_persons := _collect_persons(inst)
			if idx >= ins_persons.size():
				remove_child(inst); inst.queue_free(); continue
			for k in range(ins_persons.size()):
				if k == idx: continue
				var other := ins_persons[k] as Node
				if other.get_parent() != null:
					other.get_parent().remove_child(other)
			var wrap := Node3D.new()
			remove_child(inst)
			wrap.add_child(inst)
			var s := 1.72 / h
			wrap.scale = Vector3(s, s, s)
			var c: Vector3 = info["c"]
			inst.position = Vector3(-c.x, -float(info["miny"]), -c.z)
			var packed := PackedScene.new()
			if packed.pack(wrap) == OK:
				var dst := "%s/proto_%02d.tscn" % [out_dir, count]
				var err := ResourceSaver.save(packed, dst)
				print("[proto] ", dst, " err=", err, " 高=", snappedf(h, 0.01))
				count += 1
			wrap.queue_free()
	print("[proto] 共生成 ", count)
	get_tree().quit(0)


func _collect_persons(root: Node) -> Array:
	var seen := {}
	var out: Array = []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var par := (m as Node).get_parent()
		if par == null or par == root:
			continue
		if seen.has(par):
			continue
		seen[par] = true
		out.append(par)
	return out


func _aabb(n: Node) -> AABB:
	var bb := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return bb