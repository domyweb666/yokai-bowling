class_name Ball
extends RigidBody3D
## 保齡球。出手後照手指畫的線滾，碰到妖怪或護欄之後就完全交給物理引擎。

signal finished(ball: Ball)
signal bumped(ball: Ball)
## 這顆球先後碰到兩隻同類
signal linked(a: Yokai, b: Yokai)

## 這顆球撞到第一隻妖怪，要裂開了
signal split(ball: Ball)

## 封印球＝普通、鐵球＝很重、分身球＝撞到就裂成三顆
enum Type { SEAL, IRON, SPLIT }

const TYPE_NAME: Array[String] = ["封印球", "鐵球", "分身球"]
const TYPE_COLOR: Array[Color] = [Color(0.45, 0.28, 0.7), Color(0.42, 0.46, 0.55), Color(0.2, 0.75, 0.85)]

const SKIN_PATH := "res://features/bowling/textures/ball_%s.png"

var cfg: GameConfig
var type := Type.SEAL
## 還在照著手指的線走
var guided := false
## 這顆球碰過、還沒配對的妖怪：種類 -> 妖怪
var _touched := {}
var radius := 0.45

var _age := 0.0
var _prev_velocity := Vector3.ZERO
var _done := false
var _shot: Thrower.Shot
var _start_z := 0.0
var _boosted := false
var _spin_left := 0.6


func setup(config: GameConfig, size_scale := 1.0, ball_type := Type.SEAL) -> void:
	cfg = config
	type = ball_type
	radius = cfg.ball_radius * size_scale
	mass = cfg.ball_mass * size_scale * (cfg.iron_mass if type == Type.IRON else 1.0)
	# 第 3 層是只擋球的護欄
	collision_mask = 1 | 4
	contact_monitor = true
	body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("bumper"):
			_on_bumper())
	add_to_group("ball")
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
	add_child(make_visual(radius, "charm", type))


## 球的外觀：一顆球體加一張貼圖。換款式只要多放一張 textures/ball_{名字}.png。
static func make_visual(radius: float, skin := "charm", ball_type := Type.SEAL) -> Node3D:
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
	if ball_type == Type.IRON:
		mat.albedo_texture = null
		mat.albedo_color = Color(0.3, 0.33, 0.4)
		mat.metallic = 0.6
	elif ball_type == Type.SPLIT:
		mat.emission_enabled = true
		mat.emission = Color(0.05, 0.45, 0.55)
	mi.material_override = mat
	root.add_child(mi)
	return root


func launch(shot: Thrower.Shot) -> void:
	_shot = shot
	_start_z = position.z
	guided = true
	linear_velocity = Vector3(shot.slope, 0.0, -1.0).normalized() * shot.speed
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
	guided = false


func touch(y: Yokai) -> void:
	notify_hit()
	if type == Type.SPLIT:
		type = Type.SEAL
		split.emit(self)
	if not cfg.link_enabled:
		return
	var other: Variant = _touched.get(y.kind)
	if is_instance_valid(other) and other != y and not (other as Yokai).is_gone():
		_touched.erase(y.kind)
		linked.emit(other as Yokai, y)
	else:
		_touched[y.kind] = y


## 被鐵瓶擋下來：往玩家這邊彈，一下就消失。
func block(from: Vector3) -> void:
	guided = false
	_spin_left = 0.0
	var side := signf(global_position.x - from.x)
	set_deferred("linear_velocity", Vector3(side * 1.5, 2.5, 6.0))
	_age = maxf(_age, cfg.ball_lifetime - 0.5)


func _on_bumper() -> void:
	guided = false
	_spin_left = 0.0
	# 彈牆符：第一次撞護欄會加速
	if cfg.bank_boost > 0.0 and not _boosted:
		_boosted = true
		set_deferred("linear_velocity", linear_velocity * (1.0 + cfg.bank_boost))
	bumped.emit(self)


## 沿著手指的線走：只改左右方向的速度，往前的速度不變。
func _follow() -> void:
	var d := _start_z - global_position.z
	if d >= _shot.reach:
		guided = false
		return
	var v := linear_velocity
	v.x = -v.z * (_shot.slope + 2.0 * _shot.curve * maxf(d, 0.0))
	linear_velocity = v
	angular_velocity = Vector3.UP.cross(v) / radius


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if guided:
		_follow()
	elif _spin_left > 0.0:
		# 撞到東西之後不再照線走，但球還帶著旋轉，會繼續往同一邊勾
		_spin_left -= delta
		var v := linear_velocity
		linear_velocity.x += 2.0 * _shot.curve * v.z * v.z * delta
	_prev_velocity = linear_velocity
	var p := global_position
	var slow := _age > 1.0 and linear_velocity.length() < 0.8
	if p.y < cfg.fall_out_y or p.z < cfg.lane_far_z - 4.0 or _age > cfg.ball_lifetime or slow:
		_done = true
		guided = false
		finished.emit(self)
		queue_free()
