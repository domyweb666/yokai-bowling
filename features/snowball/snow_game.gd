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
## 現在打到第幾隻大將，從 1 算起
var level := 1
var need := 0
## 測試用：固定賽道、固定第幾隻大將，0 就是照正常玩
static var fixed_seed := 0
static var fixed_level := 0
## 測試用固定拿哪顆球，AUTO 就是照存檔
const AUTO := -2
static var fixed_ball := AUTO
## 這局用哪顆球，SnowBalls.PLAIN 是封印球
var ball_kind := SnowBalls.PLAIN

var _next_spot := 0
var _speed := 0.0
var _safe := 0.0
var _combo := 0
var _combo_left := 0.0
var _tier := 0
var _roll_sound: AudioStreamPlayer
var _seed := 0
var _shields := 0
var _dash := 0.0
var _dash_wait := 0.0
var _heavy := false
var _heavy_told := false
var _slow_until := 0
var _boss_vel := Vector3.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Engine.time_scale = 1.0
	Settings.load_file()
	level = fixed_level if fixed_level > 0 else maxi(int(_load_save().get_value("snow", "level", 1)), 1)
	need = cfg.boss_need(level)
	scene = SnowScene.new()
	add_child(scene)
	scene.setup(cfg)
	sfx = Sfx.new()
	add_child(sfx)
	sfx.muted = not Settings.sound
	_roll_sound = AudioStreamPlayer.new()
	var roll := preload("res://features/snowball/roll.wav") as AudioStreamWAV
	roll.loop_mode = AudioStreamWAV.LOOP_FORWARD
	roll.loop_end = roll.data.size() / 2
	_roll_sound.stream = roll
	add_child(_roll_sound)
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
	_seed = fixed_seed if fixed_seed != 0 else cfg.track_seed + level

	# 大將守在神社前面
	var guard := SnowTrack.Spot.new()
	guard.d = cfg.length + 19.0
	guard.tier = 3
	guard.kind = cfg.boss_kind(level)
	boss = SnowFoe.new()
	add_child(boss)
	boss.setup(cfg, guard)
	boss.scale = Vector3.ONE * cfg.boss_scale(level)
	hud.set_boss(level, cfg.boss_name(level), need)
	hud.set_progress(0.0)
	var mine := SnowBalls.owned(cfg, level)
	var chosen := fixed_ball if fixed_ball != AUTO else int(_load_save().get_value("snow", "ball", SnowBalls.PLAIN))
	if fixed_ball == AUTO and not mine.has(chosen):
		chosen = SnowBalls.PLAIN
	hud.build_picker(cfg, mine)
	hud.ball_picked.connect(_pick)
	equip(chosen)
	ball.tick(0.016, Vector3.ZERO)
	scene.follow(ball.position, ball._shown)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## 開局前換球。賽道重排一次，開局就比較大的球才會遇到對的妖怪。
func equip(kind: int) -> void:
	if state != State.READY:
		return
	ball_kind = kind
	SnowBalls.apply(cfg, kind)
	ball.dress(kind)
	ball.mass = cfg.start_mass
	ball.radius = cfg.radius_for(ball.mass)
	_tier = cfg.top_tier(ball.radius)
	_shields = cfg.shields
	_dash_wait = cfg.dash_every
	for f in foes:
		f.queue_free()
	foes.clear()
	_next_spot = 0
	spots = SnowTrack.build(cfg, _seed)
	_spawn()
	hud.set_weight(ball.mass)
	hud.show_ball(kind)


func _pick(kind: int) -> void:
	if state != State.READY or kind == ball_kind:
		return
	equip(kind)
	sfx.play("seal", 1.2)
	Settings.buzz(15)
	var save := _load_save()
	save.set_value("snow", "ball", kind)
	save.save(save_path)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and event.index == 0:
		# 點在選球那一排附近是要換球，不是要開始
		if not hud.on_picker(event.position):
			start()
	elif event is InputEventScreenDrag and event.index == 0:
		var w := get_viewport().get_visible_rect().size.x
		steer(event.relative.x / w)


func start() -> void:
	if state != State.READY:
		return
	state = State.RUN
	hud.hide_picker()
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
	var grown := cfg.grown(ball.radius)
	var want := lerpf(cfg.speed_min, cfg.speed_max, grown)
	if state == State.CHARGE:
		want *= 1.7
		target_x = 0.0
	elif cfg.dash_every > 0.0:
		_tick_dash(delta)
		if _dash > 0.0:
			want *= cfg.dash_speed
	_speed = lerpf(_speed, want, 1.0 - exp(-3.2 * delta))
	target_x = clampf(target_x, -_limit(), _limit())
	var before := ball.position
	ball.position.x = lerpf(ball.position.x, target_x, 1.0 - exp(-lerpf(cfg.steer_follow_small, cfg.steer_follow_big, grown) * delta))
	ball.position.z -= _speed * delta
	ball.tick(delta, ball.position - before)
	best_radius = maxf(best_radius, ball.radius)
	_spawn()
	_tick_foes(delta)
	_touch()
	scene.feel(delta, _speed, (ball.position.x - before.x) / maxf(delta, 0.0001), state == State.CHARGE or _dash > 0.0)
	scene.follow(ball.position, ball._shown)
	_rumble(grown)
	hud.set_progress(progress())
	if state == State.RUN and progress() >= 1.0:
		state = State.CHARGE
		hud.flash("衝啊！", Hud.GOLD)
		sfx.play("frenzy")
	elif state == State.CHARGE and ball.position.z - ball.radius <= boss.position.z + 1.0:
		_impact()


## 天狗球：時間到就衝一段，衝的時候擋路的全頂飛。
func _tick_dash(delta: float) -> void:
	if _dash > 0.0:
		_dash -= delta
		if _dash <= 0.0:
			_safe = maxf(_safe, 0.4)
		return
	_dash_wait -= delta
	if _dash_wait <= 0.0:
		_dash = cfg.dash_time
		_dash_wait = cfg.dash_every
		hud.flash("衝刺！", Hud.GOLD)
		sfx.play("frenzy", 1.3, -3.0)
		Settings.buzz(40, 0.6)


## 滾動聲：越大越沉、越快越響。
func _rumble(grown: float) -> void:
	_roll_sound.stream_paused = sfx.muted
	_roll_sound.pitch_scale = lerpf(1.5, 0.75, grown) * lerpf(0.85, 1.1, clampf(_speed / cfg.speed_max, 0.0, 1.0))
	_roll_sound.volume_db = lerpf(-20.0, -7.0, grown) if _speed > 0.0 else -40.0
	if not _roll_sound.playing:
		_roll_sound.play()


func _spawn() -> void:
	while _next_spot < spots.size() and spots[_next_spot].d < -ball.position.z + VIEW_AHEAD:
		var f := SnowFoe.new()
		add_child(f)
		SnowTrack.resolve(cfg, spots[_next_spot], _tier)
		f.setup(cfg, spots[_next_spot])
		f.set_edible(f.tier <= _tier)
		if cfg.frozen:
			f.freeze()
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
			if cfg.pull > 0.0 and f.edible and state == State.RUN:
				var gap := Vector2(f.position.x - ball.position.x, f.position.z - ball.position.z).length()
				if gap < ball.radius + f.reach + cfg.pull:
					f.position.x = move_toward(f.position.x, ball.position.x, cfg.pull_speed * delta)
	if state != State.FLY:
		boss.tick(delta, ball.position, ball.radius)


func _touch() -> void:
	for i in range(foes.size() - 1, -1, -1):
		var f := foes[i]
		var dx := f.position.x - ball.position.x
		var dz := f.position.z - ball.position.z
		# 吃的判定寬一點，撞到的判定窄一點，都偏向玩家
		var reach := ball.radius + f.reach + (0.25 if f.edible else -cfg.graze)
		if dx * dx + dz * dz > reach * reach:
			continue
		if f.edible:
			foes.remove_at(i)
			_eat(f)
		elif _dash > 0.0:
			foes.remove_at(i)
			_knock(f)
		elif _safe <= 0.0 and _shields > 0:
			_shields -= 1
			_safe = 0.4
			foes.remove_at(i)
			_knock(f)
			hud.flash("頂飛！還能頂 %d 次" % _shields, Hud.GOLD)
		elif _safe <= 0.0:
			_bump(f)


func _eat(f: SnowFoe) -> void:
	var from := Vector3(f.position.x - ball.position.x, 0.3, f.position.z - ball.position.z)
	eaten += 1
	_combo += 1
	var more := cfg.combo_bonus if _combo > cfg.combo_need else 1.0
	ball.stick(f.kind, f.size, cfg.tier_mass[f.tier] * more, from)
	if cfg.combo_bonus > 1.0 and _combo == cfg.combo_need + 1:
		fx.text(ball.position + Vector3.UP * (ball.radius + 1.0), "越吃越重", Hud.GOLD, 110)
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
	_check_weight()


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


## 把擋路的大妖怪頂飛，不會黏上來。
func _knock(f: SnowFoe) -> void:
	var side := signf(f.position.x - ball.position.x)
	_throw_bit(f.kind, f.size, f.position + Vector3.UP * f.size, Vector3((side if side != 0.0 else 1.0) * 9.0, 14.0, -_speed - 6.0))
	fx.ring(f.position, Hud.GOLD, f.size)
	sfx.play("boss_hit", 0.9)
	scene.shake(0.6)
	Settings.buzz(60, 0.9)
	f.queue_free()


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
	sfx.play("boss_hit", lerpf(1.2, 0.7, cfg.grown(ball.radius)), -2.0)
	_slow(cfg.bump_freeze_ms)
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
	_check_weight()


## 夠不夠重撞飛大將。夠了大將的紅圈就熄掉，看到球還會發抖。
func _check_weight() -> void:
	hud.set_weight(ball.mass)
	if won() == _heavy:
		return
	_heavy = won()
	boss.set_edible(_heavy)
	if _heavy and not _heavy_told:
		_heavy_told = true
		hud.flash("撞得動大將了！", Hud.GOLD)
		sfx.play("frenzy", 1.5, -2.0)
		Settings.buzz(60, 0.8)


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
	return ball.mass >= need


var _fly_t := 0.0
var _gate_from := Vector3.ZERO
var _gate_spin := Vector3.ZERO

func _impact() -> void:
	state = State.FLY
	_roll_sound.stop()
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
	boss.set_edible(ok)
	if ok:
		# 一撞飛就記下來，飛到一半關掉也算過關
		var save := _load_save()
		save.set_value("snow", "level", level + 1)
		# 新收服的直接換上，下一局馬上玩得到
		if level <= cfg.bosses.size():
			save.set_value("snow", "ball", cfg.boss_kind(level))
		save.save(save_path)
	hud.clear_flash()
	hud.hide_weight()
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


func _load_save() -> ConfigFile:
	var f := ConfigFile.new()
	f.load(save_path)
	return f


func _finish() -> void:
	state = State.DONE
	var f := _load_save()
	var best := int(f.get_value("snow", "best", 0))
	var plays := int(f.get_value("snow", "plays", 0)) + 1
	var record := flown > best
	f.set_value("snow", "best", maxi(best, flown))
	f.set_value("snow", "plays", plays)
	f.save(save_path)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	var me := int(ball.mass)
	var title := "神社飛了\n%s 公尺" % Hud.comma(flown)
	var body := "你 %d 斤，%s %d 斤\n黏了 %d 隻，被撞掉 %d 次\n%s\n這台玩了 %d 次" % [me, cfg.boss_name(level), need, eaten, bumps, "新紀錄！" if record else "最遠 %s 公尺" % Hud.comma(best), plays]
	if level <= cfg.bosses.size():
		body = "收服%s！\n%s\n\n%s" % [SnowBalls.name_of(cfg.boss_kind(level)), SnowBalls.text_of(cfg.boss_kind(level)), body]
	var next := "挑戰" + cfg.boss_name(level + 1)
	if not won():
		title = "還差 %d 斤" % (need - me)
		body = "%s %d 斤，你 %d 斤\n黏了 %d 隻，被撞掉 %d 次\n這台玩了 %d 次" % [cfg.boss_name(level), need, me, eaten, bumps, plays]
		next = "再滾一次"
	hud.show_result(title, body, won(), next)
