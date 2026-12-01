extends Control
## 临时：验证 ogv 是否能在 Godot 里正常出画

func _ready() -> void:
	var path := OS.get_environment("TIANSHU_VIDEO")
	if path == "":
		path = "res://assets/video/office_night.ogv"
	var stream := load(path)
	print("[vidtest] path=", path, " loaded=", stream != null)
	if stream == null:
		get_tree().quit(1)
		return
	var vp := VideoStreamPlayer.new()
	vp.stream = stream
	vp.expand = true
	vp.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(vp)
	vp.play()
	await get_tree().create_timer(3.0).timeout
	var img := get_viewport().get_texture().get_image()
	var out := OS.get_environment("TIANSHU_SHOT")
	if out == "":
		out = "user://vidtest.png"
	var err := img.save_png(out)
	print("[vidtest] shot=", out, " err=", err, " playing=", vp.is_playing())
	get_tree().quit()