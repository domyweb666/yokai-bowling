class_name SnowGame
extends Node3D
## 滾雪球版的主流程：等手指 → 一路滾 → 衝向神社 → 神社飛走 → 結果。
## 沒有用物理引擎，碰撞只比距離，手機比較省。

enum State { READY, RUN, CHARGE, FLY, DONE }

const VIEW_AHEAD := 95.0

static var save_path := "user://snowball.cfg"


## 飛出去的碎頭
class Bit:
	var node: Node3D
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var life := 2.0


var cfg := SnowConfig.new()
var state := State.READY
var scene: SnowScene
var ball: SnowBall
var sfx: Sfx
var fx: Fx
var hud: SnowHud
var boss: SnowFoe

var spots: Array[SnowTrack.Spot] = []
var foes: Array[SnowFoe] = []
var bits: Array[Bit] = []
var eaten := 0
var bumps := 0
var best_radius := 0.0
var flown := 0
var run_time := 0.0
var target_x := 0.0
## 測試用固定的賽道，0 就是每次隨機
static var fixed_seed := 0

var _next_spot := 0
var _speed := 0.0
var _safe := 0.0
var _combo := 0
var _combo_left := 0.0
var _tier := 0
var _slow_until := 0
var _boss_vel := Vector3.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Engine.time_scale = 1.0
	Settings.load_file()
	scene = SnowScene.new()
	add_child(scene)
	scene.setup(cfg)
	sfx = Sfx.new()
	add_child(sfx)
	sfx.muted = not Settings.sound
	fx = Fx.new()
	add_child(fx)
	fx.prewarm()
	ball = SnowBall.new()
	add_child(ball)
	ball.setup(cfg)
	hud = SnowHud.new()
	add_child(hud)
	hud.restart_requested.connect(func() -> void: get_tree().reload_current_scene())
	hud.settings_changed.connect(func() -> void: sfx.muted = not Settings.sound)
	spots = SnowTrack.build(cfg, fixed_seed if fixed_seed != 0 else randi())

	# 大將守在神社前面
	var guard := SnowTrack.Spot.new()
	guard.d = cfg.length + 19.0
	guard.tier = 3
	boss = SnowFoe.new()
	add_child(boss)
	boss.setup(cfg, guard)
	boss.scale = Vector3.ONE * 1.9
	hud.set_progress(0.0)
	_spawn()
	ball.tick(0.016, Vector3.ZERO)
	scene.follow(ball.position, ball._shown)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and event.index == 0:
		start()
	elif event is InputEventScreenDrag and event.index == 0:
		var w := get_viewport().get_visible_rect().size.x
		steer(event.relative.x / w)


func start() -> void:
	if state != State.READY:
		return
	state = State.RUN
	_speed = cfg.speed_min
	hud.get_tree().create_timer(2.6).timeout.connect(hud.hide_hint)
	sfx.play("throw")


## 手指橫滑了幾個畫面寬。
func steer(amount: float) -> void:
	if state == State.RUN:
		target_x = clampf(target_x + amount * cfg.steer_per_screen, -_limit(), _limit())


func _limit() -> float:
	return maxf(cfg.half_width - ball.radius * 0.75, 1.0)


func progress() -> float:
	return -ball.position.z / cfg.length


func _process(delta: float) -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _slow_until:
		Engine.time_scale = 1.0
	_tick_bits(delta)
	match state:
		State.READY:
			_tick_foes(delta)
		State.RUN, State.CHARGE:
			_roll(delta)
		State.FLY:
			_fly(delta)


# ---------- 一路滾 ----------

func _roll(delta: float) -> void:
	run_time += delta
	_safe -= delta
	_combo_left -= delta
	if _combo_left <= 0.0:
		_combo = 0
	var grown := clampf((ball.radius - cfg.start_radius) / 2.2, 0.0, 1.0)
	var want := lerpf(cfg.speed_min, cfg.speed_max, grown)
	if state == State.CHARGE:
		want *= 1.7
		target_x = 0.0
	_speed = lerpf(_speed, want, 1.0 - exp(-3.2 * delta))
	target_x = clampf(target_x, -_limit(), _limit())
	var before := ball.position
	ball.position.x = lerpf(ball.position.x, target_x, 1.0 - exp(-cfg.steer_follow * delta))
	ball.position.z -= _speed * delta
	ball.tick(delta, ball.position - before)
	best_radius = maxf(best_radius, ball.radius)
	_spawn()
	_tick_foes(delta)
	_touch()
	scene.follow(ball.position, ball._shown)
	hud.set_progress(progress())
	if state == State.RUN and progress() >= 1.0:
		state = State.CHARGE
		hud.flash("衝啊！", Hud.GOLD)
		sfx.play("frenzy")
	elif state == State.CHARGE and ball.position.z - ball.radius <= boss.position.z + 1.0:
		_impact()


func _spawn() -> void:
	while _next_spot < spots.size() and spots[_next_spot].d < -ball.position.z + VIEW_AHEAD:
		var f := SnowFoe.new()
		add_child(f)
		SnowTrack.resolve(cfg, spots[_next_spot], _tier)
		f.setup(cfg, spots[_next_spot])
		f.set_edible(f.tier <= _tier)
		foes.append(f)
		_next_spot += 1


func _tick_foes(delta: float) -> void:
	for i in range(foes.size() - 1, -1, -1):
		var f := foes[i]
		if f.position.z > scene.cam.position.z + 1.0:
			f.queue_free()
			foes.remove_at(i)
		else:
			f.tick(delta, ball.position, ball.radius)
	if state != State.FLY:
		boss.tick(delta, ball.position, ball.radius)


func _touch() -> void:
	for i in range(foes.size() - 1, -1, -1):
		var f := foes[i]
		var dx := f.position.x - ball.position.x
		var dz := f.position.z - ball.position.z
		# 吃的判定寬一點，撞到的判定窄一點，都偏向玩家
		var reach := ball.radius + f.reach + (0.25 if f.edible else -0.2)
		if dx * dx + dz * dz > reach * reach:
			continue
		if f.edible:
			foes.remove_at(i)
			_eat(f)
		elif _safe <= 0.0:
			_bump(f)


func _eat(f: SnowFoe) -> void:
	var from := Vector3(f.position.x - ball.position.x, 0.3, f.position.z - ball.position.z)
	ball.stick(f.kind, f.size, cfg.tier_mass[f.tier], from)
	eaten += 1
	_combo += 1
	_combo_left = 0.7
	hud.set_count(eaten)
	sfx.play("seal", minf(0.85 + 0.045 * _combo, 2.1), -7.0)
	Settings.buzz(12, minf(0.25 + 0.03 * _combo, 0.8))
	if f.tier >= 1 or _combo % 3 == 0:
		fx.hit(f.position + Vector3.UP * f.size)
	if f.tier >= 2:
		sfx.play("boss_hit", 1.3, -4.0)
		scene.shake(0.4)
		fx.ring(f.position, YokaiKinds.color_of(f.kind), f.size * 1.5)
	f.queue_free()
	_check_tier()


## 變大到能吃下一級：紅圈全部熄掉，是這個玩法最爽的一刻。
func _check_tier() -> void:
	var t := cfg.top_tier(ball.radius)
	if t == _tier:
		return
	if t > _tier:
		hud.flash("%s也黏得動了！" % cfg.tier_unlock[t], Color(0.65, 1.0, 0.7))
		sfx.play("frenzy", 1.1 + 0.12 * t, -2.0)
		scene.shake(0.35)
		Settings.buzz(60, 0.8)
	_tier = t
	for f in foes:
		f.set_edible(f.tier <= _tier)


func _bump(f: SnowFoe) -> void:
	_safe = cfg.bump_safe_time
	bumps += 1
	_speed = cfg.bump_back
	var ratio := cfg.bump_loss
	var lose := maxf(ball.mass * ratio, cfg.bump_loss_min)
	var count := mini(maxi(int(ceil(eaten * ratio)), 1), eaten)
	eaten -= count
	for s in ball.shed(lose, mini(count, 16)):
		_throw_bit(s.kind, s.size, ball.position + ball.world_dir(s) * ball.radius, ball.world_dir(s) * 5.0 + Vector3(0, 7, 3))
	hud.set_count(eaten, true)
	if count > 0:
		fx.text(ball.position + Vector3.UP * (ball.radius + 1.0), "-%d" % count, Color(1.0, 0.4, 0.35), 150)
	fx.ring(f.position, Color(1, 0.2, 0.2), f.size)
	sfx.play("life_lost", 1.1)
	scene.shake(0.8)
	Settings.buzz(90, 1.0)
	# 往旁邊推開，回復速度時不會又撞同一隻
	var side := signf(ball.position.x - f.position.x)
	if side == 0.0:
		side = 1.0
	target_x = f.position.x + side * (ball.radius + f.reach + 0.6)
	if absf(target_x) > _limit():
		target_x = f.position.x - side * (ball.radius + f.reach + 0.6)
	_check_tier()


# ---------- 碎頭 ----------

func _throw_bit(kind: int, size: float, pos: Vector3, vel: Vector3) -> void:
	var b := Bit.new()
	b.node = YokaiKinds.make_head(kind)
	b.node.scale = Vector3.ONE * size
	b.node.position = pos
	b.vel = vel
	b.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	b.life = randf_range(1.6, 2.6)
	add_child(b.node)
	bits.append(b)


func _tick_bits(delta: float) -> void:
	for i in range(bits.size() - 1, -1, -1):
		var b := bits[i]
		b.life -= delta
		if b.life <= 0.0:
			b.node.queue_free()
			bits.remove_at(i)
			continue
		b.vel.y -= 18.0 * delta
		b.node.position += b.vel * delta
		b.node.rotation += b.spin * delta
		var low := 0.4 * b.node.scale.y
		if b.node.position.y < low and b.vel.y < 0.0:
			b.node.position.y = low
			b.vel = Vector3(b.vel.x * 0.7, -b.vel.y * 0.5, b.vel.z * 0.7)


# ---------- 結尾 ----------

func won() -> bool:
	return ball.mass >= cfg.smash_need


var _fly_t := 0.0
var _gate_from := Vector3.ZERO
var _gate_spin := Vector3.ZERO

func _impact() -> void:
	state = State.FLY
	_fly_t = 0.0
	_gate_from = scene.gate.position
	var ok := won()
	flown = cfg.fly_distance(ball.mass) if ok else 0
	# 球上的全部炸開
	var room := 45
	for s in ball.stuck:
		if room <= 0:
			break
		room -= 1
		var dir := ball.world_dir(s)
		_throw_bit(s.kind, s.size, ball.position + dir * ball.radius, dir * randf_range(6, 13) + Vector3(0, randf_range(5, 12), 2.0 if ok else 9.0))
	ball.visible = false
	boss.set_edible(true)
	hud.clear_flash()
	for r: float in [4.0, 8.0, 14.0]:
		fx.ring(boss.position, Hud.GOLD if ok else Color(0.7, 0.75, 0.9), r if ok else r * 0.4)
	fx.seal(ball.position, YokaiKinds.color_of(boss.kind))
	scene.shake(1.0)
	Settings.buzz(250, 1.0)
	sfx.play("boss_down", 0.8)
	if ok:
		_boss_vel = Vector3(9.0, 26.0, -34.0)
		sfx.play("boss_hit", 0.6)
		_slow(500)
	else:
		sfx.play("game_over")
		hud.flash("大將：就這？", Color(1.0, 0.5, 0.45))
	hud.hide_hint()


func _slow(ms: int) -> void:
	Engine.time_scale = 0.3
	_slow_until = Time.get_ticks_msec() + ms


## 神社被撞上天，越飛越小，最後變成一顆星星。
func _fly(delta: float) -> void:
	_fly_t += delta
	var gate := scene.gate
	if not won():
		boss.rotation.z = sin(_fly_t * 9.0) * 0.12
		if _fly_t > 2.0:
			_finish()
		return
	var t := clampf(_fly_t / 3.0, 0.0, 1.0)
	gate.position = _gate_from + Vector3(sin(t * 5.0) * 7.0, 120.0 * t - 25.0 * t * t, -230.0 * t)
	gate.rotation = Vector3(-t * 9.0, t * 5.0, t * 4.0)
	_boss_vel.y -= 12.0 * delta
	boss.position += _boss_vel * delta
	boss.rotation += Vector3(-9.0, 3.0, 5.0) * delta
	# 鏡頭跟著往上看
	var cam := scene.cam
	var look := cam.global_position.direction_to(gate.position)
	var now := -cam.global_basis.z
	cam.look_at(cam.global_position + now.slerp(look, 1.0 - exp(-5.0 * delta)))
	hud.set_meter(int(flown * ease(t, 0.6)))
	if t >= 1.0:
		gate.visible = false
		fx.text(gate.position.lerp(cam.global_position, 0.8), "★", Color(1, 1, 0.8), 500)
		sfx.play("seal", 2.0)
		hud.set_meter(flown)
		_finish()


func _finish() -> void:
	state = State.DONE
	var f := ConfigFile.new()
	f.load(save_path)
	var best := int(f.get_value("snow", "best", 0))
	var plays := int(f.get_value("snow", "plays", 0)) + 1
	var record := flown > best
	f.set_value("snow", "best", maxi(best, flown))
	f.set_value("snow", "plays", plays)
	f.save(save_path)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	var title := "神社飛了\n%s 公尺" % Hud.comma(flown) if flown > 0 else "神社\n動都沒動"
	var body := "黏了 %d 隻妖怪\n被撞掉 %d 次\n%s\n這台玩了 %d 次" % [eaten, bumps, "新紀錄！" if record else "最遠 %s 公尺" % Hud.comma(best), plays]
	hud.show_result(title, body, flown > 0)
