class_name WaveSpawner
extends Node
## 一關一波，排成隊形出場。種類、隻數、速度、特殊瓶身隨關數增加。什麼時候出由 Rounds 決定。

## 隊形，由易到難。O 是妖怪、點是空格，每個隊形的總數都要是偶數
const FORMS := [
	[["OOOO"], ["O..O", ".OO."]],
	[["OOOO", ".OO."], ["O..O", "OOOO"], [".OO.", "O..O", ".OO."]],
	[["OOOO", "OOOO"], ["OO.O", "O.OO", ".OO."], ["O..O", ".OO.", "OOOO"]],
	[["OOOO", ".OO.", "OOOO"], ["OOOO", "O..O", "OOOO"], [".OO.", "OOOO", "OOOO"]],
	[["OOOO", "OOOO", "OOOO"], ["OOOO", "O..O", "OO.O", "O.OO"]],
	[["OOOO", "OOOO", ".OO.", "OOOO"], ["OOOO", "OOOO", "OOOO", "O..O"]],
]

## 回合制的陣型，最前面那排寫在最上面，每排自動置中。
## A、B、C 是一般妖怪（同字母同一種），R 赤鬼要撞兩次，L 提燈小僧會爆炸
const TURN_INTRO := [
	["A", "BB", "AAA", "BBBB"],
	["AAAA", "BBB", "CCCC", "AAA", "BB"],
	["BBBB", "ALA", "BBBB", "CLC", "AAAA"],
	["A..A", ".RR.", "BBBB", "AAA", "CCCC"],
	["AAAA", "BLB", "AAAA"],
]
const TURN_FORMS := [
	["R..R", "ALA", "BBBB", "CLC", "AAAA"],
	["AA..", "RAA", "BBLB", "RCC", "CCLB"],
	[".RR.", "R..R", "ALLA", "BBBB", "CCC", "BB"],
	["A..A", "BRB", "LAAL", "BRB", "CCCC", "AA"],
	["RAAR", "BBB", "C..C", "RLR", "BBBB", "CCC"],
	["LRRL", "AAA", "BRRB", "CCC", "ABBA", "CLC"],
]
const TURN_BOSS_FORMS := [["RAAR", "BLB", "AAAA"], ["ARA", "LBBL", "RAR", "BBBB"]]

signal yokai_spawned(yokai: Yokai)
signal boss_spawned(boss: Boss)

const KIND_ONI := 0
const KIND_LAMP := 7

var cfg: GameConfig
var field: Node3D
var wave := 0
## 妖怪從哪裡跑出來（神社門口）
var exit_pos := Vector3(0, 0, -40)

var _kind_order: Array[int] = []


func setup(config: GameConfig, field_node: Node3D) -> void:
	cfg = config
	field = field_node
	for i in YokaiKinds.count():
		_kind_order.append(i)
	_kind_order.shuffle()


func kinds_for_wave(w: int) -> int:
	return mini(cfg.start_kinds + (w - 1) / cfg.waves_per_new_kind, YokaiKinds.count())


func is_boss_wave(w: int) -> bool:
	return cfg.boss_every > 0 and w > 0 and w % cfg.boss_every == 0


## 這一關用哪個隊形。前面幾關固定難度，之後從最大的幾組裡抽。
func pick_form(w: int) -> Array:
	if is_boss_wave(w):
		return FORMS[1].pick_random()
	return FORMS[clampi(w / 2, 0, FORMS.size() - 1)].pick_random()


## 產生一關的陣型：layout[row][col] = 妖怪種類，-1 是空格
func make_layout(w: int) -> Array:
	var kinds := kinds_for_wave(w)
	var same := maxf(cfg.same_neighbor_chance - (w - 1) * cfg.same_neighbor_step, 0.0)
	var layout := []
	for line: String in pick_form(w):
		var row: Array[int] = []
		for c in cfg.cols:
			if line[c] == ".":
				row.append(-1)
				continue
			var neighbors: Array[int] = []
			if c > 0 and row[c - 1] >= 0:
				neighbors.append(row[c - 1])
			if not layout.is_empty() and layout[-1][c] >= 0:
				neighbors.append(layout[-1][c])
			if not neighbors.is_empty() and randf() < same:
				row.append(neighbors.pick_random())
			else:
				row.append(_kind_order[randi() % kinds])
		layout.append(row)
	_pair_up(layout)
	return layout


## 讓每種妖怪都是雙數，免得最後剩一隻沒有同類可撞、怎麼打都封不掉。
## 每個隊形的總數都是偶數，所以單數的種類一定成對出現，兩兩把其中一隻換成對方就好。
func _pair_up(layout: Array) -> void:
	var cells := {}
	for r in layout.size():
		for c in layout[r].size():
			var k: int = layout[r][c]
			if k < 0:
				continue
			if not cells.has(k):
				cells[k] = []
			cells[k].append(Vector2i(r, c))
	var odd := cells.keys().filter(func(k: int) -> bool: return cells[k].size() % 2 == 1)
	for i in range(0, odd.size() - 1, 2):
		var cell: Vector2i = cells[odd[i]].pick_random()
		layout[cell.x][cell.y] = odd[i + 1]


## 出一關的妖怪，回傳有幾隻（不含大將）。
func spawn_wave() -> int:
	wave += 1
	if cfg.turn_mode:
		return _spawn_turn_wave()
	var speed := minf(cfg.advance_speed + (wave - 1) * cfg.advance_speed_step, cfg.advance_speed_max)
	var layout := make_layout(wave)
	var count := 0
	for r in layout.size():
		for c in cfg.cols:
			if layout[r][c] < 0:
				continue
			count += 1
			var x := (c - (cfg.cols - 1) * 0.5) * cfg.col_spacing
			var z := cfg.spawn_z - r * cfg.row_spacing
			var y := spawn_one(layout[r][c], Vector3(x, Yokai.STAND_Y, z), speed)
			y.set_bottle(_pick_bottle(wave))
			if wave >= cfg.sway_from_round and not is_boss_wave(wave):
				# 前後排往相反方向搖，縫隙會開開關關
				y.sway = cfg.sway_width
				y.sway_phase = PI * (r % 2)
			# 一排一排衝出來，同一排左右稍微錯開
			y.emerge(exit_pos + Vector3(x * 0.3, 0, 0), r * cfg.emerge_row_gap + absf(x) * 0.08, cfg.emerge_time)
	if is_boss_wave(wave):
		var bz := cfg.spawn_z - layout.size() * cfg.row_spacing - cfg.boss_gap
		var b := spawn_boss(_kind_order[randi() % kinds_for_wave(wave)], Vector3(0.0, 0.0, bz))
		b.emerge(exit_pos, layout.size() * cfg.emerge_row_gap + 0.4, cfg.emerge_time)
	return count


func turn_form(w: int) -> Array:
	if w <= TURN_INTRO.size():
		return TURN_INTRO[w - 1]
	return (TURN_BOSS_FORMS if is_boss_wave(w) else TURN_FORMS).pick_random()


func _spawn_turn_wave() -> int:
	var form := turn_form(wave)
	# 一般妖怪每關換三種
	var pool: Array[int] = []
	for k in _kind_order:
		if k != KIND_ONI and k != KIND_LAMP:
			pool.append(k)
	pool.shuffle()
	var legend := {"A": pool[0], "B": pool[1], "C": pool[2], "R": KIND_ONI, "L": KIND_LAMP}
	# 每過一夜，第一排站近一公尺
	var front := minf(cfg.turn_front_z + 1.0 * ((wave - 1) / cfg.rounds_per_night), -10.0)
	var flip := wave > TURN_INTRO.size() and randf() < 0.5
	var tough := clampf((wave - cfg.turn_tough_from + 1) * cfg.turn_tough_step, 0.0, cfg.turn_tough_max)
	var count := 0
	for r in form.size():
		var line: String = form[r]
		for c in line.length():
			if line[c] == ".":
				continue
			count += 1
			var x := (c - (line.length() - 1) * 0.5) * cfg.turn_col_spacing * (-1.0 if flip else 1.0)
			var kind: int = legend[line[c]]
			if kind != KIND_LAMP and randf() < tough:
				kind = KIND_ONI
			var y := spawn_one(kind, Vector3(x, Yokai.STAND_Y, front - r * cfg.turn_row_spacing), 0.0)
			if y.kind == KIND_ONI:
				y.set_bottle(Yokai.Trait.TOUGH)
			elif y.kind == KIND_LAMP:
				y.set_bottle(Yokai.Trait.BOMB)
			y.emerge(exit_pos + Vector3(x * 0.3, 0, 0), r * cfg.emerge_row_gap * 0.5 + absf(x) * 0.08, cfg.emerge_time)
	if is_boss_wave(wave):
		var bz := front - form.size() * cfg.turn_row_spacing - 1.2
		var b := spawn_boss(pool[3], Vector3(0.0, 0.0, bz))
		b.speed = 0.0
		b.emerge(exit_pos, form.size() * cfg.emerge_row_gap * 0.5 + 0.3, cfg.emerge_time)
	return count


## 爆瓶對玩家有利，所以第一次出現的特殊瓶身就是它。
func _pick_bottle(w: int) -> Yokai.Trait:
	if w < cfg.trait_from_round:
		return Yokai.Trait.NONE
	var chance := minf(cfg.trait_chance + (w - cfg.trait_from_round) * cfg.trait_chance_step, cfg.trait_chance_max)
	if randf() >= chance:
		return Yokai.Trait.NONE
	var pool: Array[Yokai.Trait] = [Yokai.Trait.BOMB]
	if w > cfg.trait_from_round:
		pool.append(Yokai.Trait.SWIFT)
	if w > cfg.trait_from_round + 2:
		pool.append(Yokai.Trait.IRON)
	return pool.pick_random()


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
