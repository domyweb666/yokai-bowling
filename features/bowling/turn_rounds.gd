class_name TurnRounds
extends Rounds
## 回合制玩法：瞄準時妖怪站著不動，丟一球、球停了，剩下的妖怪一起往前跳一步。
## 撞倒就收伏。清光過關，走過紅線滅燈籠。球不會用完，球袋丟空了重新洗牌。

## 球袋裡接下來的球，第一顆就是手上這顆
signal bag_changed(queue: Array[Ball.Type])
## 剩下的妖怪往前跳了一步。danger＝再跳一步就有人過線
signal stepped(danger: bool)

## AIM 等玩家丟、ROLL 球在滾、STEP 妖怪在跳
enum Phase { AIM, ROLL, STEP }

var phase := Phase.AIM
## 這一局有哪些球，挑到新球就換掉一顆普通球
var bag: Array[Ball.Type] = [Ball.Type.SEAL, Ball.Type.SEAL, Ball.Type.SEAL, Ball.Type.IRON, Ball.Type.SPLIT]
var queue: Array[Ball.Type] = []

var _roll := 0.0
## 這次夜行還能丟幾球
var _free_throws := 0


func setup(config: GameConfig, wave_spawner: WaveSpawner, frenzy_node: Frenzy) -> void:
	super(config, wave_spawner, frenzy_node)
	frenzy.started.connect(func() -> void: _free_throws = cfg.turn_frenzy_throws)


func can_throw() -> bool:
	if not active:
		return true
	return state == State.PLAY and phase == Phase.AIM and _all_ready()


## 妖怪都從門口跑到位了才能丟。
func _all_ready() -> bool:
	for n in get_tree().get_nodes_in_group("yokai"):
		if (n as Yokai).state == Yokai.State.EMERGING:
			return false
	for n in get_tree().get_nodes_in_group("boss"):
		if (n as Boss)._emerging:
			return false
	return true


func start_next() -> void:
	spawner.spawn_wave()
	thrown = 0
	_clean = true
	state = State.PLAY
	phase = Phase.AIM
	# 每關從滿的球袋開始
	queue.clear()
	_refill()
	round_started.emit(spawner.wave)


func _refill() -> void:
	if queue.is_empty():
		queue = bag.duplicate()
		queue.shuffle()
	bag_changed.emit(queue)


## 把球袋裡一顆普通球換成別種。沒有普通球可換就回傳 false。
func upgrade_bag(type: Ball.Type) -> bool:
	var i := bag.find(Ball.Type.SEAL)
	if i < 0:
		return false
	bag[i] = type
	return true


func on_throw() -> void:
	thrown += 1
	if not active:
		return
	queue.pop_front()
	_refill()
	_roll = 0.0
	if frenzy.active and _free_throws > 0:
		_free_throws -= 1
		# 妖力槽在夜行時顯示剩幾球
		frenzy.time_left = cfg.frenzy_duration * _free_throws / cfg.turn_frenzy_throws
		if _free_throws > 0:
			return
		# 最後一球丟出去，手上的球變回原本大小
		frenzy.stop()
	phase = Phase.ROLL


func refund() -> bool:
	return false


func on_line_crossed() -> void:
	_clean = false


func _process(delta: float) -> void:
	if not active:
		return
	match state:
		State.WAITING, State.ENDED:
			super(delta)
		State.PLAY:
			if spawner.is_field_empty() and phase != Phase.STEP:
				_end()
			elif phase == Phase.ROLL:
				_roll += delta
				if _roll > 0.3 and (_settled() or _roll > cfg.turn_roll_max):
					_after_roll()


## 球都過了最後一排、倒下的也都收走了，就不用再等。
func _settled() -> bool:
	var back := 0.0
	for n in get_tree().get_nodes_in_group("yokai"):
		var y := n as Yokai
		if y.state != Yokai.State.STANDING:
			return false
		back = minf(back, y.global_position.z)
	for n in get_tree().get_nodes_in_group("boss"):
		back = minf(back, (n as Boss).global_position.z)
	for n in get_tree().get_nodes_in_group("ball"):
		if (n as Ball).global_position.z > back - 2.0:
			return false
	return true


## 這一關一步跳多遠。
func step_size() -> float:
	return minf(cfg.turn_step + (maxi(spawner.wave, 1) - 1) * cfg.turn_step_grow, cfg.turn_step_max)


func _after_roll() -> void:
	# 夜行剛集滿：這一步先不讓牠們走，直接連丟
	if frenzy.active and _free_throws > 0:
		phase = Phase.AIM
		return
	phase = Phase.STEP
	for n in get_tree().get_nodes_in_group("ball"):
		n.queue_free()
	for n in get_tree().get_nodes_in_group("yokai") + get_tree().get_nodes_in_group("boss"):
		n.hop(step_size(), cfg.turn_step_time)
	# 跳完再多等一下，過線的才算得完
	await get_tree().create_timer(cfg.turn_step_time + 0.12, false, true).timeout
	if state != State.PLAY or not active:
		return
	phase = Phase.AIM
	var front := -99.0
	for n in get_tree().get_nodes_in_group("yokai") + get_tree().get_nodes_in_group("boss"):
		front = maxf(front, (n as Node3D).global_position.z)
	stepped.emit(front + step_size() > cfg.warn_line_z)
