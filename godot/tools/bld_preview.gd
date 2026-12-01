extends Node3D

func _ready() -> void:
	var name := OS.get_environment("BLD")
	if name == "":
		name = "bld_15"
	var ps := load("res://art/models/city/pool/%s.glb" % name) as PackedScene
	if ps == null:
		print("[pv] 加载失败 ", name); get_tree().quit(1); return
	var inst: Node3D = ps.instantiate()
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	var bb := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	print("[pv] ", name, " size=", bb.size)
	var cam := Camera3D.new()
	add_child(cam)
	var d := maxf(bb.size.x, bb.size.z) * 1.6 + 6.0
	var h := bb.size.y
	cam.position = Vector3(d * 0.7, h * 1.1 + 3.0, d * 0.9)
	cam.look_at(Vector3(bb.get_center().x, h * 0.45, bb.get_center().z), Vector3.UP)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-40, -35, 0)
	light.light_energy = 1.8
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.57, 0.60)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	await get_tree().create_timer(1.2).timeout
	if OS.get_environment("TIANSHU_SHOT") != "":
		var img: Image = get_viewport().get_texture().get_image()
		print("[pv] shot err=", img.save_png(OS.get_environment("TIANSHU_SHOT")))
	get_tree().quit()