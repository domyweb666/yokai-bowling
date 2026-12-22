class_name FrenzyFx
extends Node3D
## 百鬼夜行的畫面效果（灰盒版）：一群鬼火在球道上方飄。

const COUNT := 16

var _wisps: Array[MeshInstance3D] = []
var _seeds: Array[Vector3] = []
var _t := 0.0


func setup(cfg: GameConfig) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.42
	sm.radial_segments = 8
	sm.rings = 4
	for i in COUNT:
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.45, 0.85, 1.0, 0.8) if i % 3 != 0 else Color(0.8, 0.5, 1.0, 0.8)
		mi.material_override = mat
		add_child(mi)
		_wisps.append(mi)
		_seeds.append(Vector3(
			randf_range(-cfg.lane_width * 0.9, cfg.lane_width * 0.9),
			randf_range(1.6, 4.2),
			randf_range(cfg.lane_far_z * 0.8, 1.0)))
	_place()


func _place() -> void:
	for i in _wisps.size():
		var s := _seeds[i]
		var ph := float(i) * 1.7
		_wisps[i].position = Vector3(
			s.x + sin(_t * 1.3 + ph) * 0.8,
			s.y + sin(_t * 2.1 + ph * 0.6) * 0.5,
			s.z + cos(_t * 0.9 + ph) * 1.2)


func _process(delta: float) -> void:
	_t += delta
	_place()
