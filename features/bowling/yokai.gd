class_name Yokai
extends RigidBody3D
## 一隻妖怪：共用瓶身＋可替換的頭。只管自己的物理狀態，
## 封印、計分由外面聽訊號處理。

signal same_kind_hit(a: Yokai, b: Yokai)
signal left_field(yokai: Yokai)
signal crossed_line(yokai: Yokai)
signal ball_hit(yokai: Yokai)
signal armor_broken(yokai: Yokai)
signal exploded(yokai: Yokai)
## 回合制：被撞倒，算收伏了
signal felled(yokai: Yokai)

enum State { STANDING, TUMBLING, DOWN, GETTING_UP, GONE, EMERGING }

## 特殊瓶身：鐵瓶要先打裂、急行瓶走得快、爆瓶被打到會爆炸、
## 硬瓶（回合制的赤鬼）要撞兩次，鐵球一次就倒
enum Trait { NONE, IRON, SWIFT, BOMB, TOUGH }

const TRAIT_COLOR: Array[Color] = [
	Color(0.97, 0.95, 0.93), Color(0.24, 0.26, 0.34), Color(0.95, 0.3, 0.32), Color(1.0, 0.66, 0.12),
	Color(0.5, 0.09, 0.1),
]
const STAND_Y := 0.5
const BODY_RADIUS := 0.28

var cfg: GameConfig
var kind := 0
var advance_speed := 0.8
var state := State.STANDING
var bottle := Trait.NONE
## 左右搖擺：0 就是直直走
var sway := 0.0
var sway_phase := 0.0

var _prev_speed := 0.0
var _rest_timer := 0.0
var _down_timer := 0.0
var _tween: Tween
var _body_mesh: MeshInstance3D
var _grace := 0.0
var _fuse := -1.0
var _clock := 0.0
## 回合制：倒下多久了，-1 是還沒倒
var _fell_age := -1.0
## 跟同類撞出爆炸了沒，一隻只炸一次
var burst_done := false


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

	_body_mesh = MeshInstance3D.new()
	_body_mesh.mesh = PinMesh.get_mesh()
	_body_mesh.material_override = PinMesh.material(TRAIT_COLOR[Trait.NONE])
	add_child(_body_mesh)

	# 頭部掛點：所有頭都接在這裡
	var socket := Node3D.new()
	socket.name = "HeadSocket"
	socket.position.y = YokaiKinds.HEAD_Y
	add_child(socket)
	socket.add_child(YokaiKinds.make_head(kind))

	body_entered.connect(_on_body_entered)


func set_bottle(t: Trait) -> void:
	bottle = t
	_body_mesh.material_override = PinMesh.material(TRAIT_COLOR[t])
	mass = cfg.yokai_mass * (6.0 if t == Trait.IRON else 1.0)
	if t == Trait.SWIFT:
		advance_speed *= cfg.swift_scale


## 鐵瓶裂開，變回普通瓶身。
func _break_armor() -> void:
	set_bottle(Trait.NONE)
	_grace = cfg.iron_grace
	armor_broken.emit(self)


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
	reset_physics_interpolation()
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
	if bottle == Trait.IRON or bottle == Trait.TOUGH:
		_break_armor()
		return
	if _grace > 0.0:
		return
	if _tween:
		_tween.kill()
		_tween = null
	freeze = false
	state = State.TUMBLING
	_rest_timer = 0.0
	_light_fuse()
	_fall()
	apply_central_impulse(impulse)
	var flat := Vector3(impulse.x, 0.0, impulse.z)
	if flat.length() > 0.01:
		var axis := Vector3.UP.cross(flat.normalized())
		apply_torque_impulse(axis * cfg.knock_spin * randf_range(0.6, 1.2))
	_prev_speed = maxf(_prev_speed, impulse.length() / mass)


func _light_fuse() -> void:
	if bottle == Trait.BOMB and _fuse < 0.0:
		_fuse = cfg.bomb_delay


## 回合制：倒了就算收伏，過一下由 _physics_process 收走。
func _fall() -> void:
	if cfg.turn_mode and _fell_age < 0.0:
		_fell_age = 0.0
		felled.emit.call_deferred(self)


func has_fallen() -> bool:
	return _fell_age >= 0.0


func _hit_by_iron(s: PhysicsDirectBodyState3D) -> bool:
	for i in s.get_contact_count():
		var b := s.get_contact_collider_object(i) as Ball
		if b != null and b.type == Ball.Type.IRON:
			return true
	return false


## 回合制：往前跳一步。
func hop(dist: float, sec: float) -> void:
	if state != State.STANDING:
		return
	state = State.GETTING_UP
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	var z := global_position.z
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(func(t: float) -> void:
		global_position.z = z + dist * t
		global_position.y = STAND_Y + sin(t * PI) * 0.7, 0.0, 1.0, sec)
	_tween.tween_callback(_finish_get_up)


func vanish() -> void:
	if state == State.GONE:
		return
	state = State.GONE
	remove_from_group("yokai")
	queue_free()


func _physics_process(delta: float) -> void:
	if state == State.GONE or state == State.EMERGING:
		return
	_grace = maxf(_grace - delta, 0.0)
	_clock += delta * cfg.march_scale
	if _fuse > 0.0:
		_fuse -= delta
		if _fuse <= 0.0:
			set_bottle(Trait.NONE)
			exploded.emit(self)
	if _fell_age >= 0.0:
		_fell_age += delta
		if _fell_age >= cfg.turn_fell_time:
			vanish()
			return
	var v := linear_velocity.length()
	match state:
		State.STANDING:
			if global_position.z > cfg.warn_line_z:
				crossed_line.emit(self)
				return
		State.TUMBLING:
			if cfg.fate_pull > 0.0:
				_seek_kin()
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


## 緣符：飛在半空時被最近的同類吸過去。
func _seek_kin() -> void:
	if not is_flying():
		return
	var best := Vector3.ZERO
	var near := cfg.fate_range
	for n in get_tree().get_nodes_in_group("yokai"):
		var y := n as Yokai
		if y == self or y.kind != kind or y.state == State.EMERGING:
			continue
		var d := y.global_position - global_position
		if d.length() < near:
			near = d.length()
			best = d
	if best != Vector3.ZERO:
		best.y = 0.0
		apply_central_force(best.normalized() * cfg.fate_pull * mass)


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
		if _grace <= 0.0 and _struck(s):
			if bottle == Trait.IRON:
				for i in s.get_contact_count():
					var other := s.get_contact_collider_object(i)
					if other is Ball:
						(other as Ball).block(global_position)
				_break_armor()
				_stand(s)
				return
			if bottle == Trait.TOUGH and not _hit_by_iron(s):
				_break_armor()
				_stand(s)
				return
			_light_fuse()
			# 被撞到：不再管它，這一下飛多遠、怎麼轉，全照物理引擎算出來的結果
			state = State.TUMBLING
			_rest_timer = 0.0
			_prev_speed = s.linear_velocity.length()
			_fall()
			return
		_stand(s)
	elif state == State.TUMBLING or state == State.DOWN:
		if s.linear_velocity.length() > cfg.max_linear_speed:
			s.linear_velocity = s.linear_velocity.normalized() * cfg.max_linear_speed
		if s.angular_velocity.length() > cfg.max_angular_speed:
			s.angular_velocity = s.angular_velocity.normalized() * cfg.max_angular_speed


## 沒被撞：保持直立往前走，搖擺的隊伍再加上左右速度。
func _stand(s: PhysicsDirectBodyState3D) -> void:
	var side := cos(_clock * cfg.sway_speed + sway_phase) * sway * cfg.sway_speed * cfg.march_scale
	s.linear_velocity = Vector3(side, s.linear_velocity.y, advance_speed * cfg.march_scale)
	s.angular_velocity = Vector3.ZERO
	s.transform = Transform3D(Basis.IDENTITY, s.transform.origin)


func _get_up() -> void:
	state = State.GETTING_UP
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	var target := Vector3(global_position.x, STAND_Y, global_position.z)
	_tween = create_tween().set_parallel(true).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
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
		ball_hit.emit(self)
		if bottle != Trait.IRON and _grace <= 0.0:
			(body as Ball).touch(self)
		else:
			(body as Ball).notify_hit()
	elif body is Yokai:
		var other := body as Yokai
		if other.is_gone() or other.kind != kind:
			return
		if is_flying() or other.is_flying():
			same_kind_hit.emit(self, other)
