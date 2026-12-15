extends Control
## 联系人页交互点测：真的去 emit 按钮的 pressed，把「列表 → 对话 → 回话 → 返回」走一遍并逐步截图。
## 用法：TIANSHU_SHOT_DIR=D:\tmp\c  godot --path . res://tools/contacts_clickthrough.tscn

var _dir := ""


func _ready() -> void:
	_dir = OS.get_environment("TIANSHU_SHOT_DIR")
	if _dir == "":
		_dir = "user://contacts-click"
	DirAccess.make_dir_recursive_absolute(_dir)
	Contacts.reset()

	var view: Control = preload("res://scenes/contacts.tscn").instantiate()
	add_child(view)
	await _wait(0.5)
	await _shot("01_list")

	# 1) 点第一行（芳姐，有 1 条未读）
	var rows: VBoxContainer = view.get("_rows")
	var first := rows.get_child(0) as Button
	await _press(first)
	print("[cclick] 打开=", view.get("_open_id"), " 未读=", Contacts.unread(str(view.get("_open_id"))),
		" 消息数=", Contacts.messages(str(view.get("_open_id"))).size())
	await _shot("02_chat")

	# 2) 选第一个话题：我的消息立刻出现，随后对方“正在输入”再逐条回
	var reply_box: VBoxContainer = view.get("_reply_box")
	var reply := reply_box.get_child(0) as Button
	await _press(reply)
	await _wait(0.3)
	await _shot("03_sent_typing")
	await _wait(3.0)
	var id := str(view.get("_open_id"))
	print("[cclick] 回话后 消息数=", Contacts.messages(id).size(), " 可选话题=", Contacts.replies(id).size(),
		" 未读=", Contacts.unread(id))
	await _shot("04_replied")

	# 3) 自由输入：往输入框里打字并回车发送
	var input: LineEdit = view.get("_input")
	input.text = "对了，空调好像有点问题"
	input.text_submitted.emit(input.text)
	await _wait(0.4)
	await _shot("05_free_typing")
	await _wait(3.2)
	print("[cclick] 自由输入后 消息数=", Contacts.messages(id).size(), " 输入框已清空=", input.text == "",
		" 羁绊=", Contacts.bond_of(id))
	await _shot("06_free_replied")

	# 4) 返回列表：预览应变成最后一条回复，未读清零
	var back: Button = view.get("_back_btn")
	await _press(back)
	await _shot("07_back")
	print("[cclick] 返回后 open_id='", view.get("_open_id"), "' 总未读=", Contacts.total_unread())

	# 5) 协程安全：对方正在输入时立刻切到另一个联系人。
	#    旧实现会在协程醒来时对已释放的“正在输入”气泡 remove_child，报错并把回复加进错误的对话。
	var rows2: VBoxContainer = view.get("_rows")
	(rows2.get_child(0) as Button).pressed.emit()   # 打开芳姐
	await _wait(0.2)
	var input2: LineEdit = view.get("_input")
	input2.text = "门锁有点松了"
	input2.text_submitted.emit(input2.text)
	await _wait(0.25)                               # 此刻“正在输入”气泡已出现，协程在等 TYPING_DELAY
	(view.get("_back_btn") as Button).pressed.emit()
	(view.get("_rows") as VBoxContainer).get_child(1).pressed.emit()   # 立刻打开苏晚晴
	await _wait(2.2)
	var chat_box: VBoxContainer = view.get("_chat_box")
	print("[cclick] 切走后 当前打开=", view.get("_open_id"), " 芳姐 pending=", Contacts.has_pending("fang"),
		" 芳姐消息数=", Contacts.messages("fang").size(), " 苏晚晴气泡节点数=", chat_box.get_child_count())
	await _shot("08_switch_mid_typing")
	((view.get("_rows") as VBoxContainer).get_child(0) as Button).pressed.emit()   # 回到芳姐：剩下的回复继续送达
	await _wait(4.0)
	print("[cclick] 回到芳姐后 pending=", Contacts.has_pending("fang"), " 消息数=", Contacts.messages("fang").size())
	await _shot("09_resumed")

	print("[cclick] 完成，截图在 ", _dir)
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _press(btn: Button) -> void:
	btn.pressed.emit()
	await get_tree().process_frame
	await get_tree().create_timer(0.15).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(_dir.path_join(name + ".png"))
	print("[cclick] shot ", name, " err=", err)
