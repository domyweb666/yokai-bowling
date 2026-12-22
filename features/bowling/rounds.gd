class_name Rounds
extends Node
## 一關一關的流程：這關有幾顆球、清光了沒、沒球了怎麼辦。
## 只管流程和球數；出怪交給 WaveSpawner，加分和畫面由 Main 聽訊號處理。

signal round_started(n: int)
signal balls_changed(left: int)
## 球用完了，剩下的妖怪要衝過來
signal rush_started
## 場上清空。thrown＝這關投了幾球、left＝剩幾球、clean＝不是靠妖怪衝過線才清空的
signal round_ended(thrown: int, left: int, clean: bool)
## 過場結束，可以開下一關（或先挑符咒）
signal ready_for_next(clean: bool)

enum State { WAITING, PLAY, RUSH, ENDED }

var cfg: GameConfig
var spawner: WaveSpawner
var frenzy: Frenzy
## 測試時關掉：不自動出怪、球不限量
var active := true
var state := State.WAITING
var balls := 0
var thrown := 0
var refunded := 0
## 沒球被衝過來時，不管剩幾隻只滅一盞燈籠。這盞滅過了沒
var rush_paid := false

var _timer := 0.0
var _calm := 0.0
var _clean := true
var _announced := false


func setup(config: GameConfig, wave_spawner: WaveSpawner, frenzy_node: Frenzy) -> void:
	cfg = config
	spawner = wave_spawner
	frenzy = frenzy_node
	_timer = cfg.first_wave_delay


## 第幾夜（1 起算）、那一夜的第幾關。
func night() -> int:
	return (maxi(spawner.wave, 1) - 1) / cfg.rounds_per_night + 1


func round_in_night() -> int:
	return (maxi(spawner.wave, 1) - 1) % cfg.rounds_per_night + 1


func is_night_end() -> bool:
	return spawner.wave % cfg.rounds_per_night == 0


func can_throw() -> bool:
	if not active:
		return true
	return state == State.PLAY and (balls > 0 or frenzy.active)


func balls_for_round(n: int, yokai_count: int) -> int:
	var b := ceili(yokai_count * 0.5 * cfg.balls_per_pair) + cfg.balls_base
	b = maxi(b - (night() - 1) * cfg.balls_less_per_night, cfg.balls_min) + cfg.extra_balls
	if spawner.is_boss_wave(n):
		b += cfg.boss_extra_balls
	return b


func start_next() -> void:
	var count := spawner.spawn_wave()
	balls = balls_for_round(spawner.wave, count)
	thrown = 0
	refunded = 0
	rush_paid = false
	_calm = 0.0
	_clean = true
	state = State.PLAY
	round_started.emit(spawner.wave)
	balls_changed.emit(balls)


func on_throw() -> void:
	thrown += 1
	# 百鬼夜行中投球不花球
	if not active or frenzy.active:
		return
	balls = maxi(balls - 1, 0)
	balls_changed.emit(balls)


## 連鎖撿回一顆球。這關撿滿了就回傳 false。
func refund() -> bool:
	if not active or state != State.PLAY or refunded >= cfg.refund_max:
		return false
	refunded += 1
	balls += 1
	balls_changed.emit(balls)
	return true


func _process(delta: float) -> void:
	if not active:
		return
	match state:
		State.WAITING:
			if _timer > 0.0:
				_timer -= delta
				if _timer <= 0.0:
					start_next()
		State.PLAY:
			if spawner.is_field_empty():
				_end()
			elif balls <= 0 and not frenzy.active and _settled():
				_calm += delta
				if _calm >= cfg.rush_delay:
					_rush()
			else:
				_calm = 0.0
		State.RUSH:
			if spawner.is_field_empty():
				_end()
		State.ENDED:
			_timer -= delta
			if _timer <= 0.0 and not _announced:
				_announced = true
				ready_for_next.emit(_clean)


## 最後一球的結果都出來了嗎：沒有球在滾、沒有妖怪還在飛。
func _settled() -> bool:
	if not get_tree().get_nodes_in_group("ball").is_empty():
		return false
	for n in get_tree().get_nodes_in_group("yokai"):
		var s := (n as Yokai).state
		if s == Yokai.State.TUMBLING or s == Yokai.State.EMERGING:
			return false
	return true


func _rush() -> void:
	state = State.RUSH
	_clean = false
	for n in get_tree().get_nodes_in_group("yokai"):
		(n as Yokai).advance_speed = cfg.rush_speed
	for n in get_tree().get_nodes_in_group("boss"):
		(n as Boss).speed = cfg.rush_speed * 0.7
	rush_started.emit()


func _end() -> void:
	state = State.ENDED
	_timer = cfg.round_end_delay
	_announced = false
	round_ended.emit(thrown, balls, _clean)
