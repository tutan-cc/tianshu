extends Control
## 交互点测：真的去 emit 按钮的 pressed 信号，把装备页走一遍并逐步截图。
## 用法：TIANSHU_SHOT_DIR=D:\tmp\click  godot --path . res://tools/rpg_clickthrough.tscn
## 覆盖：点道具=直接穿戴 → 卡里卸下 → 切分类 → 使用消耗品 → 悬停提示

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

	# 1) 点一个可装备且未装备的物品：应当立刻穿到身上
	var target := ""
	var idx := 0
	var entries := RPG.entries_in("all")
	for i in entries.size():
		var id := str(entries[i].get("id", ""))
		if str(RPGData.item(id).get("slot", "")) != "" and not RPG.is_equipped(id):
			target = id
			idx = i
			break
	print("[click] 目标物品=", target, " index=", idx)
	var tiles := _tiles(view)
	if idx < tiles.size():
		await _press(tiles[idx])
	print("[click] 点击后 equipped=", RPG.is_equipped(target), " equipment=", RPG.equipment,
		" 体能=", RPG.stat_total("phy"))
	await _shot("02_wear_on_click")

	# 2) 卡片上应该出现「卸下」
	var off := _card_button(view, "卸下")
	if off != null:
		await _press(off)
	print("[click] 卸下后 equipped=", RPG.is_equipped(target), " equipment=", RPG.equipment)
	await _shot("03_unequip")

	# 3) 切消耗品页签
	var tab := _tab_button(view, "消耗品")
	if tab != null:
		await _press(tab)
	await _shot("04_tab_consumable")

	# 4) 点第一个消耗品（只弹卡，不自动用），再按「使用」
	var ctiles := _tiles(view)
	if ctiles.size() > 0:
		await _press(ctiles[0])
	await _shot("05_select_consumable")
	var use_btn := _card_button(view, "使用")
	if use_btn != null:
		await _press(use_btn)
	await _shot("06_used")

	# 5) 回全部页签：逐格悬停，卡片不许压住被悬停的那一格
	var all_tab := _tab_button(view, "全部")
	if all_tab != null:
		await _press(all_tab)
	var card := _find_card(view)
	var bad := 0
	var total := 0
	for t in _tiles(view):
		var b := t as Button
		total += 1
		b.mouse_entered.emit()
		await get_tree().process_frame
		if card != null and card.visible and card.get_global_rect().intersects(b.get_global_rect()):
			bad += 1
			print("[click] 覆盖 tile=", b.get_global_rect(), " card=", card.get_global_rect())
		b.mouse_exited.emit()
	print("[click] 检查 ", total, " 格，覆盖 ", bad)
	await _shot("07_tooltip")

	print("[click] 完成，截图在 ", _dir)
	get_tree().quit()


## 找到道具卡节点（唯一的 z_index=200 PanelContainer）
func _find_card(root: Node) -> PanelContainer:
	for c in _all(root):
		if c is PanelContainer and (c as PanelContainer).z_index == 200:
			return c
	return null


# ---------------------------------------------------------------- 工具

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _press(btn: Button) -> void:
	btn.pressed.emit()
	await get_tree().process_frame
	await get_tree().create_timer(0.15).timeout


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
			if (c as Button).global_position.y > 190.0 and (c as Button).global_position.y < 640.0:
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
