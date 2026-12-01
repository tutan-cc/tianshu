extends CanvasLayer
## 全局轻提示：成就解锁等（2.5 秒淡出）

var _panel: PanelContainer
var _label: Label
var _tween: Tween


func _ready() -> void:
	layer = 100
	_panel = PanelContainer.new()
	_panel.position = Vector2(940, 96)
	_panel.custom_minimum_size = Vector2(300, 0)
	_panel.modulate.a = 0.0
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(280, 0)
	_panel.add_child(_label)


func notify(text: String) -> void:
	if _label == null:
		return
	_label.text = text
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_tween.tween_interval(2.2)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.5)