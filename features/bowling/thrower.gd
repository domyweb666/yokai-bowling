class_name Thrower
extends Node3D
## 玩家操作：手指往上滑，球照著手指畫的那條線滾出去。
## 按在哪裡，球就從哪裡出發；線是彎的，球就跟著彎；滑得越快，球越快。

signal ball_thrown(ball: Ball)
## 每一顆真的上場的球，包含分身
signal ball_spawned(ball: Ball)
signal aiming_changed(aiming: bool)

## 預測線的點數和間距（公尺）
const DOTS := 16
const DOT_GAP := 1.15
## 算滑動速度時，只看放手前這麼久（秒）
const FLICK_TIME := 0.12


## 一球的投法。x＝出發的左右位置；球離起點 d 公尺時，左右位置是 x + slope*d + curve*d²，
## 超過 reach 之後沿切線直走。
class Shot:
	var x := 0.0
	var slope := 0.0
	var curve := 0.0
	var reach := 0.0
	var speed := 17.0

	func offset(d: float) -> float:
		var c := minf(d, reach)
		return x + slope * c + curve * c * c + (d - c) * (slope + 2.0 * curve * reach)


var cfg: GameConfig
var enabled := true
## 還有沒有球可以投，由 Rounds 決定
var has_ball := func() -> bool: return true
## 百鬼夜行中：球變大、冷卻變短
var frenzy := false: set = set_frenzy
## 這一關接下來還有幾球會帶分身
var clones_left := 0
## 手上這顆是哪種球，由 TurnRounds 的球袋決定
var ball_type := Ball.Type.SEAL: set = set_ball_type

var _aiming := false: set = _set_aiming
var _points: Array[Vector2] = []
var _times: Array[float] = []
var _start_x := 0.0
var _cooldown := 0.0
var _queued: Shot
var _preview: Node3D
var _path: Node3D
var _dots: Array[MeshInstance3D] = []


func setup(config: GameConfig) -> void:
	cfg = config
	# 球跟著手指走，不是物理物件，不需要補間
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = Vector3(0.0, cfg.ball_radius, cfg.ball_start_z)
	_preview = Ball.make_visual(cfg.ball_radius)
	add_child(_preview)
	_path = _make_path()
	_path.visible = false
	add_child(_path)
	refresh_ball()


## 貼在球道上的一串點，最後一個是箭頭。
func _make_path() -> Node3D:
	var root := Node3D.new()
	root.position.y = -cfg.ball_radius + 0.03
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.97, 0.85, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dash := BoxMesh.new()
	dash.size = Vector3(0.2, 0.02, 0.6)
	var head := PrismMesh.new()
	head.size = Vector3(0.8, 0.8, 0.02)
	for i in DOTS:
		var last := i == DOTS - 1
		var mi := MeshInstance3D.new()
		mi.mesh = head if last else dash
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		_dots.append(mi)
	return root


func _show_path(shot: Shot) -> void:
	_path.visible = shot != null
	if shot == null:
		return
	for i in DOTS:
		var d := 1.0 + i * DOT_GAP
		var x := shot.offset(d)
		_dots[i].position = Vector3(x, 0, -d)
		var yaw := -atan((shot.offset(d + 0.1) - x) / 0.1)
		_dots[i].basis = Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, -PI * 0.5) if i == DOTS - 1 else Basis.IDENTITY)
		_dots[i].visible = absf(x) < cfg.lane_width * 0.5


## 放棄目前這一劃（暫停時用），免得回來時球自己飛出去。
func cancel() -> void:
	_aiming = false
	_start_x = 0.0
	_queued = null
	_points.clear()
	_times.clear()
	_path.visible = false


func _set_aiming(on: bool) -> void:
	if on == _aiming:
		return
	_aiming = on
	aiming_changed.emit(on)


func set_frenzy(on: bool) -> void:
	frenzy = on
	refresh_ball()
	if on and cfg != null:
		_cooldown = minf(_cooldown, cfg.frenzy_cooldown)


func set_ball_type(t: Ball.Type) -> void:
	if t == ball_type:
		return
	ball_type = t
	if _preview != null:
		_preview.free()
		_preview = Ball.make_visual(cfg.ball_radius, "charm", t)
		_preview.visible = false
		add_child(_preview)
		refresh_ball()


## 分身球：撞到的地方往左右再射出兩顆小的。
func _on_split(ball: Ball) -> void:
	var dir := ball.travel_dir()
	var speed := maxf(ball.travel_speed(), cfg.throw_speed_min)
	for side: float in [-1.0, 1.0]:
		var twin := Ball.new()
		twin.setup(cfg, _ball_scale() * 0.75)
		var d := dir.rotated(Vector3.UP, deg_to_rad(-side * cfg.split_degrees))
		# 從母球後面一點出來，才不會卡進妖怪裡
		twin.position = ball.global_position - dir * 0.5 + dir.cross(Vector3.UP) * side * 0.7
		twin.position.x = clampf(twin.position.x, -_max_x(), _max_x())
		twin.position.y = twin.radius
		get_parent().add_child(twin)
		var shot := Shot.new()
		shot.slope = d.x / maxf(-d.z, 0.1)
		shot.speed = speed
		twin.launch(shot)
		ball_spawned.emit(twin)


## 球的大小變了（夜行、巨球符）就重新擺好。
func refresh_ball() -> void:
	if _preview != null:
		_preview.scale = Vector3.ONE * _ball_scale()
		_preview.position.y = cfg.ball_radius * (_ball_scale() - 1.0)


func _ball_scale() -> float:
	return cfg.ball_scale * (cfg.frenzy_ball_scale if frenzy else 1.0)


## 球最多能站到多旁邊，不會卡進護欄。
func _max_x() -> float:
	return minf(cfg.start_x_max, cfg.lane_width * 0.5 - cfg.ball_radius * _ball_scale() - 0.05)


func can_throw() -> bool:
	return enabled and _cooldown <= 0.0 and has_ball.call()


## 直直往某個角度投（測試、機器人用）。
func throw_ball(deg: float, from_x := 0.0) -> Ball:
	var shot := Shot.new()
	shot.x = from_x
	shot.slope = tan(deg_to_rad(deg))
	shot.speed = cfg.ball_speed
	return throw_shot(shot)


func throw_shot(shot: Shot) -> Ball:
	var ball := _spawn_ball(shot, _ball_scale(), ball_type)
	if clones_left > 0:
		clones_left -= 1
		for side: float in [-1.0, 1.0]:
			var twin := Shot.new()
			twin.x = clampf(shot.x + side * 0.75, -_max_x(), _max_x())
			twin.slope = shot.slope + side * 0.05
			twin.curve = shot.curve
			twin.reach = shot.reach
			twin.speed = shot.speed
			_spawn_ball(twin, _ball_scale() * 0.65)
	_cooldown = cfg.frenzy_cooldown if frenzy else cfg.throw_cooldown
	_preview.visible = false
	# 下一顆球回到中間等
	_start_x = 0.0
	ball_thrown.emit(ball)
	return ball


func _spawn_ball(shot: Shot, size: float, type := Ball.Type.SEAL) -> Ball:
	var ball := Ball.new()
	ball.setup(cfg, size, type)
	ball.split.connect(_on_split, CONNECT_DEFERRED)
	ball.position = Vector3(shot.x, ball.radius, position.z)
	get_parent().add_child(ball)
	ball.launch(shot)
	ball_spawned.emit(ball)
	return ball


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
	_preview.visible = can_throw()
	_preview.position.x = lerpf(_preview.position.x, _start_x, minf(delta * 25.0, 1.0))
	if _queued != null and can_throw():
		var shot := _queued
		_queued = null
		throw_shot(shot)
	if _aiming:
		_show_path(read_swipe())


# ---------- 手勢 ----------

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index != 0:
			return
		if touch.pressed:
			if not has_ball.call():
				return
			_points.clear()
			_times.clear()
			_add_point(touch.position)
			_aiming = true
		elif _aiming:
			_add_point(touch.position)
			var shot := read_swipe()
			cancel()
			if shot == null:
				return
			if can_throw():
				throw_shot(shot)
			else:
				# 上一球剛出手就滑了，等冷卻一到立刻投
				_queued = shot
	elif event is InputEventScreenDrag and _aiming:
		var drag := event as InputEventScreenDrag
		if drag.index == 0:
			_add_point(drag.position)


func _add_point(p: Vector2) -> void:
	# 往下拉就重新起算，所以可以先往後拉再往前推
	if _points.is_empty() or p.y >= _points[0].y:
		_points.clear()
		_times.clear()
		_start_x = _lane_x(p.x)
	_points.append(p)
	_times.append(Time.get_ticks_msec() / 1000.0)


## 球中心在畫面上的高度（像素）。
func _ball_row(cam: Camera3D) -> float:
	return cam.unproject_position(Vector3(0, 0, position.z)).y


## 畫面上的點對到球道地面。看得到地平線以上就回傳 INF。
func _to_ground(cam: Camera3D, p: Vector2) -> Vector3:
	var from := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	if dir.y > -0.02:
		return Vector3.INF
	return from - dir * (from.y / dir.y)


func _lane_x(screen_x: float) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	return clampf(_to_ground(cam, Vector2(screen_x, _ball_row(cam))).x, -_max_x(), _max_x())


## 把手指畫的線換算成一球。滑得太短就回傳 null（當作取消）。
func read_swipe() -> Shot:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _points.size() < 2:
		return null
	var height := get_viewport().get_visible_rect().size.y
	if _points[0].y - _points[-1].y < height * cfg.swipe_min:
		return null
	# 手指不一定剛好按在球上，把整條線上下平移到從球出發
	var shift := Vector2(0.0, _ball_row(cam) - _points[0].y)
	var origin := _to_ground(cam, _points[0] + shift)
	var us: Array[float] = []
	var ds: Array[float] = []
	for p in _points:
		var g := _to_ground(cam, p + shift)
		if g == Vector3.INF:
			continue
		var d := origin.z - g.z
		if d > 0.05 and d < cfg.swipe_far:
			ds.append(d)
			us.append(g.x - origin.x)
	if ds.is_empty():
		return null
	# 用拋物線去貼手指的線，頭尾一定吻合：u = U*t + c*(t² - t)，t = d / D
	var far := ds[-1]
	var side := us[-1]
	var num := 0.0
	var den := 0.0
	for i in ds.size():
		var t := ds[i] / far
		var b := t * t - t
		num += (us[i] - side * t) * b
		den += b * b
	var c := num / den if den > 0.0001 else 0.0
	# 手抖造成的一點點彎不算
	if absf(c) * 0.25 < far * 0.02:
		c = 0.0
	var shot := Shot.new()
	shot.x = _start_x
	shot.curve = clampf(c / (far * far), -cfg.curve_max, cfg.curve_max)
	shot.reach = far * 1.5
	var limit := tan(deg_to_rad(cfg.aim_max_degrees))
	shot.slope = clampf(side / far - shot.curve * far, -limit, limit)
	shot.speed = lerpf(cfg.throw_speed_min, cfg.throw_speed_max, clampf(inverse_lerp(cfg.flick_slow, cfg.flick_fast, _flick_speed(height)), 0.0, 1.0))
	return shot


## 放手前的滑動速度，單位是「每秒幾個畫面高」。
func _flick_speed(height: float) -> float:
	var last := _points.size() - 1
	var i := last
	while i > 0 and _times[last] - _times[i] < FLICK_TIME:
		i -= 1
	return _points[i].distance_to(_points[last]) / height / maxf(_times[last] - _times[i], 0.016)
