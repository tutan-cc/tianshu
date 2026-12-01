extends Node
## 轻量音效：运行时合成 PCM（不依赖资源文件）
## 全局按钮点击自动发声 + 语义音（成功 / 失败 / 成就 / 推进）

const RATE := 22050
var _players: Array[AudioStreamPlayer] = []
var _idx := 0
var _cache: Dictionary = {}
var enabled := true


func _ready() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)
	# 已在场景里的按钮也接上
	for n in get_tree().root.find_children("*", "Button", true, false):
		_hook_button(n as Button)


func _on_node_added(node: Node) -> void:
	if node is Button:
		_hook_button(node as Button)


func _hook_button(b: Button) -> void:
	if b == null or b.has_meta("sfx"):
		return
	b.set_meta("sfx", true)
	b.pressed.connect(click)


func _tone(freq: float, ms: int, vol := 0.25, decay := true) -> AudioStreamWAV:
	var n := int(RATE * ms / 1000.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(RATE)
		var env := 1.0
		if decay:
			env = 1.0 - float(i) / float(n)
		var s := sin(TAU * freq * t) * env * vol
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _play(key: String) -> void:
	if not enabled:
		return
	if not _cache.has(key):
		match key:
			"click": _cache[key] = _tone(880.0, 40, 0.18)
			"ok": _cache[key] = _tone(990.0, 120, 0.25)
			"fail": _cache[key] = _tone(220.0, 200, 0.25)
			"achv": _cache[key] = _tone(1320.0, 160, 0.28)
			"next": _cache[key] = _tone(660.0, 70, 0.20)
			_: _cache[key] = _tone(440.0, 60, 0.15)
	var p := _players[_idx % _players.size()]
	_idx += 1
	p.stream = _cache[key]
	p.play()


var _file_cache := {}


func file(fname: String, vol: float = 0.6) -> void:
	if not enabled:
		return
	var path := "res://art/audio/bf/" + fname
	var stream: AudioStream = null
	if _file_cache.has(path):
		stream = _file_cache[path]
	else:
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		_file_cache[path] = stream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	add_child(p)
	p.stream = stream
	p.volume_db = linear_to_db(clampf(vol, 0.02, 1.0))
	p.finished.connect(func() -> void: p.queue_free())
	p.play()


func click() -> void: _play("click")
func ok() -> void: _play("ok")
func fail() -> void: _play("fail")
func achv() -> void: _play("achv")
func next() -> void: _play("next")