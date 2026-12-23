class_name SnowBalls
extends RefCounted
## 收服大將換來的球。一顆球就是改幾個 SnowConfig 的數值，要調能力改這裡。
## 有沒有收服不另外存檔，看打到第幾隻大將就知道。

## 一開始就有的封印球
const PLAIN := -1

## 妖怪編號 -> 說明和要改的數值（編號見 YokaiKinds.KINDS）
const LIST := {
	1: {"text": "轉向特別靈活", "set": {"steer_follow_small": 22.0, "steer_follow_big": 16.0}},
	7: {"text": "旁邊的小妖怪會被吸過來", "set": {"pull": 1.2}},
	6: {"text": "前兩次撞到大妖怪，直接頂飛", "set": {"shields": 2}},
	3: {"text": "連吃八隻以後，每隻更重", "set": {"combo_bonus": 1.25}},
	4: {"text": "開局就是大球，連天狗都黏得動", "set": {"start_mass": 110.0}},
	5: {"text": "滾得慢，大妖怪凍住，擦到邊沒事", "set": {"speed_max": 18.0, "fov_fast": 61.0, "frozen": true, "graze": 0.6}},
	2: {"text": "每七秒衝刺一次，擋路的全頂飛", "set": {"dash_every": 7.0}},
	0: {"text": "被撞到只掉一點點", "set": {"bump_loss": 0.07, "bump_loss_min": 1.0}},
}


static func name_of(kind: int) -> String:
	return "封印球" if kind == PLAIN else YokaiKinds.name_of(kind) + "球"


static func text_of(kind: int) -> String:
	return "普通的球，沒有特別能力" if kind == PLAIN else str(LIST[kind]["text"])


## 打到第 level 隻時，前面打贏的都收服了
static func owned(cfg: SnowConfig, level: int) -> Array[int]:
	var out: Array[int] = [PLAIN]
	for i in mini(level - 1, cfg.bosses.size()):
		out.append(cfg.bosses[i][0])
	return out


## 先還原上一顆改過的，再套這一顆。
static func apply(cfg: SnowConfig, kind: int) -> void:
	var base := SnowConfig.new()
	for k: int in LIST:
		for key: String in LIST[k]["set"]:
			cfg.set(key, base.get(key))
	if kind == PLAIN:
		return
	for key: String in LIST[kind]["set"]:
		cfg.set(key, LIST[kind]["set"][key])
