extends SceneTree

func _init() -> void:
	var path := "res://art/models/player/hero.fbx"
	var ps := load(path) as PackedScene
	if ps == null:
		print("[fbx] load failed")
		quit(1)
		return
	var root := ps.instantiate()
	print("[fbx] root=", root.name, " type=", root.get_class(), " children=", root.get_child_count())
	var n_mesh := 0
	var n_skel := 0
	var n_anim := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			n_mesh += 1
		if n is Skeleton3D:
			n_skel += 1
			print("[fbx] skeleton bones=", (n as Skeleton3D).get_bone_count())
		if n is AnimationPlayer:
			n_anim += 1
			var ap := n as AnimationPlayer
			var names := ap.get_animation_list()
			print("[fbx] animplayer node=", n.name, " clips=", names.size())
			for a in names:
				var anim := ap.get_animation(a)
				print("[fbx]   clip=", a, " len=", anim.length, " tracks=", anim.get_track_count())
	print("[fbx] meshes=", n_mesh, " skeletons=", n_skel, " animplayers=", n_anim)
	# 尺寸
	var mi := root.find_children("*", "MeshInstance3D", true, false)
	if mi.size() > 0:
		var m: MeshInstance3D = mi[0]
		print("[fbx] first mesh=", m.name, " aabb=", m.get_aabb())
	quit(0)