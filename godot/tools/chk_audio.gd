extends SceneTree

func _init() -> void:
	var dir := DirAccess.open("res://art/audio/bf")
	var names: Array = []
	for f in dir.get_files():
		if f.ends_with(".mp3"):
			names.append(f)
	names.sort()
	var missing := 0
	for n in names:
		var path := "res://art/audio/bf/" + str(n)
		var s := load(path) as AudioStream
		if s == null:
			missing += 1
			print("[audio] 缺失 ", n)
	print("[audio] 共 ", names.size(), " 个，缺失 ", missing)
	quit(0)