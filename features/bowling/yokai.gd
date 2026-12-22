class_name Yokai
extends RigidBody3D
## 一隻妖怪：共用瓶身＋可替換的頭。只管自己的物理狀態，
## 封印、計分由外面聽訊號處理。

signal same_kind_hit(a: Yokai, b: Yokai)
signal left_field(yokai: Yokai)
signal crossed_line(yokai: Yokai)
signal ball_hit(yokai: Yokai)

enum State { STANDING, TUMBLING, DOWN, GETTING_UP, GONE, EMERGING }

const STAND_Y := 0.5
const BODY_RADIUS := 0.28

var cfg: GameConfig
var kind := 0
var advance_speed := 0.8
var state := State.STANDING

var _prev_speed := 0.0
var _rest_timer := 0.0
var _down_timer := 0.0
var _tween: Tween


func setup(config: GameConfig, yokai_kind: int, speed: float) -> void:
	cfg = config
	kind = yokai_kind
	advance_speed = speed
	mass = cfg.yokai_mass
	contact_monitor = true
	collision_mask = 3
	max_contacts_reported = 6
	can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = cfg.yokai_bounce
	physics_material_override = pm
	add_to_group("yokai")

	var body_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = 1.0
	body_shape.shape = capsule
	add_child(body_shape)

	var head_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = YokaiKinds.HEAD_RADIUS
	head_shape.shape = sphere
	head_shape.position.y = YokaiKinds.HEAD_Y
	add_child(head_shape)

	var body_mesh := MeshInstance3D.new()
	body_mesh.mesh = PinMesh.get_mesh()
	body_mesh.material_override = PinMesh.material(Color(0.97, 0.95, 0.93))
	add_child(body_mesh)

	# 頭部掛點：所有頭都接在這裡
	var socket := Node3D.new()
	socket.name = "HeadSocket"
	socket.position.y = YokaiKinds.HEAD_Y
	add_child(socket)
	socket.add_child(YokaiKinds.make_head(kind))

	body_entered.connect(_on_body_entered)


func speed() -> float:
	return maxf(_prev_speed, linear_velocity.length())


## 被打飛、還在快速移動中。只有這種狀態碰到同類才會封印。
func is_flying() -> bool:
	return state == State.TUMBLING and speed() >= cfg.seal_min_speed


func is_gone() -> bool:
	return state == State.GONE


## 從神社門口跑到自己的隊形位置。路上不會被撞，到位才開始往前走。
func emerge(from: Vector3, delay: float, sec: float) -> void:
	var slot := position
	var layer := collision_layer
	state = State.EMERGING
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	position = from + Vector3.UP * STAND_Y
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_interval(delay)
	_tween.tween_method(func(t: float) -> void: position = emerge_path(from, slot, t, STAND_Y), 0.0, 1.0, sec)
	_tween.tween_callback(func() -> void:
		_tween = null
		position = slot
		collision_layer = layer
		collision_mask = 3
		freeze = false
		linear_velocity = Vector3.ZERO
		state = State.STANDING)


## 出門的路線：先直直衝出門口，再散開到自己那一格，一路蹦蹦跳跳。
static func emerge_path(from: Vector3, slot: Vector3, t: float, stand_y: float) -> Vector3:
	var p := from.lerp(slot, t)
	p.x = lerpf(from.x, slot.x, smoothstep(0.2, 1.0, t))
	var ground := from.y * (1.0 - smoothstep(0.1, 0.35, t))
	p.y = ground + stand_y + absf(sin(t * PI * 4.0)) * 0.55 * (1.0 - t * 0.5)
	return p


func knock(impulse: Vector3) -> void:
	if state == State.GONE or state == State.EMERGING:
		return
	if _tween:
		_tween.kill()
		_tween = null
	freeze = false
	state = State.TUMBLING
	_rest_timer = 0.0
	apply_central_impulse(impulse)
	var flat := Vector3(impulse.x, 0.0, impulse.z)
	if flat.length() > 0.01:
		var axis := Vector3.UP.cross(flat.normalized())
		apply_torque_impulse(axis * cfg.knock_spin * randf_range(0.6, 1.2))
	_prev_speed = maxf(_prev_speed, impulse.length() / mass)


func vanish() -> void:
	if state == State.GONE:
		return
	state = State.GONE
	remove_from_group("yokai")
	queue_free()


func _physics_process(delta: float) -> void:
	if state == State.GONE or state == State.EMERGING:
		return
	var v := linear_velocity.length()
	match state:
		State.STANDING:
			if global_position.z > cfg.warn_line_z:
				crossed_line.emit(self)
				return
		State.TUMBLING:
			if v < cfg.rest_speed:
				_rest_timer += delta
				if _rest_timer >= cfg.rest_time:
					state = State.DOWN
					_down_timer = 0.0
			else:
				_rest_timer = 0.0
		State.DOWN:
			_down_timer += delta
			if _down_timer >= cfg.getup_delay:
				_get_up()
	if global_position.y < cfg.fall_out_y:
		left_field.emit(self)
		return
	_prev_speed = v


## 站著的時候有沒有被球或飛過來的妖怪撞到。
func _struck(s: PhysicsDirectBodyState3D) -> bool:
	for i in s.get_contact_count():
		var other := s.get_contact_collider_object(i)
		if other is Ball:
			return true
		if other is Yokai:
			var y := other as Yokai
			if not y.is_gone() and y.state != State.STANDING and y.state != State.EMERGING and y.speed() >= cfg.topple_min_speed:
				return true
	return false


func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
	if state == State.STANDING:
		if _struck(s):
			# 被撞到：不再管它，這一下飛多遠、怎麼轉，全照物理引擎算出來的結果
			state = State.TUMBLING
			_rest_timer = 0.0
			_prev_speed = s.linear_velocity.length()
			return
		# 沒被撞：保持直立往前走
		s.linear_velocity = Vector3(0.0, s.linear_velocity.y, advance_speed)
		s.angular_velocity = Vector3.ZERO
		s.transform = Transform3D(Basis.IDENTITY, s.transform.origin)
	elif state == State.TUMBLING or state == State.DOWN:
		if s.linear_velocity.length() > cfg.max_linear_speed:
			s.linear_velocity = s.linear_velocity.normalized() * cfg.max_linear_speed
		if s.angular_velocity.length() > cfg.max_angular_speed:
			s.angular_velocity = s.angular_velocity.normalized() * cfg.max_angular_speed


func _get_up() -> void:
	state = State.GETTING_UP
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	var target := Vector3(global_position.x, STAND_Y, global_position.z)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "global_position", target, cfg.getup_duration)
	_tween.tween_property(self, "quaternion", Quaternion.IDENTITY, cfg.getup_duration)
	_tween.chain().tween_callback(_finish_get_up)


func _finish_get_up() -> void:
	_tween = null
	if state != State.GETTING_UP:
		return
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	state = State.STANDING


func _on_body_entered(body: Node) -> void:
	if state == State.GONE:
		return
	if body is Ball:
		(body as Ball).notify_hit()
		ball_hit.emit(self)
	elif body is Yokai:
		var other := body as Yokai
		if other.is_gone() or other.kind != kind:
			return
		if is_flying() or other.is_flying():
			same_kind_hit.emit(self, other)
