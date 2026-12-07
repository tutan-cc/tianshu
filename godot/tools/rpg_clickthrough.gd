extends Control
## 交互点测：真的去 emit 按钮的 pressed 信号，把装备页走一遍并逐步截图。
## 用法：TIANSHU_SHOT_DIR=D:\tmp\click  godot --path . res://tools/rpg_clickthrough.tscn
## 覆盖：点道具弹卡 → 装备 → 切分类 → 使用消耗品 → 卸下 → 悬停提示

var _dir := ""


func _ready() -> void:
	_dir = OS.get_environment("TIANSHU_SHOT_DIR")
	if _dir == "":
		_dir = "user://clickthrough"
	DirAccess.make_dir_recursive_absolute(_dir)

	var view: Control = preload("res://scenes/character.tscn").instantiate()
	add_child(view)
	await _wait(0.5)
	await _shot("01_open")

	# 1) 点一个“可装备且当前未装备”的格子
	var idx := 0
	var guard := 0
	while guard < 40:
		guard += 1
		var tiles := _tiles(view)
		if idx >= tiles.size():
			break
		await _press(tiles[idx])
		if _card_button(view, "装备") != null:
			break
		idx += 1
	await _shot("02_select")

	# 2) 装备它
	print("[click] 装备前 equipment=", RPG.equipment, " 体能=", RPG.stat_total("phy"))
	var equip_btn := _card_button(view, "装备")
	if equip_btn != null:
		await _press(equip_btn)
	print("[click] 装备后 equipment=", RPG.equipment, " 体能=", RPG.stat_total("phy"))
	await _shot("03_equipped")

	# 3) 切到消耗品分类
	var tab := _tab_button(view, "消耗品")
	if tab != null:
		await _press(tab)
	await _shot("04_tab_consumable")

	# 4) 打开第一个消耗品并使用
	var ctiles := _tiles(view)
	if ctiles.size() > 0:
		await _press(ctiles[0])
	await _shot("05_select_consumable")
	var use_btn := _card_button(view, "使用")
	if use_btn != null:
		await _press(use_btn)
	await _shot("06_used")

	# 5) 回全部页签，找到带“卸下”的那件并卸下
	var all_tab := _tab_button(view, "全部")
	if all_tab != null:
		await _press(all_tab)
	var j := 0
	guard = 0
	while guard < 40:
		guard += 1
		var tiles2 := _tiles(view)
		if j >= tiles2.size():
			break
		await _press(tiles2[j])
		if _card_button(view, "卸下") != null:
			break
		j += 1
	var off_btn := _card_button(view, "卸下")
	if off_btn != null:
		await _press(off_btn)
	print("[click] 卸下后 equipment=", RPG.equipment, " 体能=", RPG.stat_total("phy"))
	await _shot("07_unequipped")

	# 6) 关掉卡片，再悬停一格看提示态（没有按钮）
	var close_btn := _card_button(view, "关闭")
	if close_btn != null:
		await _press(close_btn)
	var hs := _tiles(view)
	if hs.size() > 3:
		var hb := hs[3] as Button
		Input.warp_mouse(hb.get_global_rect().position + hb.size * 0.5)
		await _wait(0.15)
		hb.mouse_entered.emit()
		await _wait(0.25)
	await _shot("08_tooltip")

	print("[click] 完成，截图在 ", _dir)
	get_tree().quit()


# ---------------------------------------------------------------- 工具

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _press(btn: Button) -> void:
	btn.pressed.emit()
	await get_tree().process_frame
	await get_tree().create_timer(0.12).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _dir.path_join(name + ".png")
	var err := img.save_png(path)
	print("[click] shot ", name, " err=", err)


func _tiles(root: Node) -> Array:
	var grid := _find_grid(root)
	var out: Array = []
	if grid == null:
		return out
	for c in grid.get_children():
		if c is Button and (c as Button).is_visible_in_tree():
			out.append(c)
	return out


func _find_grid(n: Node) -> GridContainer:
	for c in n.get_children():
		if c is GridContainer:
			return c
		var r := _find_grid(c)
		if r != null:
			return r
	return null


## 道具卡里的按钮（排除顶栏同名页签）
func _card_button(root: Node, text: String) -> Button:
	for c in _all(root):
		if c is Button and str((c as Button).text) == text and (c as Button).is_visible_in_tree():
			if (c as Button).global_position.y > 80.0 and (c as Button).global_position.y < 640.0:
				return c
	return null


## 分类页签
func _tab_button(root: Node, text: String) -> Button:
	for c in _all(root):
		if c is Button and str((c as Button).text) == text and (c as Button).is_visible_in_tree():
			if (c as Button).global_position.y > 80.0 and (c as Button).global_position.y < 190.0:
				return c
	return null


func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
