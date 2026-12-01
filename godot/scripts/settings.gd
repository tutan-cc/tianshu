extends Control
## 设置：主音量 / 全屏 / 清除存档（写进 GameState 并落盘）

var _vol_label: Label
var _fs_btn: Button
var _confirm_clear := false
var _clear_btn: Button


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)

	var title := Label.new()
	title.text = "设置"
	title.position = Vector2(36, 24)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	var vol_row := HBoxContainer.new()
	vol_row.position = Vector2(36, 110)
	vol_row.add_theme_constant_override("separation", 12)
	add_child(vol_row)
	var vol_t := Label.new()
	vol_t.text = "主音量"
	vol_t.custom_minimum_size = Vector2(110, 0)
	vol_row.add_child(vol_t)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = GameState.volume
	slider.custom_minimum_size = Vector2(320, 0)
	slider.value_changed.connect(_on_volume)
	vol_row.add_child(slider)
	_vol_label = Label.new()
	_vol_label.text = "%d%%" % int(GameState.volume * 100.0)
	vol_row.add_child(_vol_label)

	_fs_btn = Button.new()
	_fs_btn.text = "全屏：%s" % ("开" if GameState.fullscreen else "关")
	_fs_btn.position = Vector2(36, 170)
	_fs_btn.custom_minimum_size = Vector2(200, 40)
	_fs_btn.pressed.connect(_toggle_fullscreen)
	add_child(_fs_btn)

	_clear_btn = Button.new()
	_clear_btn.text = "清除存档"
	_clear_btn.position = Vector2(36, 240)
	_clear_btn.custom_minimum_size = Vector2(200, 40)
	_clear_btn.pressed.connect(_clear_save)
	add_child(_clear_btn)

	var back := Button.new()
	back.text = "返回地图"
	back.position = Vector2(36, 660)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/map2d.tscn"))
	add_child(back)

	_apply_volume(GameState.volume)
	if OS.get_environment("TIANSHU_SETTINGS_TEST") == "1":
		_auto_test()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _apply_volume(v: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.001)))
	AudioServer.set_bus_mute(bus, v <= 0.001)


func _on_volume(v: float) -> void:
	GameState.volume = v
	_vol_label.text = "%d%%" % int(v * 100.0)
	_apply_volume(v)


func _toggle_fullscreen() -> void:
	GameState.fullscreen = not GameState.fullscreen
	_fs_btn.text = "全屏：%s" % ("开" if GameState.fullscreen else "关")
	if GameState.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	SaveSystem.save_game()


func _clear_save() -> void:
	if not _confirm_clear:
		_confirm_clear = true
		_clear_btn.text = "再点一次确认清除"
		return
	SaveSystem.delete_save()
	GameState.reset()
	_confirm_clear = false
	_clear_btn.text = "存档已清除"
	if Toast:
		Toast.notify("存档已清除")


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()


func _auto_test() -> void:
	await get_tree().create_timer(0.1).timeout
	_on_volume(0.5)
	var bus := AudioServer.get_bus_index("Master")
	print("[settings-test] volume=", GameState.volume, " db=", AudioServer.get_bus_volume_db(bus))
	_clear_save()
	print("[settings-test] 第一次点击后按钮=", _clear_btn.text)
	_clear_save()
	print("[settings-test] 第二次点击后按钮=", _clear_btn.text, " 存档存在=", SaveSystem.has_save())
	var ok := absf(GameState.volume - 0.5) < 0.001 and not SaveSystem.has_save()
	print("[settings-test] RESULT = ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
