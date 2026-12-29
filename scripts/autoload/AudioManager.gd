extends Node
## Safe ElevenLabs MP3 audio manager for After Bell Brawl.
## Checks file existence before loading so missing generated audio never crashes.

var _sfx_pool: Array[AudioStreamPlayer] = []
var _voice_player: AudioStreamPlayer
var _cache: Dictionary = {}
var _cursor: int = 0
var _muted: bool = false


func _ready() -> void:
	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "Master"
	add_child(_voice_player)
	for _i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)


func _load_mp3(res_path: String) -> AudioStream:
	if _cache.has(res_path):
		return _cache[res_path]
	if ResourceLoader.exists(res_path):
		var s: Resource = load(res_path)
		if s is AudioStream:
			_cache[res_path] = s
			return s
	elif FileAccess.file_exists(res_path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not bytes.is_empty():
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			_cache[res_path] = mp3
			return mp3
	return null


func play_sfx(sfx_name: String, volume_db: float = -2.0, pitch: float = 1.0) -> void:
	if _muted or _sfx_pool.is_empty():
		return
	var stream: AudioStream = _load_mp3("res://assets/audio/sfx/%s.mp3" % sfx_name)
	if stream == null:
		return
	var p: AudioStreamPlayer = _sfx_pool[_cursor]
	_cursor = (_cursor + 1) % _sfx_pool.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func play_voice(voice_name: String, volume_db: float = 0.0) -> void:
	if _muted or _voice_player == null:
		return
	var stream: AudioStream = _load_mp3("res://assets/audio/voices/%s.mp3" % voice_name)
	if stream == null:
		return
	_voice_player.stream = stream
	_voice_player.volume_db = volume_db
	_voice_player.play()


func set_muted(m: bool) -> void:
	_muted = m
