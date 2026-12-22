class_name Ball
extends RigidBody3D
## 保齡球。出手後可以左右拐彎，碰到第一隻妖怪後就不能再拐。

signal finished(ball: Ball)
signal bumped(ball: Ball)

const SKIN_PATH := "res://features/bowling/textures/ball_%s.png"

var cfg: GameConfig
var steer := 0.0
var steerable := true
var radius := 0.45

var _age := 0.0
var _prev_velocity := Vector3.ZERO
var _done := false


func setup(config: GameConfig, size_scale := 1.0) -> void:
	cfg = config
	radius = cfg.ball_radius * size_scale
	mass = cfg.ball_mass * size_scale
	# 第 3 層是只擋球的護欄
	collision_mask = 1 | 4
	contact_monitor = true
	body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("bumper"):
			bumped.emit(self))
	max_contacts_reported = 4
	can_sleep = false
	continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.3
	pm.bounce = 0.1
	physics_material_override = pm

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	add_child(shape)
	add_child(make_visual(radius))


## 球的外觀：一顆球體加一張貼圖。換款式只要多放一張 textures/ball_{名字}.png。
static func make_visual(radius: float, skin := "charm") -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(SKIN_PATH % skin) as Texture2D
	mat.roughness = 0.3
	mi.material_override = mat
	root.add_child(mi)
	return root


func launch(dir: Vector3) -> void:
	linear_velocity = dir * cfg.ball_speed
	angular_velocity = Vector3.UP.cross(linear_velocity) / radius
	_prev_velocity = linear_velocity


func travel_dir() -> Vector3:
	var v := _prev_velocity
	v.y = 0.0
	if v.length() < 0.01:
		return Vector3.FORWARD
	return v.normalized()


func travel_speed() -> float:
	return _prev_velocity.length()


func notify_hit() -> void:
	steerable = false
	steer = 0.0


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if steerable:
		if _age > cfg.steer_time:
			notify_hit()
		elif steer != 0.0:
			apply_central_force(Vector3(steer * cfg.steer_accel * mass, 0.0, 0.0))
	_prev_velocity = linear_velocity
	var p := global_position
	var slow := _age > 1.0 and linear_velocity.length() < 0.8
	if p.y < cfg.fall_out_y or p.z < cfg.lane_far_z - 4.0 or _age > cfg.ball_lifetime or slow:
		_done = true
		steerable = false
		finished.emit(self)
		queue_free()
