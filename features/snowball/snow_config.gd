class_name SnowConfig
extends RefCounted
## 滾雪球玩法的所有可調數值。要改手感先看這裡。

## 賽道多長（公尺）。45 秒上下
var length := 710.0
var half_width := 6.0

# ---------- 球 ----------
var start_radius := 0.55
## 半徑 = start_radius + grow * 份量的 0.4 次方。前面長很快，後面慢下來
var grow := 0.18
var speed_min := 13.0
var speed_max := 18.5
## 手指橫滑一個畫面寬，球移動幾公尺
var steer_per_screen := 15.0
## 球追上手指的速度，越大越黏手
var steer_follow := 13.0
## 球上最多畫幾隻，超過就把最舊的埋進去
var max_stuck := 100

# ---------- 妖怪，四個等級：小、中、大、巨 ----------
var tier_scale: Array[float] = [0.75, 1.15, 1.9, 2.9]
## 球的半徑到多少才黏得動
var tier_need: Array[float] = [0.0, 1.05, 1.7, 2.45]
## 黏到一隻加多少份量
var tier_mass: Array[float] = [1.0, 2.0, 5.0, 12.0]
## 每一級固定是哪幾種妖怪，玩家看長相就知道能不能吃（編號見 YokaiKinds.KINDS）
var tier_kinds: Array[Array] = [[1, 7, 6], [3, 4, 5], [2], [0]]
var tier_unlock: Array[String] = ["", "狐妖、貓又", "天狗", "連赤鬼"]

# ---------- 撞到太大的 ----------
var bump_loss := 0.2
var bump_loss_min := 4.0
var bump_safe_time := 1.1
## 撞到之後往回彈的速度
var bump_back := -7.0

# ---------- 結尾 ----------
## 份量不到這個數，撞不動大將
var smash_need := 45.0


func radius_for(mass: float) -> float:
	return start_radius + grow * pow(maxf(mass, 0.0), 0.4)


## 這個大小黏得動到第幾級
func top_tier(radius: float) -> int:
	var t := 0
	for i in tier_need.size():
		if radius >= tier_need[i]:
			t = i
	return t


## 神社飛多遠
func fly_distance(mass: float) -> int:
	return int(round(pow(mass, 1.35)))
