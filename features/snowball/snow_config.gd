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
var speed_max := 24.0
## 手指橫滑一個畫面寬，球移動幾公尺
var steer_per_screen := 15.0
## 球追上手指的速度，數字越小越沉。小球靈活，大球有慣性
var steer_follow_small := 16.0
var steer_follow_big := 8.0
## 半徑長到多少算全大，速度、轉向、鏡頭、滾動聲都照這個變
var full_radius := 2.75
## 越快視野拉得越開（度）
var fov_slow := 58.0
var fov_fast := 66.0
var fov_charge := 76.0
## 左右滑的時候鏡頭跟著斜多少（弧度）
var lean_max := 0.045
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
## 撞上的瞬間停頓幾毫秒
var bump_freeze_ms := 70

# ---------- 收服的球才會改到的（見 snow_balls.gd） ----------
## 開局就有多重
var start_mass := 0.0
## 離球邊多近的小妖怪會被吸過來（公尺），0 就是不吸
var pull := 0.0
var pull_speed := 16.0
## 前幾次撞到大妖怪直接頂飛
var shields := 0
## 連吃幾隻以後，每隻份量乘多少
var combo_need := 8
var combo_bonus := 1.0
## 大妖怪不會左右走
var frozen := false
## 大妖怪的碰撞範圍縮小多少（公尺），擦到邊不算撞
var graze := 0.2
## 每隔幾秒自動衝刺，0 就是不衝
var dash_every := 0.0
var dash_time := 1.4
var dash_speed := 1.5

# ---------- 結尾 ----------
## 大將一隻比一隻重，[哪一種妖怪, 幾斤]。球的份量要到這個數才撞得飛
var bosses: Array[Array] = [[1, 60], [7, 120], [6, 180], [3, 240], [4, 290], [5, 340], [2, 390], [0, 450]]
## 八隻都打完從頭再來一輪，每過一隻再重這麼多
var boss_extra := 25
## 每隻大將固定一條賽道，輸了重打是同一條，背得起來
var track_seed := 1200


func radius_for(mass: float) -> float:
	return start_radius + grow * pow(maxf(mass, 0.0), 0.4)


## 第幾隻大將（從 1 算起）要幾斤才撞得飛
func boss_need(level: int) -> int:
	var over := maxi(level - bosses.size(), 0)
	return int(bosses[mini(level, bosses.size()) - 1][1]) + over * boss_extra


func boss_kind(level: int) -> int:
	return bosses[(level - 1) % bosses.size()][0]


func boss_name(level: int) -> String:
	var again := "暴走" if level > bosses.size() else ""
	return again + YokaiKinds.name_of(boss_kind(level)) + "大將"


## 大將越後面越大隻
func boss_scale(level: int) -> float:
	return lerpf(1.3, 1.9, clampf((level - 1) / float(bosses.size() - 1), 0.0, 1.0))


## 長了多大，0 是剛開始，1 是全大
func grown(radius: float) -> float:
	return clampf((radius - start_radius) / (full_radius - start_radius), 0.0, 1.0)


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
