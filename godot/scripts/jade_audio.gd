class_name JadeAudio
extends Node
## 赌石场景的音效与配乐。
## 素材：godot/art/audio/jade/*.ogg（LibTV 音色模型生成 + 后期归一化）
## 缺文件时静默降级，不会让场景报错。


const DIR := "res://art/audio/jade/"

const SFX := ["enter_table", "select", "window", "cut", "win", "lose", "result"]
const BGM := "bgm_table"

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _bgm_player: AudioStreamPlayer


func _ready() -> void:
	set_process(false)
	for key in SFX:
		_streams[key] = _load_stream(DIR + key + ".ogg")
	_streams[BGM] = _load_stream(DIR + BGM + ".ogg", true)

	for i in range(3):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -3.0
		add_child(p)
		_pool.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = -13.0
	add_child(_bgm_player)

	if OS.is_debug_build():
		var loaded := 0
		for k in _streams:
			if _streams[k] != null:
				loaded += 1
		print("[jade] audio streams loaded: %d/%d" % [loaded, _streams.size()])


func _load_stream(path: String, loop := false) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if s == null:
		return null
	if loop:
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		elif s is AudioStreamWAV:
			(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	return s


## 播一个音效。pitch 1.0 为原调；内部再加 ±3% 随机，避免连续触发听起来一模一样。
func play(key: String, pitch := 1.0, volume_db := 0.0) -> void:
	var s: AudioStream = _streams.get(key, null)
	if s == null or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s
	p.pitch_scale = clampf(pitch * randf_range(0.97, 1.03), 0.25, 4.0)
	p.volume_db = volume_db + _sfx_base(key)
	p.play()


func _sfx_base(key: String) -> float:
	match key:
		"enter_table":
			return 0.0
		"select":
			return -9.0   # 点选要轻，别抢
		"window":
			return -4.0
		"cut":
			return -1.0
		"win":
			return 0.0
		"lose":
			return -2.0
		"result":
			return 0.0
		_:
			return 0.0


func start_bgm() -> void:
	var s: AudioStream = _streams.get(BGM, null)
	if s == null or _bgm_player == null:
		return
	if _bgm_player.playing:
		return
	_bgm_player.stream = s
	_bgm_player.volume_db = -13.0
	_bgm_player.play()


func duck_bgm(db := -20.0, secs := 0.6) -> void:
	if _bgm_player == null or not _bgm_player.playing:
		return
	var t := create_tween()
	t.tween_property(_bgm_player, "volume_db", db, secs)


func restore_bgm(db := -13.0, secs := 0.8) -> void:
	if _bgm_player == null or not _bgm_player.playing:
		return
	var t := create_tween()
	t.tween_property(_bgm_player, "volume_db", db, secs)


func fade_out_bgm(secs := 1.2) -> void:
	if _bgm_player == null or not _bgm_player.playing:
		return
	var t := create_tween()
	t.tween_property(_bgm_player, "volume_db", -60.0, secs)
	t.tween_callback(_bgm_player.stop)


func _exit_tree() -> void:
	for p in _pool:
		p.stop()
		p.stream = null
	_pool.clear()
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	_streams.clear()
