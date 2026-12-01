extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/player/hero.fbx") as PackedScene
	var root := ps.instantiate()
	var aabb := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.get_aabb()
		# 用相对 root 的变换合并
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n != null:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		b = xf * b
		if first:
			aabb = b
			first = false
		else:
			aabb = aabb.merge(b)
	print("[size] union aabb=", aabb)
	print("[size] height=", aabb.size.y, " width=", aabb.size.x, " depth=", aabb.size.z)
	var sk := root.find_children("*", "Skeleton3D", true, false)
	if sk.size() > 0:
		var s := sk[0] as Skeleton3D
		print("[size] skeleton=", s.name, " bones=", s.get_bone_count())
		for i in range(min(4, s.get_bone_count())):
			print("[size] bone", i, "=", s.get_bone_name(i))
	quit(0)