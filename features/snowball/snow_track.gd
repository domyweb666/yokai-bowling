class_name SnowTrack
extends RefCounted
## 排出一整條賽道的妖怪。每一段左右各擺一組：一邊安全但少，一邊多但有大妖怪守著。


class Spot:
	var x := 0.0
	## 離起點多遠
	var d := 0.0
	## 這一格最高可以是第幾級。真正出哪一級，等出場時看球多大
	var tier := 0
	## 擋路的：永遠比球吃得動的大一級
	var threat := false
	## 抽種類用的亂數，等級決定了才換算
	var pick := 0
	var kind := 0
	## 左右巡邏多寬，0 就是站著
	var patrol := 0.0


const THREAT := 99

var cfg: SnowConfig
var rng := RandomNumberGenerator.new()
var spots: Array[Spot] = []


static func build(config: SnowConfig, seed_value: int) -> Array[Spot]:
	var t := SnowTrack.new()
	t.cfg = config
	t.rng.seed = seed_value
	t._layout()
	t.spots.sort_custom(func(a: Spot, b: Spot) -> bool: return a.d < b.d)
	return t.spots


func _layout() -> void:
	# 開頭先給好吃的，第一口要在兩秒內
	_wedge(24.0, 0.0, 0)
	_line(36.0, -2.2, 0, 5)
	_line(36.0, 2.2, 0, 5)
	var d := 50.0
	var last := -1
	while d < cfg.length - 34.0:
		var s := d / cfg.length
		var eat := 0 if s < 0.17 else (1 if s < 0.42 else (2 if s < 0.7 else 3))
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var pick := rng.randi_range(0, 4)
		if pick == last:
			pick = (pick + 1) % 5
		last = pick
		match pick:
			0: d += _guarded(d, side, eat)
			1: d += _snake(d, side, eat)
			2: d += _split_wedge(d, side, eat)
			3: d += _wall(d, side, eat)
			4: d += _slalom(d, side, eat)
	# 進神社前最後一大群
	for x: float in [-3.4, 0.0, 3.4]:
		_wedge(cfg.length - 24.0, x, 1)


func _put(d: float, x: float, tier: int, patrol := 0.0) -> void:
	var p := Spot.new()
	p.d = d
	p.x = clampf(x, -cfg.half_width + 0.5, cfg.half_width - 0.5)
	p.threat = tier == THREAT
	p.tier = clampi(tier, 0, 3)
	p.pick = rng.randi() % 60
	p.patrol = patrol
	spots.append(p)


## 出場時才決定等級：不會因為輸過一次，後面就全是撞不動的。
static func resolve(config: SnowConfig, p: Spot, tier_now: int) -> void:
	p.tier = mini(tier_now + 1, 3) if p.threat else mini(p.tier, tier_now)
	var kinds: Array = config.tier_kinds[p.tier]
	p.kind = kinds[p.pick % kinds.size()]


## 混一點低一級的，畫面才不會只有同一種大小
func _mix(eat: int) -> int:
	return maxi(eat - (1 if rng.randf() < 0.55 else 0) - (1 if rng.randf() < 0.2 else 0), 0)


func _gap(tier: int) -> float:
	return 0.55 + cfg.tier_scale[tier] * 0.75


func _line(d: float, x: float, tier: int, n: int) -> float:
	for i in n:
		_put(d + i * _gap(tier) * 1.25, x, tier)
	return n * _gap(tier) * 1.25


## 保齡球的三角形，十隻
func _wedge(d: float, x: float, tier: int) -> float:
	var g := _gap(tier)
	for row in 4:
		for i in row + 1:
			_put(d + row * g, x + (i - row * 0.5) * g, tier)
	return 4.0 * g


## 一邊一條安全的線，另一邊一大群，門口站著一隻惹不起的
func _guarded(d: float, side: float, eat: int) -> float:
	_line(d + 2.0, side * 3.4, _mix(eat), 5)
	_put(d, -side * 2.6, THREAT)
	_wedge(d + 5.0, -side * 3.0, mini(_mix(eat), 1))
	if eat >= 2:
		_put(d + 9.0, -side * 4.2, eat)
	return 21.0


## 左右彎的一長串，跟著滑就全吃到
func _snake(d: float, side: float, eat: int) -> float:
	var n := 13
	for i in n:
		_put(d + i * 1.7, side * sin(i * 0.55) * 3.6, mini(_mix(eat), 2))
	_put(d + 11.0, -side * sin(6.5 * 0.55) * 3.6, THREAT)
	return n * 1.7 + 7.0


## 左右各一群，中間卡一隻大的，只能選一邊
func _split_wedge(d: float, side: float, eat: int) -> float:
	_put(d, 0.0, THREAT, 1.0 if eat > 0 else 0.0)
	_wedge(d + 4.0, side * 3.5, mini(eat, 1))
	_line(d + 4.0, -side * 3.5, eat, 3)
	return 21.0


## 橫排一整面，其中一段是大的
func _wall(d: float, side: float, eat: int) -> float:
	for row in 2:
		for i in 7:
			var x := (i - 3) * 1.65
			if side * x > 1.0:
				continue
			_put(d + row * 2.0, x, mini(_mix(eat), 1 + row))
	_put(d + 1.0, side * 3.4, THREAT)
	return 17.0


## 大妖怪一左一右擋路，好吃的在牠們之間
func _slalom(d: float, side: float, eat: int) -> float:
	for i in 3:
		var sx := side if i % 2 == 0 else -side
		_put(d + i * 9.0, sx * 2.9, THREAT, 0.8 if eat > 0 else 0.0)
		_line(d + i * 9.0 - 1.5, -sx * 3.0, _mix(eat), 4)
	return 33.0
