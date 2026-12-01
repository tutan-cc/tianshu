extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/player/hero.fbx") as PackedScene
	var hero: Node3D = ps.instantiate()
	get_root().add_child(hero)
	print("[chk] children of hero: ", hero.get_children().map(func(c): return c.name))
	var aps := hero.find_children("*", "AnimationPlayer", true, false)
	var a := aps[0] as AnimationPlayer
	var clip_name := str(a.get_animation_list()[0])
	var anim := a.get_animation(clip_name)
	print("[chk] animation root_node=", a.root_node, " tracks=", anim.get_track_count())
	var bad := 0
	for i in range(min(6, anim.get_track_count())):
		var path := anim.track_get_path(i)
		var node := a.get_node_or_null(path)
		print("[chk] track ", i, " path=", path, " resolved=", node != null)
		if node == null:
			bad += 1
	# 材质纹理
	for m in hero.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat == null:
			print("[chk] mesh ", mi.name, " material=null")
			continue
		print("[chk] mesh ", mi.name, " mat=", mat.resource_name, " albedo_tex=", mat.albedo_texture != null, " color=", mat.albedo_color)
		break
	quit(0)