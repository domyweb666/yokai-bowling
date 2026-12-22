class_name FrenzyFx
extends Node3D
## 百鬼夜行的畫面效果（灰盒版）：一群鬼火在球道上方飄。全部鬼火一次畫完。

const COUNT := 16

static var _mesh: SphereMesh

var _wisps: MultiMesh
var _seeds: Array[Vector3] = []
var _t := 0.0


func setup(cfg: GameConfig) -> void:
	# 位置每格自己算，不跟物理插值
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var node := make_wisps(COUNT)
	_wisps = node.multimesh
	for i in COUNT:
		_wisps.set_instance_color(i, Color(0.45, 0.85, 1.0, 0.8) if i % 3 != 0 else Color(0.8, 0.5, 1.0, 0.8))
		_seeds.append(Vector3(
			randf_range(-cfg.lane_width * 0.9, cfg.lane_width * 0.9),
			randf_range(1.6, 4.2),
			randf_range(cfg.lane_far_z * 0.8, 1.0)))
	_place()
	add_child(node)


static func make_wisps(count: int) -> MultiMeshInstance3D:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 0.16
		_mesh.height = 0.42
		_mesh.radial_segments = 8
		_mesh.rings = 4
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		_mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _place() -> void:
	for i in _seeds.size():
		var s := _seeds[i]
		var ph := float(i) * 1.7
		_wisps.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(
			s.x + sin(_t * 1.3 + ph) * 0.8,
			s.y + sin(_t * 2.1 + ph * 0.6) * 0.5,
			s.z + cos(_t * 0.9 + ph) * 1.2)))


func _process(delta: float) -> void:
	_t += delta
	_place()
