class_name SnowBall
extends Node3D
## 玩家的球。黏到的妖怪頭貼在表面跟著滾，越黏越大。只管外觀和大小，不管輸贏。


class Stuck:
	var kind := 0
	var dir := Vector3.UP
	var turn := 0.0
	var size := 1.0
	## 頭朝下插進去，只露出瓶底
	var upside := false


var cfg: SnowConfig
var mass := 0.0
var radius := 0.55
var stuck: Array[Stuck] = []

var _spin: Node3D
var _core: Node3D
## 種類 -> [[MultiMesh, 零件位置], ...]
var _heads: Array = []
var _pins: MultiMesh
var _shown := 0.0
var _pop := 0.0
var _dirty := true


func setup(config: SnowConfig) -> void:
	cfg = config
	radius = cfg.start_radius
	_shown = radius
	_spin = Node3D.new()
	add_child(_spin)
	_core = Ball.make_visual(1.0)
	_spin.add_child(_core)
	for k in YokaiKinds.count():
		var parts := []
		for part: Array in YokaiKinds._model_parts(YokaiKinds.KINDS[k]["id"]):
			parts.append([_make_multi(part[0], null), part[1]])
		_heads.append(parts)
	_pins = _make_multi(PinMesh.get_mesh(), PinMesh.material(SnowFoe.CALM))
	_refresh()


## 換上收服的球：染成妖怪的顏色，頂著牠的頭。
func dress(ball_kind: int) -> void:
	_core.free()
	_core = Ball.make_visual(1.0)
	if ball_kind != SnowBalls.PLAIN:
		var shell := _core.get_child(0) as MeshInstance3D
		(shell.material_override as StandardMaterial3D).albedo_color = Color.WHITE.lerp(YokaiKinds.color_of(ball_kind) * 1.6, 0.75)
		var head := YokaiKinds.make_head(ball_kind)
		head.scale = Vector3.ONE * 1.25
		head.position = Vector3(0, 0.95, 0.45)
		_core.add_child(head)
	_spin.add_child(_core)
	_dirty = true


func _make_multi(mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cfg.max_stuck
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.custom_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	_spin.add_child(node)
	return mm


## 黏上一隻。from 是牠從哪個方向碰到球的（世界座標）。
func stick(kind: int, size: float, add_mass: float, from: Vector3) -> void:
	var s := Stuck.new()
	s.kind = kind
	s.size = size
	s.turn = randf() * TAU
	s.upside = randf() < 0.22
	# 打散一點，不然全擠在滾動的那一圈
	var dir := from.normalized() + Vector3(randf_range(-1.1, 1.1), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
	s.dir = _spin.basis.inverse() * dir.normalized()
	stuck.append(s)
	if stuck.size() > cfg.max_stuck:
		stuck.pop_front()
	mass += add_mass
	radius = cfg.radius_for(mass)
	_pop = 1.0
	_dirty = true


## 撞掉一部分。回傳掉下來的那幾隻。
func shed(lose_mass: float, count: int) -> Array[Stuck]:
	mass = maxf(mass - lose_mass, 0.0)
	radius = cfg.radius_for(mass)
	var out: Array[Stuck] = []
	for i in mini(count, stuck.size()):
		out.append(stuck.pop_back())
	_dirty = true
	return out


func world_dir(s: Stuck) -> Vector3:
	return _spin.basis * s.dir


## moved 是這一格移動了多少，球照著滾。
func tick(delta: float, moved: Vector3) -> void:
	var flat := Vector3(moved.x, 0, moved.z)
	if flat.length() > 0.0001:
		_spin.basis = (Basis(Vector3.UP.cross(flat).normalized(), flat.length() / radius) * _spin.basis).orthonormalized()
	_pop = maxf(_pop - delta * 7.0, 0.0)
	var goal := radius
	if absf(goal - _shown) > 0.002:
		_shown = lerpf(_shown, goal, 1.0 - exp(-10.0 * delta))
		_dirty = true
	position.y = _shown
	scale = Vector3.ONE * (1.0 + 0.07 * _pop)
	if _dirty:
		_refresh()


func _refresh() -> void:
	_dirty = false
	_core.scale = Vector3.ONE * _shown
	var n: Array[int] = []
	n.resize(_heads.size())
	n.fill(0)
	var pins := 0
	for s in stuck:
		var side := s.dir.cross(Vector3.RIGHT if absf(s.dir.x) < 0.8 else Vector3.UP).normalized()
		var b := Basis(side, s.dir, side.cross(s.dir)).rotated(s.dir, s.turn)
		# 球很小的時候頭也畫小一點，才看得到球
		var k := minf(s.size, 0.5 + _shown * 0.75)
		if s.upside:
			_pins.set_instance_transform(pins, Transform3D(b.scaled(Vector3.ONE * k), s.dir * (_shown + 0.32 * k)))
			pins += 1
			continue
		var at := Transform3D(b.scaled(Vector3.ONE * k), s.dir * (_shown + 0.24 * k))
		for part: Array in _heads[s.kind]:
			(part[0] as MultiMesh).set_instance_transform(n[s.kind], at * (part[1] as Transform3D))
		n[s.kind] += 1
	for i in _heads.size():
		for part: Array in _heads[i]:
			(part[0] as MultiMesh).visible_instance_count = n[i]
	_pins.visible_instance_count = pins
