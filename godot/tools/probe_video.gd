extends SceneTree

func _initialize() -> void:
	print("[cls] VideoStreamWebm exists = ", ClassDB.class_exists("VideoStreamWebm"))
	print("[cls] VideoStreamTheora exists = ", ClassDB.class_exists("VideoStreamTheora"))
	var found: Array = []
	for c in ClassDB.get_class_list():
		var s := str(c)
		if s.find("VideoStream") >= 0 or s.find("Video") == 0:
			found.append(s)
	print("[cls] video classes = ", found)
	quit(0)