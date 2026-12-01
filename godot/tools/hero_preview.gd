extends Node3D

func _ready() -> void:
	var ps := load("res://art/models/player/hero.fbx") as PackedScene
	var hero: Node3D = ps.instantiate()
	add_child(hero)
	hero.rotation_degrees = Vector3(0, 180, 0)
	hero.scale = Vector3(1.6, 1.6, 1.6)
	var ap := hero.find_children("*", "AnimationPlayer", true, false)
	if ap.size() > 0:
		var a := ap[0] as AnimationPlayer
		var clips := a.get_animation_list()
		if clips.size() > 0:
			a.play(str(clips[0]))
			var t := float(OS.get_environment("CLIPT")) if OS.get_environment("CLIPT") != "" else 1.0
			a.seek(t, true)
			print("[clip] ", clips[0], " t=", t, " len=", a.get_animation(str(clips[0])).length)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(1.4, 1.3, 3.2)
	cam.look_at(Vector3(0, 0.95, 0), Vector3.UP)
	cam.fov = 45
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-40, -30, 0)
	light.light_energy = 1.9
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.28, 0.32)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.85)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	await get_tree().create_timer(1.5).timeout
	if OS.get_environment("TIANSHU_SHOT") != "":
		var img: Image = get_viewport().get_texture().get_image()
		print("[shot] err=", img.save_png(OS.get_environment("TIANSHU_SHOT")))
	get_tree().quit()