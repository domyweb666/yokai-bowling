class_name Frenzy
extends Node
## 妖力槽與百鬼夜行。封印累積妖力，集滿後進入一段爆發時間。
## 這裡只管槽和計時；球變大、冷卻變短由 Thrower 讀 active 決定。

signal changed
signal started
signal ended

var cfg: GameConfig
var gauge := 0.0
var active := false
var time_left := 0.0
## 過場時停住倒數，才不會白白浪費
var hold := false
## 這一局進過幾次百鬼夜行
var times := 0


func setup(config: GameConfig) -> void:
	cfg = config


func on_sealed(chain: int) -> void:
	add(cfg.frenzy_gain + cfg.frenzy_chain_bonus * maxi(chain - 1, 0))


func add(amount: float) -> void:
	if active or amount <= 0.0:
		return
	gauge = minf(gauge + amount, cfg.frenzy_max)
	if gauge >= cfg.frenzy_max:
		active = true
		time_left = cfg.frenzy_duration
		times += 1
		started.emit()
	changed.emit()


## 槽的比例 0~1。夜行中代表剩餘時間。
func ratio() -> float:
	if active:
		return clampf(time_left / cfg.frenzy_duration, 0.0, 1.0)
	return clampf(gauge / cfg.frenzy_max, 0.0, 1.0)


func stop() -> void:
	if not active:
		return
	active = false
	gauge = 0.0
	time_left = 0.0
	ended.emit()
	changed.emit()


func _process(delta: float) -> void:
	if not active or hold:
		return
	time_left -= delta
	if time_left <= 0.0:
		stop()
