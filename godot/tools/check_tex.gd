extends SceneTree
func _initialize() -> void:
	for n in ["asphalt","paving","brick","stone","glass","grass","roof","concrete"]:
		var p := "res://art/textures/%s.png" % n
		var ok := ResourceLoader.exists(p)
		var t = load(p) if ok else null
		var sz := ""
		if t is Texture2D:
			sz = "%dx%d" % [(t as Texture2D).get_width(), (t as Texture2D).get_height()]
		print("[tex] %s exists=%s %s" % [n, str(ok), sz])
	quit(0)