extends Control
## 山城夜景只在布局改变时绘制。独立随机源避免影响游戏判定。

var accent: Color
var equipment: bool


func _init(tint: Color, show_rig := false) -> void:
	accent = tint
	equipment = show_rig
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2718
	var sky := Color("#081320")
	var haze := sky.lerp(accent, 0.32)
	for i in 130:
		draw_rect(Rect2(0, i * 4, size.x, 4), sky.lerp(haze, pow(i / 130.0, 1.7)))
	for i in 125:
		var p := Vector2(rng.randf_range(0, size.x), rng.randf_range(60, 395))
		draw_circle(p, rng.randf_range(0.45, 1.35), Color(accent, rng.randf_range(0.18, 0.75)))
	var moon := Vector2(1145, 132)
	for i in range(48, 0, -1):
		draw_circle(moon, 39 + i * 3, Color(accent, 0.009))
	draw_circle(moon, 39, Color("#ffdfaa"))
	for layer in 3:
		var x := -10
		while x < size.x:
			var w := rng.randi_range(16, 52)
			var y := rng.randi_range(265 + layer * 73, 458 + layer * 35)
			var ink := Color("#071221").lerp(haze, 0.56 - layer * 0.26)
			draw_rect(Rect2(x, y, w, 568 - y), ink)
			draw_rect(Rect2(x + 5, y - 7, w / 2.0, 8), ink)
			if rng.randf() < 0.2:
				draw_line(Vector2(x + 8, y), Vector2(x + 8, y - 34), ink, 2)
				draw_circle(Vector2(x + 8, y - 34), 1.5, Color("#ea8263"))
			for j in range(y + 6, 562, 10):
				if rng.randf() < 0.52:
					var light := accent if rng.randf() < 0.6 else Color("#ffbb73")
					draw_rect(Rect2(x + 4, j, rng.randi_range(3, w - 6), 2), Color(light, 0.22 + layer * 0.08))
			x += w + rng.randi_range(0, 5)
	draw_rect(Rect2(0, 568, size.x, 160), Color("#081525"))
	for i in 500:
		var y := rng.randf_range(568, 720)
		var x := rng.randf_range(0, size.x)
		var color := Color("#ffbd70") if absf(x - moon.x) < 36 else accent
		draw_rect(Rect2(x, y, rng.randf_range(2, 27), 1.4), Color(color, (725 - y) / 730.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.06, 0.36))
	if equipment:
		var center := Vector2(560, 351)
		draw_circle(center, 150, Color("#091826c9"))
		for r in [126, 147, 151]:
			draw_arc(center, r, 0, TAU, 128, Color(accent, 0.36), 1.2, true)
		for i in 60:
			var ray := Vector2.RIGHT.rotated(TAU * i / 60.0)
			draw_line(center + ray * 132, center + ray * (145 if i % 5 == 0 else 138), Color(accent, 0.5), 1.5, true)
