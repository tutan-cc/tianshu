extends Control
## 联系人页：手机通讯录式列表 → 点进去看对话。
## 数据与状态都在 Contacts（autoload）里，这里只负责画和转发操作。

const NavBar := preload("res://scripts/nav_bar.gd")

const C_PANEL := Color("#0d1d2af5")
const C_BORDER := Color("#375063")
const C_TEXT := Color(0.91, 0.93, 0.95)
const C_MUTED := Color("#b5c8d5")
const C_DIM := Color("#91aaba")
const C_ROW_HOVER := Color("#1a394c")
const C_BUBBLE_THEM := Color(0.135, 0.150, 0.175)
const C_BUBBLE_ME := Color("#17534f")
const C_BADGE := Color(0.93, 0.33, 0.30)
## 头像缺失时的底色，按联系人顺序轮换
const C_FALLBACK := [Color(0.45, 0.52, 0.62), Color(0.56, 0.47, 0.42), Color(0.42, 0.53, 0.47), Color(0.55, 0.44, 0.55)]

const PANEL_POS := Vector2(400, 84)
const PANEL_SIZE := Vector2(480, 620)
const ROW_H := 76
const BUBBLE_FONT := 15
const BUBBLE_MAX := 300.0
const TYPING_DELAY := 0.9
const REPLY_GAP := 0.7

var _list_view: Control
var _chat_view: Control
var _rows: VBoxContainer
var _back_btn: Button
var _chat_avatar: Control
var _chat_name: Label
var _chat_role: Label
var _chat_bond: Label
var _chat_scroll: ScrollContainer
var _chat_box: VBoxContainer
var _reply_box: VBoxContainer
var _input: LineEdit
var _send_btn: Button
var _drafts := {}
var _unread_only := false
var _unread_button: Button
var _open_id := ""
var _typing := false
## 每次开始送达 +1；协程醒来发现 run 变了就说明对话已切换/关闭，直接退出
var _deliver_run := 0
## 对话区当前画出来的消息条数：对方主动发来的消息靠它触发重画
var _shown_count := -1
## 话题按钮的三态样式（只读，共享）
static var _reply_styles: Dictionary = {}


# ---------------------------------------------------------------- 生命周期

func _ready() -> void:
	_build_base()
	_build_panel()
	Contacts.changed.connect(_on_contacts_changed)
	_show_list()
	if OS.get_environment("TIANSHU_CONTACTS_TEST") == "1":
		_auto_test()
		return
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _exit_tree() -> void:
	_deliver_run += 1
	if Contacts.viewing_id == _open_id:
		Contacts.viewing_id = ""


## Esc：对话开着就退回列表
func _unhandled_input(event: InputEvent) -> void:
	if _open_id != "" and event.is_action_pressed("ui_cancel"):
		_close_chat()
		get_viewport().set_input_as_handled()


func _build_base() -> void:
	add_child(preload("res://scripts/panel_sky.gd").new(Color("#7dcbe9")))

	var nav := NavBar.new()
	nav.current = "联系人"
	nav.tab_pressed.connect(_on_nav)
	add_child(nav)

	var mark := _mk_label(self, "天枢 · TIANSHU", Vector2(940, 636), Vector2(300, 40), 26, Color(1, 1, 1, 0.06))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_nav(tab: String, scene: String) -> void:
	if tab == "联系人":
		return
	if scene != "":
		SaveSystem.save_game()   # 离开页面时把这一页的改动落盘，自动存档才跟得上
		get_tree().change_scene_to_file(scene)
		return
	Toast.notify("「%s」还没接入这个分支" % tab)


func _build_panel() -> void:
	var panel := Panel.new()
	panel.position = PANEL_POS
	panel.size = PANEL_SIZE
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL
	sb.set_corner_radius_all(12)
	sb.shadow_size = 14
	sb.shadow_color = Color("#00000055")
	sb.set_border_width_all(1)
	sb.border_color = C_BORDER
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)

	_list_view = Control.new()
	_list_view.size = PANEL_SIZE
	_list_view.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(_list_view)

	_chat_view = Control.new()
	_chat_view.size = PANEL_SIZE
	_chat_view.mouse_filter = Control.MOUSE_FILTER_PASS
	_chat_view.visible = false
	panel.add_child(_chat_view)

	_build_list()
	_build_chat()


# ---------------------------------------------------------------- 列表

func _build_list() -> void:
	var title := _mk_label(_list_view, "联系人", Vector2(0, 14), Vector2(PANEL_SIZE.x, 28), 19, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unread_button = Button.new()
	_unread_button.flat = true
	_unread_button.add_theme_color_override("font_color", Color("#81dece"))
	_unread_button.position = Vector2(PANEL_SIZE.x - 126, 10)
	_unread_button.size = Vector2(116, 34)
	_unread_button.add_theme_font_size_override("font_size", 13)
	_unread_button.pressed.connect(func():
		_unread_only = not _unread_only
		(_rows.get_parent() as ScrollContainer).scroll_vertical = 0
		_render_rows()
	)
	_list_view.add_child(_unread_button)

	var rule := ColorRect.new()
	rule.color = Color(0.36, 0.38, 0.42)
	rule.position = Vector2(0, 52)
	rule.size = Vector2(PANEL_SIZE.x, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_view.add_child(rule)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0, 54)
	scroll.size = Vector2(PANEL_SIZE.x, PANEL_SIZE.y - 54)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scrollbar(scroll.get_v_scroll_bar())
	_list_view.add_child(scroll)

	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 0)
	scroll.add_child(_rows)


func _render_rows() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var total := 0
	for id in Contacts.ids():
		var count := Contacts.unread(str(id))
		total += count
		if not _unread_only or count > 0:
			_rows.add_child(_make_row(str(id)))
	_unread_button.text = "显示全部" if _unread_only else "未读消息 · %d" % total
	if _unread_only and total == 0:
		var empty := Label.new()
		empty.text = "消息已全部读完"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 100
		empty.add_theme_color_override("font_color", C_MUTED)
		_rows.add_child(empty)


func _make_row(id: String) -> Button:
	var info: Dictionary = Contacts.info(id)
	var last: Dictionary = Contacts.last_message(id)
	var count := Contacts.unread(id)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(PANEL_SIZE.x, ROW_H)
	btn.size = Vector2(PANEL_SIZE.x, ROW_H)
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_row(btn)

	_avatar(btn, Vector2(16, 12), 52, id)
	_mk_label(btn, str(info.get("n", id)), Vector2(84, 13), Vector2(280, 22), 16, C_TEXT)
	# 预览宽度收到时间文字之前（时间从 x=376 开始），长消息省略号不会压到时间上
	var preview := _mk_label(btn, str(last.get("t", "")), Vector2(84, 40), Vector2(284, 18), 12, C_MUTED)
	if _drafts.has(id):
		preview.text = "[草稿] " + str(_drafts[id])
		preview.add_theme_color_override("font_color", Color("#e0ba78"))
	preview.clip_text = true
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mk_label(btn, str(last.get("time", "")), Vector2(376, 15), Vector2(88, 16), 10, C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	if count > 0:
		var stripe := ColorRect.new()
		stripe.position = Vector2(1, 16)
		stripe.size = Vector2(3, ROW_H - 32)
		stripe.color = Color("#68d6c1")
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(stripe)
		_badge(btn, Vector2(440, 42), count)

	var sep := ColorRect.new()
	sep.color = Color(0.12, 0.13, 0.15)
	sep.position = Vector2(84, ROW_H - 1)
	sep.size = Vector2(PANEL_SIZE.x - 84, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(sep)

	btn.pressed.connect(_open_chat.bind(id))
	return btn


func _style_row(btn: Button) -> void:
	var empty := StyleBoxEmpty.new()
	var hover := StyleBoxFlat.new()
	hover.bg_color = C_ROW_HOVER
	var press := StyleBoxFlat.new()
	press.bg_color = Color(0.130, 0.142, 0.168)
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", press)
	btn.add_theme_stylebox_override("focus", empty)


# ---------------------------------------------------------------- 对话

func _build_chat() -> void:
	# 纵向三段：头部（固定）/ 消息（吃掉剩余高度）/ 话题区（按内容自适应）
	var root := VBoxContainer.new()
	root.size = PANEL_SIZE
	root.add_theme_constant_override("separation", 0)
	_chat_view.add_child(root)

	var header := Control.new()
	header.custom_minimum_size = Vector2(PANEL_SIZE.x, 62)
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(header)

	_back_btn = Button.new()
	_back_btn.text = "‹ 返回"
	_back_btn.flat = true
	_back_btn.position = Vector2(10, 12)
	_back_btn.size = Vector2(70, 36)
	_back_btn.add_theme_font_size_override("font_size", 15)
	_back_btn.add_theme_color_override("font_color", C_MUTED)
	_back_btn.add_theme_color_override("font_hover_color", C_TEXT)
	_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_btn.pressed.connect(_close_chat)
	header.add_child(_back_btn)

	_chat_avatar = Control.new()
	_chat_avatar.position = Vector2(84, 10)
	_chat_avatar.size = Vector2(40, 40)
	_chat_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_chat_avatar)

	_chat_name = _mk_label(header, "", Vector2(134, 9), Vector2(220, 22), 16, C_TEXT)
	_chat_role = _mk_label(header, "", Vector2(134, 31), Vector2(220, 16), 11, C_MUTED)
	_chat_bond = _mk_label(header, "", Vector2(340, 18), Vector2(124, 18), 11, C_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)

	var rule := ColorRect.new()
	rule.color = Color(0.36, 0.38, 0.42)
	rule.position = Vector2(0, 60)
	rule.size = Vector2(PANEL_SIZE.x, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(rule)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scrollbar(_chat_scroll.get_v_scroll_bar())
	root.add_child(_chat_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_chat_scroll.add_child(margin)

	_chat_box = VBoxContainer.new()
	_chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_box.add_theme_constant_override("separation", 10)
	margin.add_child(_chat_box)

	var reply_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.062, 0.068, 0.080)
	sb.border_width_top = 1
	sb.border_color = C_BORDER
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	reply_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(reply_panel)

	# PanelContainer 会让每个子节点都撑满整块区域，所以里面只放一列，再由这一列排话题与输入框
	var reply_col := VBoxContainer.new()
	reply_col.add_theme_constant_override("separation", 8)
	reply_panel.add_child(reply_col)

	_reply_box = VBoxContainer.new()
	_reply_box.add_theme_constant_override("separation", 6)
	reply_col.add_child(_reply_box)

	# 自由输入：回车或点「发送」都走同一条路
	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 8)
	reply_col.add_child(input_row)

	_input = LineEdit.new()
	_input.placeholder_text = "说点什么…"
	_input.max_length = Contacts.MAX_FREE_LEN
	_input.custom_minimum_size = Vector2(0, 34)
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.add_theme_font_size_override("font_size", 14)
	_input.add_theme_color_override("font_color", C_TEXT)
	_input.add_theme_color_override("font_placeholder_color", C_DIM)
	_input.add_theme_color_override("caret_color", C_TEXT)
	var in_sb := StyleBoxFlat.new()
	in_sb.bg_color = Color(0.100, 0.108, 0.126)
	in_sb.set_corner_radius_all(4)
	in_sb.set_border_width_all(1)
	in_sb.border_color = Color(0.205, 0.222, 0.255)
	in_sb.content_margin_left = 12
	in_sb.content_margin_right = 12
	_input.add_theme_stylebox_override("normal", in_sb)
	var in_focus := in_sb.duplicate() as StyleBoxFlat
	in_focus.border_color = Color(0.42, 0.47, 0.54)
	_input.add_theme_stylebox_override("focus", in_focus)
	_input.text_submitted.connect(_on_send_text)
	input_row.add_child(_input)

	_send_btn = _reply_button("发送", -1)
	_send_btn.custom_minimum_size = Vector2(72, 34)
	_send_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_send_btn.pressed.connect(func(): _on_send_text(_input.text))
	input_row.add_child(_send_btn)


## 滚动条换成暗色细条（Godot 默认的浅灰条在暗色界面里太跳）
func _style_scrollbar(bar: VScrollBar) -> void:
	if bar == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	bar.add_theme_stylebox_override("scroll", track)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.32, 0.34, 0.38, 0.55)
	grab.set_corner_radius_all(3)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	bar.add_theme_stylebox_override("grabber", grab)
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(0.45, 0.48, 0.53, 0.75)
	bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	bar.add_theme_stylebox_override("grabber_pressed", grab_hi)


func _open_chat(id: String) -> void:
	if not Contacts.state.has(id):
		return
	_cancel_delivery()
	_store_draft()
	_open_id = id
	_input.text = str(_drafts.get(id, ""))
	_input.caret_column = _input.text.length()
	Contacts.viewing_id = id
	Contacts.mark_read(id)   # 打开即已读；changed 会在下面统一重画
	var info: Dictionary = Contacts.info(id)
	for c in _chat_avatar.get_children():
		_chat_avatar.remove_child(c)
		c.queue_free()
	_avatar(_chat_avatar, Vector2.ZERO, 40, id)
	_chat_name.text = str(info.get("n", id))
	_chat_role.text = str(info.get("r", ""))
	_update_bond()
	_rebuild_chat()
	_render_replies()
	_list_view.visible = false
	_chat_view.visible = true
	if _input != null:
		_input.grab_focus.call_deferred()
	if Contacts.has_pending(id):
		_deliver_pending()


func _store_draft() -> void:
	if _open_id == "":
		return
	if _input.text.strip_edges().is_empty() or not Contacts.state.has(_open_id):
		_drafts.erase(_open_id)
	else:
		_drafts[_open_id] = _input.text


func _close_chat() -> void:
	_store_draft()
	_input.clear()
	_cancel_delivery()
	_open_id = ""
	Contacts.viewing_id = ""
	if _input != null:
		_input.release_focus()
	_chat_view.visible = false
	_list_view.visible = true
	_render_rows()


## 作废正在进行的“正在输入”协程。tip 气泡此刻还挂在 _chat_box 里，必须当场清掉：
## 否则下一次 _rebuild_chat 会把它一起删掉，协程醒来再 remove_child 就踩到已释放节点。
func _cancel_delivery() -> void:
	_deliver_run += 1
	_typing = false
	if _chat_box == null:
		return
	for c in _chat_box.get_children():
		if c.has_meta("typing_tip"):
			_chat_box.remove_child(c)
			c.queue_free()


func _update_bond() -> void:
	if _open_id == "":
		return
	var bond_id := str(Contacts.info(_open_id).get("bond", _open_id))
	var v := int(GameState.bonds.get(bond_id, 0))
	_chat_bond.text = "羁绊 %d" % v


func _rebuild_chat() -> void:
	for c in _chat_box.get_children():
		_chat_box.remove_child(c)
		c.queue_free()
	var msgs: Array = Contacts.messages(_open_id)
	var last_time := ""
	for m in msgs:
		var t := str(m.get("time", ""))
		if t != "" and t != last_time:
			last_time = t
			_chat_box.add_child(_time_label(t))
		_chat_box.add_child(_bubble(m))
	_shown_count = msgs.size()
	_scroll_to_bottom()


func _time_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", C_DIM)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 气泡：先按文字实际宽度定气泡宽度，超出上限再换行——这样短句贴边、长句折行
func _bubble(m: Dictionary) -> Control:
	var mine := str(m.get("from", Contacts.FROM_THEM)) == Contacts.FROM_ME
	var text := str(m.get("t", ""))

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", BUBBLE_FONT)
	# 用这个 Label 实际会用的主题字体来量宽度（主题给 Label 配了专用字体时才不会量错）
	var font := lbl.get_theme_font(&"font")
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT).x
	var inner := clampf(text_w, 20.0, BUBBLE_MAX - 28.0)

	lbl.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98) if mine else C_TEXT)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(inner, 0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BUBBLE_ME if mine else C_BUBBLE_THEM
	sb.set_corner_radius_all(12)
	if mine:
		sb.corner_radius_top_right = 3
	else:
		sb.corner_radius_top_left = 3
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9

	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", sb)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END if mine else BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bubble)
	return row


func _typing_bubble() -> Control:
	var lbl := Label.new()
	lbl.text = "对方正在输入…"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", C_MUTED)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BUBBLE_THEM
	sb.set_corner_radius_all(12)
	sb.corner_radius_top_left = 3
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", sb)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.set_meta("typing_tip", true)
	bubble.add_child(lbl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bubble)
	return row


func _render_replies() -> void:
	for c in _reply_box.get_children():
		_reply_box.remove_child(c)
		c.queue_free()
	if _open_id == "":
		return
	var all := Contacts.topics(_open_id)
	if all.is_empty():
		var hint := Label.new()
		hint.text = "话题聊完了，想到什么直接说"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", C_DIM)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reply_box.add_child(hint)
	else:
		for t in all:
			var idx := int(t["index"])
			var text := str((t["def"] as Dictionary).get("t", ""))
			if bool(t.get("locked", false)):
				var lb := _reply_button("%s  ·  未解锁：%s" % [text, str(t.get("hint", ""))], -1)
				lb.disabled = true
				_reply_box.add_child(lb)
				continue
			var b := _reply_button(text, idx)
			b.disabled = _typing
			_reply_box.add_child(b)
	if _input != null:
		_input.editable = not _typing
	if _send_btn != null:
		_send_btn.disabled = _typing


func _reply_button(text: String, index: int) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.46, 0.49, 0.54))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	# 三态样式是只读常量，只建一次（话题区会频繁重建）
	if _reply_styles.is_empty():
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.118, 0.128, 0.150)
		sb.set_corner_radius_all(4)
		sb.set_border_width_all(1)
		sb.border_color = Color(0.215, 0.235, 0.270)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		var hover := sb.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.160, 0.175, 0.205)
		hover.border_color = Color(0.36, 0.40, 0.46)
		var press := sb.duplicate() as StyleBoxFlat
		press.bg_color = Color(0.090, 0.098, 0.115)
		_reply_styles = { "normal": sb, "hover": hover, "pressed": press }
	b.add_theme_stylebox_override("normal", _reply_styles["normal"])
	b.add_theme_stylebox_override("hover", _reply_styles["hover"])
	b.add_theme_stylebox_override("pressed", _reply_styles["pressed"])
	b.add_theme_stylebox_override("disabled", _reply_styles["normal"])

	b.pressed.connect(_on_reply.bind(index))
	return b


## 自由输入：交给 Contacts 挑回复，流程与话题一致（我的消息立刻出现 → 对方逐条送达）
func _on_send_text(text: String) -> void:
	if _typing or _open_id == "":
		return
	var clean := text.strip_edges()
	if clean == "":
		return
	var id := _open_id
	var res: Dictionary = Contacts.send_free(id, clean)
	if not bool(res.get("ok", false)):
		Toast.notify("这句话太长了，换个说法")
		return
	_drafts.erase(id)
	_input.text = ""
	_input.release_focus()
	_after_my_message(id, int(res.get("bond", 0)))


func _on_reply(index: int) -> void:
	if _typing or _open_id == "" or index < 0:
		return
	var id := _open_id
	var res: Dictionary = Contacts.choose_reply(id, index)
	if not bool(res.get("ok", false)):
		return
	_after_my_message(id, int(res.get("bond", 0)))


func _after_my_message(id: String, bond: int) -> void:
	# 我的消息已经由 Contacts.changed → _on_contacts_changed 重画过了
	_render_replies()
	_update_bond()
	if bond != 0:
		Toast.notify("与 %s 的羁绊 %s%d" % [str(Contacts.info(id).get("n", id)), "+" if bond > 0 else "", bond])
	if Contacts.has_pending(id):
		_deliver_pending()


## 对方回复逐条送达：先出“正在输入”，再一条一条冒出来。
## 每次运行带一个 run 号；await 期间对话被切换/关闭时 run 会变，醒来就直接退出。
func _deliver_pending() -> void:
	if _typing or _open_id == "" or not Contacts.has_pending(_open_id):
		return
	_deliver_run += 1
	var run := _deliver_run
	var id := _open_id
	_typing = true
	_render_replies()
	var tip := _typing_bubble()
	_chat_box.add_child(tip)
	_scroll_to_bottom()
	await get_tree().create_timer(TYPING_DELAY).timeout
	if run != _deliver_run or not is_inside_tree():
		return   # 对话已切换或场景已换：tip 由 _cancel_delivery 清掉了，剩下的留在 pending
	_chat_box.remove_child(tip)
	tip.queue_free()
	while run == _deliver_run and is_inside_tree() and _open_id == id and Contacts.has_pending(id):
		if Contacts.deliver_pending(id, true) == "":
			break
		# deliver_pending 会发 changed，新气泡由 _on_contacts_changed 重画
		await get_tree().create_timer(REPLY_GAP).timeout
	if run != _deliver_run:
		return
	_typing = false
	if is_instance_valid(_input):
		_input.editable = true
		_input.grab_focus.call_deferred()
	if is_inside_tree() and _open_id == id:
		_render_replies()


func _scroll_to_bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_chat_scroll) and _chat_scroll.is_inside_tree():
		_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)


# ---------------------------------------------------------------- 视图切换 / 刷新

func _show_list() -> void:
	_open_id = ""
	_chat_view.visible = false
	_list_view.visible = true
	_render_rows()


func _on_contacts_changed() -> void:
	if _open_id == "":
		_render_rows()
		return
	if not Contacts.state.has(_open_id):
		_close_chat()   # 当前联系人已不存在，不能留着失效会话
		return
	_update_bond()
	# 对方主动发来的消息（push）或剧情脚本直接写入的消息不经过界面流程，这里补一次重画
	if Contacts.messages(_open_id).size() != _shown_count:
		var restart := _typing
		if restart:
			_cancel_delivery()   # 重画会清掉“正在输入”气泡，所以先让旧协程作废
		_rebuild_chat()
		if restart and Contacts.has_pending(_open_id):
			_deliver_pending()


# ---------------------------------------------------------------- 小工具

func _mk_label(parent: Control, text: String, pos: Vector2, sz: Vector2, fs: int = 14,
		color: Color = C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.clip_text = true
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## 圆角头像：有图用图（被父面板的圆角裁掉），没图回退成“底色 + 首字”
func _avatar(parent: Control, pos: Vector2, sz: float, id: String) -> void:
	var info: Dictionary = Contacts.info(id)
	var icon := str(info.get("icon", ""))
	var frame := Panel.new()
	frame.position = pos
	frame.size = Vector2(sz, sz)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.24, 0.26, 0.30)
	if icon != "" and ResourceLoader.exists(icon):
		sb.bg_color = Color(0.13, 0.14, 0.16)
		frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		frame.add_theme_stylebox_override("panel", sb)
		parent.add_child(frame)
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.texture = load(icon) as Texture2D
		tr.position = Vector2(1, 1)
		tr.size = Vector2(sz - 2, sz - 2)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tr)
		return
	var tint: Color = C_FALLBACK[Contacts.order.find(id) % C_FALLBACK.size()]
	sb.bg_color = Color(tint.r * 0.32, tint.g * 0.32, tint.b * 0.32)
	frame.add_theme_stylebox_override("panel", sb)
	parent.add_child(frame)
	_mk_label(frame, str(info.get("n", id)).substr(0, 1), Vector2.ZERO, Vector2(sz, sz), int(sz * 0.42), tint, HORIZONTAL_ALIGNMENT_CENTER)


func _badge(parent: Control, pos: Vector2, count: int) -> void:
	var dot := Panel.new()
	dot.position = pos
	dot.size = Vector2(24, 16)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BADGE
	sb.set_corner_radius_all(8)
	dot.add_theme_stylebox_override("panel", sb)
	parent.add_child(dot)
	_mk_label(dot, str(mini(count, 99)), Vector2.ZERO, dot.size, 10, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- 自检 / 截图

func _auto_test() -> void:
	await get_tree().process_frame
	var ok := true
	print("[contacts-test] loaded=", Contacts.loaded, " contacts=", Contacts.order.size(),
		" total_unread=", Contacts.total_unread())
	if Contacts.order.size() < 6 or not Contacts.loaded:
		ok = false

	Contacts.reset()
	var id := str(Contacts.order[0])
	var msgs_before := Contacts.messages(id).size()
	var unread_before := Contacts.unread(id)
	var bond_key := str(Contacts.info(id).get("bond", id))
	var bond_before := int(GameState.bonds.get(bond_key, 0))

	Contacts.mark_read(id)
	if Contacts.unread(id) != 0:
		ok = false

	var unlocked_before := Contacts.replies(id).size()
	var res: Dictionary = Contacts.choose_reply(id, 0)
	print("[contacts-test] choose_reply ok=", res.get("ok"), " bond=", res.get("bond"),
		" texts=", (res.get("texts", []) as Array).size(), " 可选话题 ", unlocked_before, " -> ", Contacts.replies(id).size())
	if not bool(res.get("ok", false)) or Contacts.messages(id).size() != msgs_before + 1:
		ok = false
	if int(GameState.bonds.get(bond_key, 0)) != bond_before + int(res.get("bond", 0)):
		ok = false
	if Contacts.replies(id).size() != unlocked_before - 1:
		ok = false

	var delivered := 0
	while Contacts.has_pending(id):
		if Contacts.deliver_pending(id, false) != "":
			delivered += 1
	print("[contacts-test] 送达 ", delivered, " 条，未读 ", unread_before, " -> ", Contacts.unread(id),
		" 消息数 ", msgs_before, " -> ", Contacts.messages(id).size())
	if delivered != (res.get("texts", []) as Array).size() or Contacts.unread(id) != delivered:
		ok = false

	# 非法话题索引不应改动任何东西
	var n := Contacts.messages(id).size()
	var bad: Dictionary = Contacts.choose_reply(id, 99)
	if bool(bad.get("ok", false)) or Contacts.messages(id).size() != n:
		ok = false

	# 存档往返 + 脏数据
	var snap: Dictionary = Contacts.to_dict()
	Contacts.reset()
	Contacts.from_dict(snap)
	if Contacts.messages(id).size() != n or Contacts.unread(id) != delivered:
		ok = false
	# 缺 from 的消息按“对方”处理并保留；pending 只收字符串
	var dirty := { id: { "messages": [{ "from": "them", "t": "脏数据", "time": "" }, { "t": "缺 from" }],
		"unread": -5, "replies": [0, 0, 99, -1], "pending": ["待送达", 3],
		"used": ["fang_k0", "不存在的 id", "fang_k0"], "fb_cursor": -3 } }
	Contacts.from_dict(dirty)
	print("[contacts-test] 脏数据后 unread=", Contacts.unread(id), " replies=", Contacts.state[id]["replies"],
		" pending=", Contacts.state[id]["pending"], " used=", Contacts.state[id]["used"],
		" 消息数=", Contacts.messages(id).size())
	if Contacts.unread(id) != 0 or Contacts.messages(id).size() != 2 or (Contacts.state[id]["pending"] as Array).size() != 1:
		ok = false
	if (Contacts.state[id]["used"] as Array) != ["fang_k0"] or int(Contacts.state[id]["fb_cursor"]) != 0:
		ok = false

	# ---- 条件回复库 ----
	print("[contacts-test] bank_loaded=", Contacts.bank_loaded, " 联系人=", Contacts.bank.size())
	if not Contacts.bank_loaded or Contacts.bank.size() < Contacts.order.size():
		ok = false
	for cid in Contacts.order:
		var b: Dictionary = Contacts.bank.get(str(cid), {})
		if (b.get("keys", []) as Array).size() < 8 or (b.get("fallback", []) as Array).size() != 6:
			print("[contacts-test] 回复库不完整: ", cid)
			ok = false

	# 关键词命中：挑一条无条件的关键词条目，验证命中、发消息、羁绊变化
	Contacts.reset()
	GameState.reset()
	var hit_id := ""
	var hit_key := ""
	var hit_bond := 0
	for cid2 in Contacts.order:
		for e in Contacts.bank[str(cid2)]["keys"]:
			if (e.get("when", {}) as Dictionary).is_empty() and (e.get("keys", []) as Array).size() > 0 and int(e.get("bond", 0)) != 0:
				hit_id = str(cid2)
				hit_key = str((e["keys"] as Array)[0])
				hit_bond = int(e["bond"])
				break
		if hit_id != "":
			break
	var m0 := Contacts.messages(hit_id).size()
	var b0 := Contacts.bond_of(hit_id)
	var r1: Dictionary = Contacts.send_free(hit_id, "我想问问" + hit_key + "的事")
	print("[contacts-test] 关键词「", hit_key, "」-> ", hit_id, " ok=", r1.get("ok"), " matched=", r1.get("matched"),
		" bond=", r1.get("bond"), " entry=", r1.get("entry"), " 羁绊 ", b0, " -> ", Contacts.bond_of(hit_id))
	if not bool(r1.get("ok", false)) or not bool(r1.get("matched", false)) or int(r1.get("bond", 0)) != hit_bond:
		ok = false
	if Contacts.messages(hit_id).size() != m0 + 1 or Contacts.bond_of(hit_id) != b0 + hit_bond:
		ok = false

	# 带羁绊的条目只触发一次：同一句话再发，不应再命中它
	var r2: Dictionary = Contacts.send_free(hit_id, "再问一下" + hit_key)
	print("[contacts-test] 同一句再发 entry=", r2.get("entry"), " bond=", r2.get("bond"))
	if str(r2.get("entry", "")) == str(r1.get("entry", "")) and hit_bond != 0:
		ok = false

	# 兜底轮换：两句都不命中关键词时，不应连续用同一条
	var f1: Dictionary = Contacts.send_free(hit_id, "今天天气不错啊")
	var f2: Dictionary = Contacts.send_free(hit_id, "哈哈哈")
	print("[contacts-test] 兜底 ", f1.get("entry"), " -> ", f2.get("entry"), " matched=", f1.get("matched"), "/", f2.get("matched"))
	if bool(f1.get("matched", true)) or bool(f2.get("matched", true)):
		ok = false
	if str(f1.get("entry", "x")) == str(f2.get("entry", "y")):
		ok = false

	# 空串 / 超长：拒绝且不发消息
	var m1 := Contacts.messages(hit_id).size()
	var e1: Dictionary = Contacts.send_free(hit_id, "   ")
	var e2: Dictionary = Contacts.send_free(hit_id, "长".repeat(Contacts.MAX_FREE_LEN + 1))
	if bool(e1.get("ok", true)) or bool(e2.get("ok", true)) or Contacts.messages(hit_id).size() != m1:
		ok = false

	# 条件判定：属性 / 羁绊 / 时段 / flag
	var phy_now := RPG.stat_total("phy")
	var cond_ok := Contacts._when_ok(hit_id, { "stat": { "phy": phy_now - 1 } }) \
		and not Contacts._when_ok(hit_id, { "stat": { "phy": phy_now + 1 } }) \
		and not Contacts._when_ok(hit_id, { "stat": { "phy": phy_now + 1 }, "bondMin": 0 })
	GameState.per = 2
	var per_ok := Contacts._when_ok(hit_id, { "per": [2] }) and not Contacts._when_ok(hit_id, { "per": [0] })
	GameState.flags = ["街面情报"]
	var flag_ok := Contacts._when_ok(hit_id, { "flag": "街面情报" }) and not Contacts._when_ok(hit_id, { "flag": "顾曼认可" }) \
		and not Contacts._when_ok(hit_id, { "noFlag": "街面情报" })
	# 顶层属性写法也要认（与 stat 等价）
	var flat_ok := Contacts._when_ok(hit_id, { "phy": phy_now - 1 }) and not Contacts._when_ok(hit_id, { "phy": phy_now + 1 })
	print("[contacts-test] 条件判定 stat=", cond_ok, " per=", per_ok, " flag=", flag_ok, " 顶层属性=", flat_ok)
	if not (cond_ok and per_ok and flag_ok and flat_ok):
		ok = false

	# 话题解锁：条件不满足时 locked 且点不动，满足后可选
	Contacts.reset()
	GameState.reset()
	var lock_id := "fang"
	var locked_n := 0
	for t in Contacts.topics(lock_id):
		if bool(t.get("locked", false)):
			locked_n += 1
			var bad2: Dictionary = Contacts.choose_reply(lock_id, int(t["index"]))
			if bool(bad2.get("ok", false)):
				ok = false
	var locked_before := locked_n
	GameState.bonds[lock_id] = 20
	GameState.cash = 500
	var locked_after := 0
	for t2 in Contacts.topics(lock_id):
		if bool(t2.get("locked", false)):
			locked_after += 1
	print("[contacts-test] 话题解锁：未满足时 locked=", locked_before, " 满足后 locked=", locked_after)
	if locked_before < 2 or locked_after != 0:
		ok = false

	# 存档往返要带上 used / fb_cursor
	Contacts.reset()
	GameState.reset()
	Contacts.send_free("fang", "空调坏了")
	var used_before: Array = (Contacts.state["fang"]["used"] as Array).duplicate()
	var snap2: Dictionary = Contacts.to_dict()
	Contacts.reset()
	Contacts.from_dict(snap2)
	print("[contacts-test] used 往返 ", used_before, " -> ", Contacts.state["fang"]["used"])
	if Contacts.state["fang"]["used"] != used_before:
		ok = false

	# ---- 对方主动发来的消息（push）----
	GameState.reset()
	Contacts.reset()
	var n0: int = Contacts.check_pushes()
	print("[contacts-test] 初始时触发的 push 条数=", n0, "（应为 0）")
	if n0 != 0:
		ok = false
	var fang_msgs := Contacts.messages("fang").size()
	var fang_unread := Contacts.unread("fang")
	GameState.apply({ "flags": ["有人查你"] })   # 剧情事件 → GameState.changed → check_pushes
	var fang_after := Contacts.messages("fang").size()
	print("[contacts-test] 获得「有人查你」后 芳姐消息数 ", fang_msgs, " -> ", fang_after,
		" 未读 ", fang_unread, " -> ", Contacts.unread("fang"), " pushed=", Contacts.state["fang"]["pushed"])
	if fang_after != fang_msgs + 1 or Contacts.unread("fang") != fang_unread + 1:
		ok = false
	var n1: int = Contacts.check_pushes()
	if n1 != 0 or Contacts.messages("fang").size() != fang_after:
		ok = false   # 同一条只发一次
	Contacts.viewing_id = "lei"   # 正在看的联系人不计未读
	var lei_msgs := Contacts.messages("lei").size()
	var lei_unread := Contacts.unread("lei")
	GameState.apply({ "flags": ["后巷立威"] })
	print("[contacts-test] 雷姐（正在看）消息数 ", lei_msgs, " -> ", Contacts.messages("lei").size(),
		" 未读 ", lei_unread, " -> ", Contacts.unread("lei"), " pushed=", Contacts.state["lei"]["pushed"])
	if Contacts.messages("lei").size() != lei_msgs + 1 or Contacts.unread("lei") != lei_unread:
		ok = false
	Contacts.viewing_id = ""
	var snap3: Dictionary = Contacts.to_dict()
	Contacts.reset()
	Contacts.from_dict(snap3)
	print("[contacts-test] pushed 往返 芳姐=", Contacts.state["fang"]["pushed"], " 雷姐=", Contacts.state["lei"]["pushed"])
	if (Contacts.state["fang"]["pushed"] as Array).size() != 1 or Contacts.messages("fang").size() != fang_after:
		ok = false
	Contacts.from_dict({ "fang": { "pushed": ["fang_flag_watched", "不存在的 id", "fang_flag_watched"] } })
	if Contacts.state["fang"]["pushed"] != ["fang_flag_watched"]:
		ok = false

	Contacts.reset()
	GameState.reset()
	print("[contacts-test] RESULT = ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()
