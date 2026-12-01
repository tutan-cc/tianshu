extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/cars/Classic Car_9.fbx") as PackedScene
	var n: Node3D = ps.instantiate()
	get_root().add_child(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		print("[mesh] ", mi.name, " mat=", mat.resource_name if mat else "-", " color=", mat.albedo_color if mat else "-", " aabb=", mi.get_aabb().size)
	quit(0)