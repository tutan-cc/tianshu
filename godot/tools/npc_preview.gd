extends Node3D

func _ready() -> void:
	var ps := load("res://art/models/npc/people.glb") as PackedScene
	var inst: Node3D = ps.instantiate()
	add_child(inst)
	var persons: Array = []
	var seen := {}
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var par := (m as Node).get_parent()
		if par != null and par != inst and not seen.has(par):
			seen[par] = true
			persons.append(par)
	var idx := int(OS.get_environment("PERSON")) if OS.get_environment("PERSON") != "" else 0
	for i in range(persons.size()):
		(persons[i] as Node3D).visible = (i == idx)
	# 测量可见人物
	var bb := AABB()
	var first := true
	for m in (persons[idx] as Node).find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	print("[pv] person=", idx, " name=", (persons[idx] as Node).name, " bb=", bb.size, " pos=", bb.position)
	var s := 1.72 / maxf(bb.size.y, 0.001)
	# 用相机直接对准人物包围盒中心
	var center := bb.get_center()
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = center + Vector3(0.9, 0.15, 1.6)
	cam.look_at(center, Vector3.UP)
	cam.fov = 45
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-42, -35, 0)
	light.light_energy = 1.9
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.26, 0.29, 0.33)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.85)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	await get_tree().create_timer(1.6).timeout
	if OS.get_environment("TIANSHU_SHOT") != "":
		print("[shot] err=", get_viewport().get_texture().get_image().save_png(OS.get_environment("TIANSHU_SHOT")))
	get_tree().quit()