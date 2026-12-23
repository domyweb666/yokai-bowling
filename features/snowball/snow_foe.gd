class_name SnowFoe
extends Node3D
## 賽道上的一隻妖怪。黏得動的瓶身是白的、看到球會嚇到亂跳；
## 黏不動的瓶身暗紅、腳下有紅圈，站著等你撞上來。

const CALM := Color(0.97, 0.95, 0.93)
const DANGER := Color(0.55, 0.07, 0.1)

static var _ring_mesh: TorusMesh
static var _ring_mat: StandardMaterial3D

var tier := 0
var kind := 0
var size := 1.0
## 碰撞用的半徑
var reach := 0.4
var edible := false

var _home_x := 0.0
var _patrol := 0.0
var _clock := 0.0
var _body: MeshInstance3D
var _ring: MeshInstance3D
var _tilt: Node3D


func setup(cfg: SnowConfig, spot: SnowTrack.Spot) -> void:
	tier = spot.tier
	kind = spot.kind
	size = cfg.tier_scale[tier]
	reach = 0.4 * size
	_home_x = spot.x
	_patrol = spot.patrol
	_clock = spot.d * 1.7
	position = Vector3(spot.x, 0, -spot.d)
	_tilt = Node3D.new()
	_tilt.scale = Vector3.ONE * size
	add_child(_tilt)
	_body = MeshInstance3D.new()
	_body.mesh = PinMesh.get_mesh()
	_body.position.y = 0.5
	_tilt.add_child(_body)
	var head := YokaiKinds.make_head(kind)
	head.position.y = 0.5 + YokaiKinds.HEAD_Y
	_tilt.add_child(head)
	_ring = MeshInstance3D.new()
	_ring.mesh = _ring_shape()
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.04
	_ring.scale = Vector3(size * 0.75, 0.2, size * 0.75)
	add_child(_ring)
	edible = true
	set_edible(false)


static func _ring_shape() -> TorusMesh:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.76
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 24
		_ring_mesh.ring_segments = 4
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.albedo_color = Color(1.0, 0.16, 0.2)
	return _ring_mesh


func freeze() -> void:
	_patrol = 0.0


func set_edible(on: bool) -> void:
	if on == edible:
		return
	edible = on
	_ring.visible = not on
	_body.material_override = PinMesh.material(CALM if on else DANGER)


func tick(delta: float, ball: Vector3, radius: float) -> void:
	_clock += delta
	var near := position.z - ball.z > -(9.0 + radius * 3.0)
	if edible and near:
		# 嚇到：往旁邊躲、一直跳
		var away := signf(position.x - ball.x)
		position.x = clampf(position.x + away * 1.3 * delta, -5.6, 5.6)
		position.y = absf(sin(_clock * 13.0)) * 0.4 * size
		_tilt.rotation.z = sin(_clock * 26.0) * 0.22
	elif edible:
		position.y = absf(sin(_clock * 5.0)) * 0.1 * size
	else:
		position.x = _home_x + sin(_clock * 1.6) * _patrol
		_tilt.rotation.z = sin(_clock * 3.0) * 0.07
