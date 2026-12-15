extends Control
## 顶栏：地图 / 装备 / 心愿 / 恋爱 / 联系人 / 存档。装备页与联系人页共用，避免两份布局代码。
## 只负责画和发信号；切场景 / 提示“未接入”由使用它的页面决定。

signal tab_pressed(tab: String, scene: String)

const TABS := [
	{ "n": "地图", "scene": "res://scenes/map2d.tscn" },
	{ "n": "装备", "scene": "res://scenes/character.tscn" },
	{ "n": "心愿", "scene": "res://scenes/wishes.tscn" },
	{ "n": "恋爱", "scene": "res://scenes/romance.tscn" },
	{ "n": "联系人", "scene": "res://scenes/contacts.tscn" },
	{ "n": "存档", "scene": "res://scenes/save.tscn" },
]

const C_TEXT := Color(0.91, 0.93, 0.95)
const C_MUTED := Color(0.53, 0.57, 0.62)
const C_BADGE := Color(0.93, 0.33, 0.30)

## 当前页对应的标签名（高亮用）
var current := "装备"


func _ready() -> void:
	size = Vector2(1280, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var strip := ColorRect.new()
	strip.color = Color(0.055, 0.06, 0.07)
	strip.size = Vector2(1280, 56)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)

	var line := ColorRect.new()
	line.color = Color(0.13, 0.14, 0.16)
	line.position = Vector2(0, 55)
	line.size = Vector2(1280, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

	var x := 96.0
	for item in TABS:
		var tab := str(item["n"])
		var scene := str(item["scene"])
		var active := tab == current
		var btn := Button.new()
		btn.text = tab
		btn.flat = true
		btn.position = Vector2(x - 18, 8)
		btn.size = Vector2(110, 40)
		btn.add_theme_font_size_override("font_size", 17)
		btn.add_theme_color_override("font_color", C_TEXT if active else C_MUTED)
		btn.add_theme_color_override("font_hover_color", C_TEXT)
		btn.pressed.connect(func(): tab_pressed.emit(tab, scene))
		add_child(btn)

		if active:
			var hi := ColorRect.new()
			hi.color = Color(1, 1, 1, 0.055)
			hi.position = Vector2(x - 40, 0)
			hi.size = Vector2(150, 56)
			hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hi.show_behind_parent = true
			add_child(hi)
			var under := ColorRect.new()
			under.color = Color(0.95, 0.96, 0.98, 0.9)
			under.position = Vector2(x - 6, 54)
			under.size = Vector2(84, 2)
			under.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(under)
		elif tab == "联系人" and Contacts.total_unread() > 0:
			_add_unread_badge(btn, Contacts.total_unread())

		if x > 96.0:
			var sep := ColorRect.new()
			sep.color = Color(0.16, 0.17, 0.19)
			sep.position = Vector2(x - 52, 20)
			sep.size = Vector2(1, 16)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(sep)
		x += 186.0

	var menu := Button.new()
	menu.text = "≡"
	menu.flat = true
	menu.position = Vector2(1200, 10)
	menu.size = Vector2(40, 36)
	menu.add_theme_font_size_override("font_size", 22)
	menu.add_theme_color_override("font_color", C_MUTED)
	menu.pressed.connect(func(): Toast.notify("菜单：设置 / 返回主菜单"))
	add_child(menu)


func _add_unread_badge(btn: Button, count: int) -> void:
	var dot := Panel.new()
	dot.position = Vector2(86, 6)
	dot.size = Vector2(18, 14)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BADGE
	sb.set_corner_radius_all(7)
	dot.add_theme_stylebox_override("panel", sb)
	btn.add_child(dot)
	var l := Label.new()
	l.text = str(mini(count, 99))
	l.size = dot.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_child(l)
