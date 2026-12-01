extends SceneTree

func _init() -> void:
	var ps := load("res://art/models/player/hero.fbx") as PackedScene
	var hero: Node3D = ps.instantiate()
	get_root().add_child(hero)
	var aps := hero.find_children("*", "AnimationPlayer", true, false)
	var a := aps[0] as AnimationPlayer
	var sk := (hero.find_children("*", "Skeleton3D", true, false)[0]) as Skeleton3D
	var idx := sk.find_bone("L_Clavicle")
	print("[chk2] bone idx=", idx)
	a.play(str(a.get_animation_list()[0]))
	a.seek(0.0, true)
	await process_frame
	print("[chk2] t0 pose=", sk.get_bone_pose_rotation(idx) if idx >= 0 else "n/a")
	a.seek(2.5, true)
	await process_frame
	print("[chk2] t2.5 pose=", sk.get_bone_pose_rotation(idx) if idx >= 0 else "n/a")
	# 贴图实际颜色
	var mat := (hero.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_active_material(0) as StandardMaterial3D
	if mat and mat.albedo_texture:
		var img := mat.albedo_texture.get_image()
		if img:
			print("[chk2] tex size=", img.get_size(), " fmt=", img.get_format())
			var acc := Vector3.ZERO
			var n := 0
			for y in range(0, img.get_height(), 16):
				for x in range(0, img.get_width(), 16):
					var c := img.get_pixel(x, y)
					acc += Vector3(c.r, c.g, c.b)
					n += 1
			print("[chk2] avg color=", acc / float(max(n, 1)))
	quit(0)