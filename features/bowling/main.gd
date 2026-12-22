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

var scene: ShrineScene
var sfx: Sfx
var fx: Fx

var _wisps: FrenzyFx


func _ready() -> void:
	cfg = load(CONFIG_PATH) as GameConfig
	Settings.load_file()
	scene = ShrineScene.new()
	add_child(scene)
	scene.setup(cfg)

	sfx = Sfx.new()
	add_child(sfx)
	sfx.muted = not Settings.sound

	fx = Fx.new()
	fx.default_radius = cfg.shock_radius
	add_child(fx)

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

	hud = Hud.new()
	add_child(hud)
	hud.bind_frenzy(frenzy)

	spawner.yokai_spawned.connect(_on_yokai_spawned)
	spawner.boss_spawned.connect(_on_boss_spawned)
	spawner.wave_started.connect(_on_wave_started)
	frenzy.started.connect(_on_frenzy_started)
	frenzy.ended.connect(_on_frenzy_ended)
	seals.sealed.connect(_on_sealed)
	score.changed.connect(func() -> void: hud.refresh(score))
	score.game_over.connect(_on_game_over)
	thrower.ball_thrown.connect(_on_ball_thrown)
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


func _on_ball_thrown(b: Ball) -> void:
	b.bumped.connect(_on_ball_bumped)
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


func _on_wave_started(wave: int) -> void:
	hud.set_wave(wave)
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
	score.on_crossed_line(cfg.boss_line_damage)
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
	if spawner.active and spawner.is_field_empty():
		score.on_field_cleared()
		hud.flash("全部封印 +%d" % cfg.clear_score, Color(1.0, 0.85, 0.35))


func _on_left_field(y: Yokai) -> void:
	var pos := y.global_position
	y.vanish()
	score.on_ring_out()
	sfx.play("ringout", randf_range(0.9, 1.1), -5.0)
	pos.y = 0.6
	pos.x = clampf(pos.x, -cfg.lane_width * 0.5, cfg.lane_width * 0.5)
	fx.text(pos, "+%d" % cfg.ringout_score, Color(0.8, 0.9, 1.0))


func _on_crossed_line(y: Yokai) -> void:
	var pos := y.global_position
	y.vanish()
	score.on_crossed_line()
	sfx.play("life_lost")
	scene.shake(0.8)
	Settings.buzz(90, 0.9)
	fx.ring(pos, Color(1, 0.2, 0.2))


func _on_game_over() -> void:
	thrower.enabled = false
	spawner.active = false
	frenzy.stop()
	sfx.play("game_over")
	sfx.fade_music(-26.0)
	hud.show_game_over(score)

