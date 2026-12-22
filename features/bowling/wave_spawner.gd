class_name WaveSpawner
extends Node
## 一波一波排陣型出場。種類數、排數、速度隨波數增加。

signal wave_started(wave: int)
signal yokai_spawned(yokai: Yokai)
signal boss_spawned(boss: Boss)

var cfg: GameConfig
var field: Node3D
var active := true
var wave := 0
## 妖怪從哪裡跑出來（神社門口）
var exit_pos := Vector3(0, 0, -40)

var _timer := 0.0
var _kind_order: Array[int] = []


func setup(config: GameConfig, field_node: Node3D) -> void:
	cfg = config
	field = field_node
	_timer = cfg.first_wave_delay
	for i in YokaiKinds.count():
		_kind_order.append(i)
	_kind_order.shuffle()


func kinds_for_wave(w: int) -> int:
	return mini(cfg.start_kinds + (w - 1) / cfg.waves_per_new_kind, YokaiKinds.count())


func rows_for_wave(w: int) -> int:
	return mini(cfg.start_rows + (w - 1) / cfg.waves_per_new_row, cfg.max_rows)


func is_boss_wave(w: int) -> bool:
	return cfg.boss_every > 0 and w > 0 and w % cfg.boss_every == 0


## 產生一波的陣型：layout[row][col] = 妖怪種類
func make_layout(w: int) -> Array:
	var kinds := kinds_for_wave(w)
	var rows := rows_for_wave(w)
	var layout := []
	for r in rows:
		var row: Array[int] = []
		for c in cfg.cols:
			var neighbors: Array[int] = []
			if c > 0:
				neighbors.append(row[c - 1])
			if r > 0:
				neighbors.append(layout[r - 1][c])
			if not neighbors.is_empty() and randf() < cfg.same_neighbor_chance:
				row.append(neighbors.pick_random())
			else:
				row.append(_kind_order[randi() % kinds])
		layout.append(row)
	_pair_up(layout)
	return layout


## 讓每種妖怪都是雙數，免得最後剩一隻沒有同類可撞、怎麼打都封不掉。
## 每排固定偶數隻，所以單數的種類一定成對出現，兩兩把其中一隻換成對方就好。
func _pair_up(layout: Array) -> void:
	var cells := {}
	for r in layout.size():
		for c in layout[r].size():
			var k: int = layout[r][c]
			if not cells.has(k):
				cells[k] = []
			cells[k].append(Vector2i(r, c))
	var odd := cells.keys().filter(func(k: int) -> bool: return cells[k].size() % 2 == 1)
	for i in range(0, odd.size() - 1, 2):
		var cell: Vector2i = cells[odd[i]].pick_random()
		layout[cell.x][cell.y] = odd[i + 1]


func spawn_wave() -> void:
	wave += 1
	var speed := minf(cfg.advance_speed + (wave - 1) * cfg.advance_speed_step, cfg.advance_speed_max)
	var layout := make_layout(wave)
	for r in layout.size():
		for c in cfg.cols:
			var x := (c - (cfg.cols - 1) * 0.5) * cfg.col_spacing
			var z := cfg.spawn_z - r * cfg.row_spacing
			var y := spawn_one(layout[r][c], Vector3(x, Yokai.STAND_Y, z), speed)
			# 一排一排衝出來，同一排左右稍微錯開
			y.emerge(exit_pos + Vector3(x * 0.3, 0, 0), r * cfg.emerge_row_gap + absf(x) * 0.08, cfg.emerge_time)
	if is_boss_wave(wave):
		var bz := cfg.spawn_z - layout.size() * cfg.row_spacing - cfg.boss_gap
		var b := spawn_boss(_kind_order[randi() % kinds_for_wave(wave)], Vector3(0.0, 0.0, bz))
		b.emerge(exit_pos, layout.size() * cfg.emerge_row_gap + 0.4, cfg.emerge_time)
	_timer = maxf(cfg.wave_interval - (wave - 1) * cfg.wave_interval_step, cfg.wave_interval_min)
	wave_started.emit(wave)


func spawn_one(kind: int, pos: Vector3, speed: float) -> Yokai:
	var y := Yokai.new()
	y.setup(cfg, kind, speed)
	y.position = pos
	field.add_child(y)
	yokai_spawned.emit(y)
	return y


## pos 是腳底位置（y 會被忽略）。
func spawn_boss(kind: int, pos: Vector3) -> Boss:
	var b := Boss.new()
	b.setup(cfg, kind)
	b.position = Vector3(pos.x, Yokai.STAND_Y * cfg.boss_scale, pos.z)
	field.add_child(b)
	boss_spawned.emit(b)
	return b


func is_field_empty() -> bool:
	return get_tree().get_nodes_in_group("yokai").is_empty() and get_tree().get_nodes_in_group("boss").is_empty()


func _process(delta: float) -> void:
	if not active:
		return
	_timer -= delta
	if wave > 0 and _timer > cfg.empty_field_delay and is_field_empty():
		_timer = cfg.empty_field_delay
	if _timer <= 0.0:
		spawn_wave()
