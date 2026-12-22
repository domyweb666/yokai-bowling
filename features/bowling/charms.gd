class_name Charms
extends RefCounted
## 過關後三選一的符咒。只在這一局有效，效果就是改這一局的 GameConfig 副本。
## 要加新符咒：LIST 加一筆，take() 加一個分支。

const LIST: Array[Dictionary] = [
	{"id": "ball", "icon": "備", "name": "備球符", "desc": "每關多 1 顆球", "max": 3, "color": Color(0.9, 0.3, 0.25)},
	{"id": "big", "icon": "巨", "name": "巨球符", "desc": "球變大", "max": 3, "color": Color(0.95, 0.55, 0.2)},
	{"id": "heavy", "icon": "重", "name": "重球符", "desc": "球更重，妖怪飛更遠", "max": 3, "color": Color(0.5, 0.5, 0.62)},
	{"id": "blast", "icon": "爆", "name": "爆裂符", "desc": "封印時炸得更大", "max": 3, "color": Color(1.0, 0.4, 0.15)},
	{"id": "thunder", "icon": "雷", "name": "雷符", "desc": "連鎖 x3 時\n劈掉另一對同類", "max": 2, "color": Color(0.95, 0.8, 0.2)},
	{"id": "clone", "icon": "分", "name": "分身符", "desc": "每關第一球\n多兩顆分身", "max": 2, "color": Color(0.65, 0.4, 0.95)},
	{"id": "fate", "icon": "緣", "name": "緣符", "desc": "被打飛的妖怪\n會飛向同類", "max": 2, "color": Color(0.95, 0.4, 0.65)},
	{"id": "bank", "icon": "彈", "name": "彈牆符", "desc": "球撞到護欄\n會加速", "max": 2, "color": Color(0.3, 0.7, 0.4)},
	{"id": "ice", "icon": "冰", "name": "冰符", "desc": "每次封印\n妖怪停下 1 秒", "max": 2, "color": Color(0.4, 0.75, 1.0)},
	{"id": "fire", "icon": "火", "name": "鬼火符", "desc": "妖力集得更快", "max": 2, "color": Color(0.4, 0.5, 1.0)},
	{"id": "lamp", "icon": "燈", "name": "燈油符", "desc": "點回一盞燈籠", "max": 99, "color": Color(1.0, 0.65, 0.25)},
]

## 回合制用的卡：兩種新球，加上在回合制還有用的符咒
const TURN_LIST: Array[Dictionary] = [
	{"id": "iron_ball", "icon": "鐵", "name": "鐵球", "desc": "很重，一路輾過去\n赤鬼一次就倒", "max": 2, "color": Color(0.42, 0.46, 0.55)},
	{"id": "split_ball", "icon": "分", "name": "分身球", "desc": "撞到第一隻\n就裂成三顆", "max": 2, "color": Color(0.2, 0.75, 0.85)},
	{"id": "big", "icon": "巨", "name": "巨球符", "desc": "球變大", "max": 3, "color": Color(0.95, 0.55, 0.2)},
	{"id": "blast", "icon": "爆", "name": "爆裂符", "desc": "同類相撞\n炸得更大", "max": 3, "color": Color(1.0, 0.4, 0.15)},
	{"id": "fate", "icon": "緣", "name": "緣符", "desc": "被打飛的妖怪\n會飛向同類", "max": 2, "color": Color(0.95, 0.4, 0.65)},
	{"id": "bank", "icon": "彈", "name": "彈牆符", "desc": "球撞到護欄\n會加速", "max": 2, "color": Color(0.3, 0.7, 0.4)},
	{"id": "fire", "icon": "火", "name": "鬼火符", "desc": "妖力集得更快", "max": 2, "color": Color(0.4, 0.5, 1.0)},
	{"id": "lamp", "icon": "燈", "name": "燈油符", "desc": "點回一盞燈籠", "max": 99, "color": Color(1.0, 0.65, 0.25)},
]

var cfg: GameConfig
## 每種拿了幾張
var levels := {}


func _init(config: GameConfig) -> void:
	cfg = config


func level(id: String) -> int:
	return int(levels.get(id, 0))


func total() -> int:
	var n := 0
	for v: int in levels.values():
		n += v
	return n


## 抽三張不重複的。燈籠有缺才會出現燈油符。
func draw(lamp_missing: bool) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for c in TURN_LIST if cfg.turn_mode else LIST:
		if level(c.id) < int(c.max) and (c.id != "lamp" or lamp_missing):
			pool.append(c)
	pool.shuffle()
	return pool.slice(0, 3)


## 燈油符由 Main 處理（要動到命數），這裡只記張數。
func take(id: String) -> void:
	levels[id] = level(id) + 1
	match id:
		"ball":
			cfg.extra_balls += 1
		"big":
			cfg.ball_scale *= 1.15
		"heavy":
			cfg.ball_mass *= 1.35
		"blast":
			cfg.shock_radius *= 1.22
			cfg.shock_impulse *= 1.12
			cfg.turn_burst_radius *= 1.22
			cfg.turn_burst_impulse *= 1.12
		"thunder":
			cfg.thunder_chain = 3 if level(id) == 1 else 2
		"clone":
			cfg.clone_throws += 1
		"fate":
			cfg.fate_pull += 7.0
		"bank":
			cfg.bank_boost += 0.3
		"ice":
			cfg.ice_time += 1.0
		"fire":
			cfg.frenzy_gain *= 1.4
			cfg.turn_frenzy_gain *= 1.4
			cfg.frenzy_chain_bonus *= 1.4
