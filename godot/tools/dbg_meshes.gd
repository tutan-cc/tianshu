extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/player/hero.fbx") as PackedScene
	var hero: Node3D = ps.instantiate()
	hero.rotation_degrees = Vector3(-90, 180, 0)
	get_root().add_child(hero)
	var sk := hero.find_children("*", "Skeleton3D", true, false)
	if sk.size() > 0:
		var s := sk[0] as Skeleton3D
		print("[dbg] skel path=", s.get_path(), " scale=", s.global_transform.basis.get_scale())
	for m in hero.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.get_aabb()
		var gs := mi.global_transform.basis.get_scale()
		var parent := mi.get_parent()
		var skel_path := ""
		if mi.skeleton != NodePath():
			skel_path = str(mi.skeleton)
		print("[dbg] mesh=", mi.name, " aabb=", b.size, " gscale=", gs, " parent=", parent.name if parent else "-", " skel=", skel_path)
	quit(0)