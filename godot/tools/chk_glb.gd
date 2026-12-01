extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/npc/people.glb") as PackedScene
	if ps == null:
		print("[glb] load fail"); quit(1); return
	var root: Node3D = ps.instantiate()
	get_root().add_child(root)
	await process_frame
	print("[glb] root=", root.name, " children=", root.get_child_count())
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	var skels := root.find_children("*", "Skeleton3D", true, false)
	var aps := root.find_children("*", "AnimationPlayer", true, false)
	print("[glb] meshes=", meshes.size(), " skeletons=", skels.size(), " animplayers=", aps.size())
	for c in root.get_children():
		print("[glb] child: ", c.name, " (", c.get_class(), ") children=", c.get_child_count())
	if aps.size() > 0:
		var a := aps[0] as AnimationPlayer
		print("[glb] clips=", a.get_animation_list())
	if skels.size() > 0:
		var s := skels[0] as Skeleton3D
		print("[glb] bones=", s.get_bone_count(), " b0=", s.get_bone_name(0), " b1=", s.get_bone_name(1))
	var cnt := 0
	for m in meshes:
		var mi := m as MeshInstance3D
		print("[glb] mesh ", mi.name, " aabb=", mi.get_aabb().size, " parent=", mi.get_parent().name)
		cnt += 1
		if cnt >= 8:
			break
	quit(0)