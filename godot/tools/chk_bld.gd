extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/city/pool/bld_00.glb") as PackedScene
	if ps == null:
		print("[b] 加载失败"); quit(1); return
	var inst := ps.instantiate()
	get_root().add_child(inst)
	await process_frame
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0)
		print("[b] mesh ", mi.name, " mat=", mat.resource_name if mat else "null", " color=", (mat as StandardMaterial3D).albedo_color if mat is StandardMaterial3D else "-")
	quit(0)