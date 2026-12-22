class_name ScoreKeeper
extends Node
## 分數、連鎖、燈籠（命）、最高分。

signal changed
signal game_over

const SAVE_PATH := "user://save.cfg"
## 測試和截圖工具會改成別的檔，免得洗掉玩家的最高分
static var save_path := SAVE_PATH

var cfg: GameConfig
var score := 0
var chain := 0
var best_chain := 0
var seal_count := 0
var ringout_count := 0
var boss_count := 0
var clear_count := 0
var lives := 3
var best := 0
var is_over := false
## 這一局有沒有打破最高分
var is_record := false
## 最近一次封印拿到的分數，給畫面上的飄字用
var last_gain := 0

var _chain_timer := 0.0
var _mercy := 0.0


func setup(config: GameConfig) -> void:
	cfg = config
	lives = cfg.lives
	var f := ConfigFile.new()
	if f.load(save_path) == OK:
		best = int(f.get_value("score", _best_key(), 0))


func on_sealed() -> void:
	if is_over:
		return
	seal_count += 1
	chain = chain + 1 if _chain_timer > 0.0 else 1
	_chain_timer = cfg.chain_window
	best_chain = maxi(best_chain, chain)
	last_gain = cfg.seal_score * chain
	score += last_gain
	changed.emit()


func on_ring_out() -> void:
	if is_over:
		return
	ringout_count += 1
	score += cfg.ringout_score
	changed.emit()


func on_boss_defeated() -> void:
	if is_over:
		return
	boss_count += 1
	score += cfg.boss_score
	changed.emit()


## 清空一關或過一夜的獎勵。
func on_field_cleared(amount: int) -> void:
	if is_over:
		return
	clear_count += 1
	score += amount
	changed.emit()


func add_life() -> void:
	lives = mini(lives + 1, cfg.lives)
	changed.emit()


## 回傳有沒有真的滅燈籠：剛滅過一盞的短時間內不再扣。
func on_crossed_line(amount := 1) -> bool:
	if is_over or _mercy > 0.0:
		return false
	_mercy = cfg.mercy_time
	lives -= amount
	if lives <= 0:
		lives = 0
		is_over = true
		save_best()
		changed.emit()
		game_over.emit()
	else:
		changed.emit()
	return true


## 新舊玩法分數差很多，最高分分開記。
func _best_key() -> String:
	return "best_turn" if cfg.turn_mode else "best"


func save_best() -> void:
	if score <= best:
		return
	is_record = true
	best = score
	var f := ConfigFile.new()
	# 先讀舊檔，免得洗掉另一種玩法的紀錄
	f.load(save_path)
	f.set_value("score", _best_key(), best)
	f.save(save_path)


func _process(delta: float) -> void:
	_mercy = maxf(_mercy - delta, 0.0)
	if _chain_timer > 0.0:
		_chain_timer -= delta
		if _chain_timer <= 0.0:
			chain = 0
			changed.emit()
