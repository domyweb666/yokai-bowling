class_name Thrower
extends Node3D
## 玩家操作：拖曳瞄準、放開投球；球還在滾的時候，按住左右滑可以讓球拐彎。

signal ball_thrown(ball: Ball)
signal aiming_changed(aiming: bool)

var cfg: GameConfig
var enabled := true
## 百鬼夜行中：球變大、冷卻變短，而且可以一直投，不會被拐彎搶走手指
var frenzy := false: set = set_frenzy

var _aiming := false: set = _set_aiming
var _steering := false
var _press_x := 0.0
var _aim_deg := 0.0
var _cooldown := 0.0
var _ball: Ball
var _preview: Node3D
var _arrow: Node3D


func setup(config: GameConfig) -> void:
	cfg = config
	position = Vector3(0.0, cfg.ball_radius, cfg.ball_start_z)
	_preview = Ball.make_visual(cfg.ball_radius)
	add_child(_preview)

	_arrow = _make_arrow()
	_arrow.visible = false
	add_child(_arrow)


## 瞄準箭頭：貼在球道上的一排虛線加箭頭，往 -Z 指。
func _make_arrow() -> Node3D:
	var root := Node3D.new()
	root.position.y = -cfg.ball_radius + 0.03
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.97, 0.85, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dash := BoxMesh.new()
	dash.size = Vector3(0.2, 0.02, 0.55)
	var head := PrismMesh.new()
	head.size = Vector3(0.75, 0.7, 0.02)
	for i in 7:
		var mi := MeshInstance3D.new()
		mi.mesh = dash if i < 6 else head
		mi.position.z = -1.0 - i * 1.0
		if i == 6:
			mi.rotation_degrees.x = -90.0
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


## 放棄目前的瞄準和拐彎（暫停時用），免得回來時球自己飛出去。
func cancel() -> void:
	_aiming = false
	_steering = false
	if is_instance_valid(_ball):
		_ball.steer = 0.0


func _set_aiming(on: bool) -> void:
	if on == _aiming:
		return
	_aiming = on
	aiming_changed.emit(on)


func set_frenzy(on: bool) -> void:
	frenzy = on
	if _preview != null:
		_preview.scale = Vector3.ONE * _ball_scale()
		_preview.position.y = cfg.ball_radius * (_ball_scale() - 1.0)
	if on:
		_cooldown = minf(_cooldown, cfg.frenzy_cooldown)


func _ball_scale() -> float:
	return cfg.frenzy_ball_scale if frenzy else 1.0


func can_throw() -> bool:
	return enabled and _cooldown <= 0.0


func _can_steer() -> bool:
	return is_instance_valid(_ball) and _ball.steerable


func aim_direction(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(sin(a), 0.0, -cos(a))


## 直接投一球（測試和自動示範也用這個）。
func throw_ball(deg: float) -> Ball:
	var ball := Ball.new()
	ball.setup(cfg, _ball_scale())
	get_parent().add_child(ball)
	ball.global_position = global_position + Vector3.UP * (ball.radius - cfg.ball_radius)
	ball.launch(aim_direction(deg))
	_ball = ball
	_cooldown = cfg.frenzy_cooldown if frenzy else cfg.throw_cooldown
	_preview.visible = false
	ball_thrown.emit(ball)
	return ball


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0 and enabled:
			_preview.visible = true
	_arrow.visible = _aiming
	if _aiming:
		_arrow.rotation.y = -deg_to_rad(_aim_deg)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	var width := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index != 0:
			return
		if touch.pressed:
			_press_x = touch.position.x
			if frenzy and can_throw():
				_aiming = true
				_aim_deg = 0.0
			elif _can_steer():
				_steering = true
			elif can_throw():
				_aiming = true
				_aim_deg = 0.0
		else:
			if _aiming:
				_aiming = false
				throw_ball(_aim_deg)
			if _steering:
				_steering = false
				if is_instance_valid(_ball):
					_ball.steer = 0.0
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index != 0:
			return
		var dx := drag.position.x - _press_x
		if _aiming:
			_aim_deg = clampf(dx / (width * 0.5), -1.0, 1.0) * cfg.aim_max_degrees
		elif _steering and _can_steer():
			_ball.steer = clampf(dx / (width * 0.25), -1.0, 1.0)
