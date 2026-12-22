class_name Main
extends Node3D
## 把各個系統接起來。規則本身寫在各自的檔案裡，這裡只負責組裝和轉接訊號。

const CONFIG_PATH := "res://config/default_config.tres"

var cfg: GameConfig
var field: Node3D
var thrower: Thrower
var spawner: WaveSpawner
var seals: SealSystem
var score: ScoreKeeper
var hud: Hud
var frenzy: Frenzy
var rounds: Rounds
var charms: Charms

var scene: ShrineScene
var sfx: Sfx
var fx: Fx

var _wisps: FrenzyFx
var _ice := 0.0
var _slow_until := 0
## 模擬工具會關掉，結果才能重現
var slow_motion_on := true


func _ready() -> void:
	Engine.time_scale = 1.0
	# 用副本：符咒只改這一局的數值
	cfg = (load(CONFIG_PATH) as GameConfig).duplicate() as GameConfig
	charms = Charms.new(cfg)
	Settings.load_file()
	cfg.turn_mode = Settings.turn_mode
	scene = ShrineScene.new()
	add_child(scene)
	scene.setup(cfg)

	sfx = Sfx.new()
	add_child(sfx)
	sfx.muted = not Settings.sound

	fx = Fx.new()
	fx.default_radius = cfg.shock_radius
	add_child(fx)
	# 先把特效畫過一遍，第一次撞擊才不會頓
	fx.prewarm()

	field = Node3D.new()
	field.name = "Field"
	add_child(field)

	score = ScoreKeeper.new()
	score.setup(cfg)
	add_child(score)

	seals = SealSystem.new()
	seals.setup(cfg)
	add_child(seals)

	spawner = WaveSpawner.new()
	spawner.setup(cfg, field)
	spawner.exit_pos = scene.gate.exit_point()
	add_child(spawner)

	thrower = Thrower.new()
	thrower.setup(cfg)
	add_child(thrower)

	frenzy = Frenzy.new()
	frenzy.setup(cfg)
	add_child(frenzy)

	var turns: TurnRounds = TurnRounds.new() if cfg.turn_mode else null
	rounds = turns if turns != null else Rounds.new()
	rounds.setup(cfg, spawner, frenzy)
	add_child(rounds)
	thrower.has_ball = rounds.can_throw

	hud = Hud.new()
	hud.turn_mode = cfg.turn_mode
	add_child(hud)
	hud.bind_frenzy(frenzy)

	spawner.yokai_spawned.connect(_on_yokai_spawned)
	spawner.boss_spawned.connect(_on_boss_spawned)
	rounds.round_started.connect(_on_round_started)
	rounds.balls_changed.connect(hud.set_balls)
	rounds.rush_started.connect(_on_rush)
	rounds.round_ended.connect(_on_round_ended)
	rounds.ready_for_next.connect(_on_ready_for_next)
	if turns != null:
		turns.bag_changed.connect(_on_bag_changed)
		turns.stepped.connect(_on_stepped)
		seals.bursted.connect(_on_burst)
	hud.charm_picked.connect(_on_charm_picked)
	frenzy.started.connect(_on_frenzy_started)
	frenzy.ended.connect(_on_frenzy_ended)
	seals.sealed.connect(_on_sealed)
	score.changed.connect(func() -> void: hud.refresh(score))
	score.game_over.connect(_on_game_over)
	thrower.ball_thrown.connect(_on_ball_thrown)
	thrower.ball_spawned.connect(_on_ball_spawned)
	thrower.aiming_changed.connect(hud.set_aiming)
	hud.restart_requested.connect(_on_restart)
	hud.pause_changed.connect(_on_pause_changed)
	hud.settings_changed.connect(func() -> void: sfx.muted = not Settings.sound)
	hud.refresh(score)


func _on_ball_bumped(b: Ball) -> void:
	sfx.play("hit", 0.62, -7.0)
	fx.hit(b.global_position + Vector3(signf(b.global_position.x) * b.radius, 0, 0))
	scene.shake(0.15)
	Settings.buzz(15, 0.4)


func _on_ball_spawned(b: Ball) -> void:
	b.bumped.connect(_on_ball_bumped)
	b.linked.connect(func(a: Yokai, y: Yokai) -> void:
		if not a.is_gone() and not y.is_gone():
			fx.seal(a.global_position, YokaiKinds.color_of(a.kind))
		seals.link(a, y))


func _on_ball_thrown(_b: Ball) -> void:
	rounds.on_throw()
	hud.on_throw()
	sfx.play("throw", randf_range(0.92, 1.08), -4.0)


func _on_restart() -> void:
	# 玩到一半重來，這局的高分也要算數
	score.save_best()
	get_tree().reload_current_scene()


func _on_pause_changed(paused: bool) -> void:
	if paused:
		thrower.cancel()


func _on_ball_hit(y: Yokai) -> void:
	sfx.play("hit", randf_range(0.9, 1.15))
	fx.hit(y.global_position + Vector3.UP * 0.4)
	scene.shake(0.12)
	Settings.buzz(12, 0.3)


func _on_yokai_spawned(y: Yokai) -> void:
	y.ball_hit.connect(_on_ball_hit)
	y.same_kind_hit.connect(seals.request)
	y.left_field.connect(_on_left_field)
	y.crossed_line.connect(_on_crossed_line)
	y.armor_broken.connect(_on_armor_broken)
	y.exploded.connect(_on_bomb)
	y.felled.connect(_on_felled)


func _process(delta: float) -> void:
	if _ice > 0.0:
		_ice -= delta
	cfg.march_scale = 0.0 if _ice > 0.0 else 1.0
	# 回合制的夜行算球數，不倒數
	frenzy.hold = cfg.turn_mode or (rounds.active and rounds.state != Rounds.State.PLAY)
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _slow_until:
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## 精彩的瞬間放慢一下。
func _slow_motion(ms: int) -> void:
	if not slow_motion_on:
		return
	Engine.time_scale = 0.35
	_slow_until = Time.get_ticks_msec() + ms


func _on_armor_broken(y: Yokai) -> void:
	sfx.play("boss_hit", 1.4, -4.0)
	fx.ring(y.global_position, Color(0.7, 0.75, 0.9), 0.9)
	# 回合制一次會裂好幾隻，字會疊成一團
	if not cfg.turn_mode:
		fx.text(y.global_position + Vector3.UP * 1.5, "裂開了", Color(0.85, 0.9, 1.0))


func _on_bomb(y: Yokai) -> void:
	var pos := y.global_position
	var radius := cfg.turn_bomb_radius if cfg.turn_mode else cfg.bomb_radius
	fx.ring(pos, Color(1.0, 0.6, 0.15), radius)
	sfx.play("boss_down", 1.5, -4.0)
	scene.shake(0.5)
	Settings.buzz(50, 0.8)
	seals.shockwave(pos, radius, cfg.bomb_impulse, cfg.bomb_up)


## 回合制：撞倒一隻就收伏一隻，同一球裡越後面的分數越高、音越高。
func _on_felled(y: Yokai) -> void:
	if not is_instance_valid(y):
		return
	score.on_sealed()
	frenzy.add(cfg.turn_frenzy_gain)
	sfx.play("seal", minf(0.9 + 0.07 * score.chain, 2.0), -5.0)
	fx.seal(y.global_position, YokaiKinds.color_of(y.kind))
	# 連著倒時隔幾隻才飄一次字，不然會疊成一團
	if score.chain <= 2 or score.chain % 4 == 0:
		fx.text(y.global_position + Vector3.UP * 1.2, "+%d" % score.last_gain, Color(1, 0.9, 0.4), mini(70 + 6 * score.chain, 150))
	scene.shake(minf(0.12 + 0.04 * score.chain, 0.7))
	Settings.buzz(20, minf(0.3 + 0.06 * score.chain, 1.0))
	if rounds.active and _none_standing():
		_slow_motion(450)


func _none_standing() -> bool:
	if not get_tree().get_nodes_in_group("boss").is_empty():
		return false
	for n in get_tree().get_nodes_in_group("yokai"):
		if not (n as Yokai).has_fallen():
			return false
	return true


func _on_burst(pos: Vector3, kind: int) -> void:
	sfx.play("boss_down", 1.7, -6.0)
	fx.ring(pos, YokaiKinds.color_of(kind), cfg.turn_burst_radius)
	scene.shake(0.35)


func _on_bag_changed(queue: Array[Ball.Type]) -> void:
	thrower.ball_type = queue[0]
	hud.set_queue(queue)


func _on_stepped(danger: bool) -> void:
	sfx.play("hit", 0.55, -8.0)
	scene.shake(0.12)
	if danger:
		hud.flash("再一步就過線！", Color(1.0, 0.4, 0.35))


func _on_rush() -> void:
	hud.flash("沒球了！衝過來了", Color(1.0, 0.4, 0.35))
	sfx.play("boss_appear", 1.2)


func _on_round_ended(thrown: int, left: int, clean: bool) -> void:
	thrower.cancel()
	if score.is_over or not clean:
		return
	var gain := cfg.clear_score + left * cfg.ball_left_score
	var title := "過關"
	if thrown == 1:
		gain += cfg.strike_score
		title = "全倒！"
	elif thrown == 2:
		gain += cfg.spare_score
		title = "補中！"
	if thrown <= 2:
		scene.shake(0.8)
		sfx.play("frenzy", 1.3)
	if rounds.is_night_end():
		gain += cfg.night_score
		title = "天亮了！"
		score.add_life()
	score.on_field_cleared(gain)
	hud.flash("%s\n+%s" % [title, Hud.comma(gain)], Color(1.0, 0.85, 0.35))


func _on_ready_for_next(clean: bool) -> void:
	if score.is_over:
		return
	# 沒過關也給挑，只是少一張，免得一輸就翻不了身
	var cards := charms.draw(score.lives < cfg.lives).slice(0, 3 if clean else 2)
	if cards.is_empty():
		rounds.start_next()
	else:
		hud.show_charms(cards, charms)


func _on_charm_picked(id: String) -> void:
	charms.take(id)
	if id == "iron_ball":
		(rounds as TurnRounds).upgrade_bag(Ball.Type.IRON)
	elif id == "split_ball":
		(rounds as TurnRounds).upgrade_bag(Ball.Type.SPLIT)
	if id == "lamp":
		score.add_life()
	thrower.refresh_ball()
	fx.default_radius = cfg.shock_radius
	sfx.play("seal", 1.3)
	rounds.start_next()


func _on_round_started(wave: int) -> void:
	hud.set_round(rounds.night(), rounds.round_in_night(), cfg.rounds_per_night)
	thrower.clones_left = cfg.clone_throws
	scene.gate.flare()
	if spawner.is_boss_wave(wave):
		hud.flash("大將來襲", Color(1.0, 0.45, 0.4))
		sfx.play("boss_appear")


func _on_boss_spawned(b: Boss) -> void:
	b.damaged.connect(_on_boss_damaged)
	b.defeated.connect(_on_boss_defeated)
	b.crossed_line.connect(_on_boss_crossed)


func _boss_top(b: Boss) -> Vector3:
	return b.global_position + Vector3.UP * (YokaiKinds.HEAD_Y * cfg.boss_scale)


func _on_boss_damaged(b: Boss) -> void:
	fx.ring(_boss_top(b), Color(1.0, 0.9, 0.9))
	if not b.is_gone():
		sfx.play("boss_hit")
	scene.shake(0.45)
	Settings.buzz(40, 0.8)


func _on_boss_defeated(b: Boss) -> void:
	var pos := b.global_position
	score.on_boss_defeated()
	sfx.play("boss_down")
	scene.shake(1.0)
	Settings.buzz(120, 1.0)
	frenzy.add(cfg.boss_frenzy_gain)
	seals.shockwave.call_deferred(Vector3(pos.x, Yokai.STAND_Y, pos.z), cfg.boss_shock_radius, cfg.boss_shock_impulse, cfg.boss_shock_up)
	fx.ring(pos, YokaiKinds.color_of(b.kind), cfg.boss_shock_radius)
	fx.text(_boss_top(b) + Vector3.UP, "大將擊破 +%d" % cfg.boss_score, Color(1, 0.8, 0.3))


func _on_boss_crossed(b: Boss) -> void:
	var pos := b.global_position
	b.queue_free()
	if not _lose_lamp(cfg.boss_line_damage):
		return
	sfx.play("life_lost", 0.8)
	scene.shake(0.8)
	Settings.buzz(90, 0.9)
	fx.ring(pos, Color(1, 0.2, 0.2), cfg.boss_shock_radius)


func _on_frenzy_started() -> void:
	thrower.frenzy = true
	hud.flash("百鬼夜行！")
	sfx.play("frenzy")
	sfx.set_music_speed(1.22)
	_wisps = FrenzyFx.new()
	_wisps.setup(cfg)
	add_child(_wisps)
	scene.set_frenzy(true)


func _on_frenzy_ended() -> void:
	thrower.frenzy = false
	sfx.set_music_speed(1.0)
	if is_instance_valid(_wisps):
		_wisps.queue_free()
	_wisps = null
	scene.set_frenzy(false)


func _on_sealed(pos: Vector3, kind: int) -> void:
	score.on_sealed()
	frenzy.on_sealed(score.chain)
	# 連鎖越高音越高，最多升一個八度
	sfx.play("seal", minf(1.0 + 0.12 * (score.chain - 1), 2.0))
	var text := "+%d" % score.last_gain
	if score.chain >= 2:
		text += "  x%d" % score.chain
	fx.seal(pos, YokaiKinds.color_of(kind))
	fx.text(pos + Vector3.UP * 1.2, text, Color(1, 0.9, 0.4), mini(96 + 10 * (score.chain - 1), 170))
	# 連鎖越高震得越大
	scene.shake(minf(0.2 + 0.06 * score.chain, 0.7))
	Settings.buzz(25, minf(0.4 + 0.1 * score.chain, 1.0))
	if score.chain >= 3:
		_slow_motion(220)
	if score.chain >= cfg.chain_refund and rounds.refund():
		fx.text(pos + Vector3.UP * 2.2, "撿回一球", Color(0.6, 1.0, 0.7))
	if cfg.ice_time > 0.0:
		_ice = cfg.ice_time
	# 劈雷自己也會讓連鎖往上加，所以隔一幀再劈，不會一口氣遞迴下去
	if cfg.thunder_chain > 0 and score.chain % cfg.thunder_chain == 0:
		_thunder.call_deferred()


func _thunder() -> void:
	if seals.strike_pair():
		sfx.play("boss_hit", 1.6)


func _on_left_field(y: Yokai) -> void:
	var pos := y.global_position
	y.vanish()
	score.on_ring_out()
	sfx.play("ringout", randf_range(0.9, 1.1), -5.0)
	pos.y = 0.6
	pos.x = clampf(pos.x, -cfg.lane_width * 0.5, cfg.lane_width * 0.5)
	fx.text(pos, "+%d" % cfg.ringout_score, Color(0.8, 0.9, 1.0))


## 有妖怪過線。回傳有沒有真的滅燈籠。
func _lose_lamp(amount: int) -> bool:
	if rounds is TurnRounds:
		(rounds as TurnRounds).on_line_crossed()
	if rounds.state == Rounds.State.RUSH:
		if rounds.rush_paid:
			return false
		rounds.rush_paid = true
		amount = 1
	return score.on_crossed_line(amount)


func _on_crossed_line(y: Yokai) -> void:
	var pos := y.global_position
	y.vanish()
	if not _lose_lamp(1):
		return
	sfx.play("life_lost")
	scene.shake(0.8)
	Settings.buzz(90, 0.9)
	fx.ring(pos, Color(1, 0.2, 0.2))


func _on_game_over() -> void:
	thrower.enabled = false
	thrower.cancel()
	rounds.active = false
	frenzy.stop()
	sfx.play("game_over")
	sfx.fade_music(-26.0)
	hud.show_game_over(score, rounds.night(), rounds.round_in_night())

