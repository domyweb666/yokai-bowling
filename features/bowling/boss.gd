class_name Boss
extends AnimatableBody3D
## 大將：放大的妖怪，打不飛，有幾格血。球打中扣一格，
## 被打飛的小妖怪砸到也扣一格。倒下、過線由外面聽訊號處理。

signal damaged(boss: Boss)
signal defeated(boss: Boss)
signal crossed_line(boss: Boss)

## 同一隻小妖怪多久內只算砸到一次
const REHIT_TIME := 0.6

var cfg: GameConfig
var kind := 0
var hp := 3
var speed := 0.5

var _gone := false
var _emerging := false
var _hit_at := {}
var _clock := 0.0
var _visual: Node3D
var _pips: Array[MeshInstance3D] = []


func setup(config: GameConfig, boss_kind: int) -> void:
	cfg = config
	kind = boss_kind
	hp = cfg.boss_hp
	speed = cfg.boss_speed
	sync_to_physics = false
	add_to_group("boss")
	var s := cfg.boss_scale

	var area := Area3D.new()
	area.name = "HitArea"
	add_child(area)
	for target: Node in [self, area]:
		var grow := 1.0 if target == self else 1.15
		var body_shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = Yokai.BODY_RADIUS * s * grow
		capsule.height = 1.0 * s
		body_shape.shape = capsule
		target.add_child(body_shape)
		var head_shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = YokaiKinds.HEAD_RADIUS * s * grow
		head_shape.shape = sphere
		head_shape.position.y = YokaiKinds.HEAD_Y * s
		target.add_child(head_shape)
	area.body_entered.connect(_on_touch)

	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * s
	add_child(_visual)
	var body_mesh := MeshInstance3D.new()
	body_mesh.mesh = PinMesh.get_mesh()
	body_mesh.material_override = PinMesh.material(Color(0.2, 0.15, 0.27))
	_visual.add_child(body_mesh)
	var socket := Node3D.new()
	socket.name = "HeadSocket"
	socket.position.y = YokaiKinds.HEAD_Y
	_visual.add_child(socket)
	socket.add_child(YokaiKinds.make_head(kind))

	# 血量：頭頂一排小球
	var pm := SphereMesh.new()
	pm.radius = 0.16
	pm.height = 0.32
	pm.radial_segments = 10
	pm.rings = 5
	for i in hp:
		var pip := MeshInstance3D.new()
		pip.mesh = pm
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.no_depth_test = true
		pmat.render_priority = 10
		pip.material_override = pmat
		pip.position = Vector3((i - (hp - 1) * 0.5) * 0.45, (YokaiKinds.HEAD_Y + 0.85) * s, 0.0)
		add_child(pip)
		_pips.append(pip)
	_refresh_pips()


## 從門口擠出來：出門時縮小，邊跳邊變回原本的大小。
func emerge(from: Vector3, delay: float, sec: float) -> void:
	var slot := position
	var stand := Yokai.STAND_Y * cfg.boss_scale
	var layer := collision_layer
	_emerging = true
	collision_layer = 0
	($HitArea as Area3D).monitoring = false
	for pip in _pips:
		pip.visible = false
	var step := func(t: float) -> void:
		var k := lerpf(0.4, 1.0, smoothstep(0.1, 0.8, t))
		_visual.scale = Vector3.ONE * cfg.boss_scale * k
		position = Yokai.emerge_path(from, slot, t, stand * k)
	step.call(0.0)
	reset_physics_interpolation()
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_interval(delay)
	tw.tween_method(step, 0.0, 1.0, sec)
	tw.tween_callback(func() -> void:
		position = slot
		collision_layer = layer
		($HitArea as Area3D).monitoring = true
		for pip in _pips:
			pip.visible = true
		_emerging = false)


## 回合制：往前跳一步。
func hop(dist: float, sec: float) -> void:
	if _gone or _emerging:
		return
	var from := global_position
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_method(func(k: float) -> void:
		global_position = from + Vector3(0, sin(k * PI) * 0.9, dist * k), 0.0, 1.0, sec)


func is_gone() -> bool:
	return _gone


func _refresh_pips() -> void:
	for i in _pips.size():
		var m := _pips[i].material_override as StandardMaterial3D
		m.albedo_color = Color(1.0, 0.25, 0.3) if i < hp else Color(0.25, 0.22, 0.28)


func take_hit(amount := 1) -> void:
	if _gone:
		return
	hp = maxi(hp - amount, 0)
	_refresh_pips()
	var s := cfg.boss_scale
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(_visual, "scale", Vector3.ONE * s * 1.12, 0.06)
	t.tween_property(_visual, "scale", Vector3.ONE * s, 0.14)
	damaged.emit(self)
	if hp <= 0:
		_die()


func _die() -> void:
	_gone = true
	remove_from_group("boss")
	collision_layer = 0
	collision_mask = 0
	($HitArea as Area3D).set_deferred("monitoring", false)
	for pip in _pips:
		pip.visible = false
	defeated.emit(self)
	var t := create_tween().set_parallel(true).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(_visual, "rotation:x", deg_to_rad(88.0), 0.45).set_ease(Tween.EASE_IN)
	t.tween_property(self, "position:y", Yokai.BODY_RADIUS * cfg.boss_scale, 0.45).set_ease(Tween.EASE_IN)
	t.chain().tween_property(_visual, "scale", Vector3.ONE * 0.01, 0.35)
	t.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if _gone or _emerging:
		return
	_clock += delta
	global_position.z += speed * cfg.march_scale * delta
	if global_position.z > cfg.warn_line_z:
		_gone = true
		remove_from_group("boss")
		crossed_line.emit(self)


func _on_touch(body: Node) -> void:
	if _gone:
		return
	if body is Ball:
		var ball := body as Ball
		if ball.has_meta("boss_hit"):
			return
		ball.set_meta("boss_hit", true)
		ball.notify_hit()
		take_hit()
	elif body is Yokai:
		var y := body as Yokai
		if y.is_gone() or not y.is_flying():
			return
		var id := y.get_instance_id()
		if _clock - float(_hit_at.get(id, -99.0)) < REHIT_TIME:
			return
		_hit_at[id] = _clock
		take_hit()
