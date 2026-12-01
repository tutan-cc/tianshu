extends Node3D
## 一次性诊断：打印样板街 GLB 导入后的真实包围盒与变换。
## 用法：godot --headless --path . res://tools/inspect_street.tscn

const MODELS := [
	"street_shop_a", "street_res_a", "street_res_b",
	"street_corner_a", "street_corner_b",
]


func _ready() -> void:
	for nm in MODELS:
		var path := "res://art/models/city/street/%s.glb" % nm
		var ps := load(path) as PackedScene
		if ps == null:
			print("[i] 载入失败 ", path)
			continue
		var inst := ps.instantiate() as Node3D
		print("=== ", nm, " root=", inst.name, " type=", inst.get_class(),
			" tf=", inst.transform)
		var bb := AABB()
		var first := true
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			print("   mi=", mi.name, " parent=", mi.get_parent().name,
				" tf=", mi.transform, " aabb=", mi.get_aabb(), " surfaces=",
				mi.mesh.get_surface_count() if mi.mesh else -1)
			var t := _rel(mi, inst)
			print("      rel=", t, "  rel*aabb=", t * mi.get_aabb())
			var b: AABB = t * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		print("   local merged=", bb, " center=", bb.get_center())
		add_child(inst)
		inst.rotation_degrees.y = -90.0
		print("   after yaw basis=", inst.transform.basis, " rotated=",
			_rot(bb, inst.transform.basis))
		inst.queue_free()
	get_tree().quit(0)


func _rel(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	var guard := 0
	while n != null and n != root and guard < 128:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
		guard += 1
	return t


func _rot(bb: AABB, basis: Basis) -> AABB:
	var out := AABB()
	var first := true
	for i in range(8):
		var c := bb.position + Vector3(
			bb.size.x if (i & 1) != 0 else 0.0,
			bb.size.y if (i & 2) != 0 else 0.0,
			bb.size.z if (i & 4) != 0 else 0.0)
		var p := basis * c
		if first:
			out = AABB(p, Vector3.ZERO)
			first = false
		else:
			out = out.expand(p)
	return out
