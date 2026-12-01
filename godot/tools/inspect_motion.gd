extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/player/hero.fbx") as PackedScene
	var hero: Node3D = ps.instantiate()
	hero.rotation_degrees = Vector3(-90, 180, 0)
	get_root().add_child(hero)
	var aps := hero.find_children("*", "AnimationPlayer", true, false)
	var ap := aps[0] as AnimationPlayer
	var clip := ap.get_animation_list()[0]
	ap.play(clip)
	for t in [0.0, 1.2, 2.4, 3.6, 4.8]:
		ap.seek(t, true)
		await process_frame
		await process_frame
		var bb := _aabb(hero)
		print("[drift] t=%.1f center=%s size=%s" % [t, str(bb.get_center()), str(bb.size)])
	quit(0)


func _aabb(n: Node3D) -> AABB:
	var bb := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return bb