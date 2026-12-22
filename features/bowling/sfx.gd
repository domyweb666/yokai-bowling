class_name Sfx
extends Node
## 音效與背景音樂。聲音檔由 art/tools/make_audio.py 合成，放在 audio/ 底下。
## 其他程式只呼叫 play("名字")，不直接碰播放器。

const DIR := "res://features/bowling/audio/%s.wav"
const NAMES: Array[String] = [
	"throw", "hit", "seal", "ringout", "life_lost", "frenzy",
	"boss_appear", "boss_hit", "boss_down", "game_over",
]
const VOICES := 10
## 同一個音效多久內不重播，避免一堆妖怪同時被撞時糊成一片
const MIN_GAP := 0.045
const BGM_DB := -13.0

var muted := false: set = set_muted

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_at := {}
var _bgm: AudioStreamPlayer


func _ready() -> void:
	for n in NAMES:
		_streams[n] = load(DIR % n)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	var music := load(DIR % "bgm") as AudioStreamWAV
	music.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music.loop_begin = 0
	music.loop_end = music.data.size() / 2
	_bgm = AudioStreamPlayer.new()
	_bgm.stream = music
	_bgm.volume_db = BGM_DB
	add_child(_bgm)
	_bgm.play()


func play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	if muted or not _streams.has(sound):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_at.get(sound, -9.0)) < MIN_GAP:
		return
	_last_at[sound] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


## 百鬼夜行時音樂加快。
func set_music_speed(speed: float) -> void:
	_bgm.pitch_scale = speed


func fade_music(to_db: float, sec := 0.8) -> void:
	create_tween().tween_property(_bgm, "volume_db", to_db, sec)


func set_muted(on: bool) -> void:
	muted = on
	if _bgm != null:
		_bgm.stream_paused = on
