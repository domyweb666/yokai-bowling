class_name SnowScene
extends Node3D
## 百鬼夜行大道：一段布景做好之後沿路重複擺，天空跟著鏡頭走，盡頭是神社。

const STEP := 26.0


## 一段 26 公尺的布景，借用神社場景的積木。
class Chunk extends ShrineScene:
	func build(half: float) -> void:
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(0.35, 0.7, STEP), RED, Vector3(sx * (half + 0.2), 0.1, -STEP * 0.5))
			_box(Vector3(0.06, 0.08, STEP), GOLD, Vector3(sx * (half + 0.01), 0.3, -STEP * 0.5), Vector3.ZERO, true)
			_box(Vector3(9.0, 0.6, STEP), STONE_DARK, Vector3(sx * (half + 4.9), -0.5, -STEP * 0.5)).cast_shadow = OFF
			for k in 4:
				_lantern(Vector3(sx * (half + 1.5), -0.2, -3.0 - k * 6.5))
			_banner(Vector3(sx * (half + 1.7), -0.2, -12.7), sx)
			_tree(Vector3(sx * (half + 5.2), -0.2, -6.0), 1.6)
			_tree(Vector3(sx * (half + 6.0), -0.2, -19.0), 1.9)
		_build_blossoms()
		_floor(half)
		LowPoly.merge(self, _lamps, -INF)

	## 鳥居，球從底下滾過去。隔幾段才一座，盡頭的神社才看得到。
	func build_torii(half: float) -> void:
		for sx: float in [-1.0, 1.0]:
			_cyl(0.46, 15.0, RED, Vector3(sx * (half + 0.75), 7.3, -STEP + 1.0))
		_box(Vector3(half * 2 + 4.2, 0.5, 0.8), RED, Vector3(0, 14.4, -STEP + 1.0))
		_box(Vector3(half * 2 + 5.0, 0.36, 1.05), DARK, Vector3(0, 14.85, -STEP + 1.0))
		LowPoly.merge(self, _lamps, -INF)

	func _floor(half: float) -> void:
		var sh := Shader.new()
		sh.code = LANE_CODE
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("wood", WOOD)
		mat.set_shader_parameter("warm", WARM)
		mat.set_shader_parameter("sheen", Color(1.0, 0.6, 0.2))
		mat.set_shader_parameter("warm_max", WARM_MAX)
		mat.set_shader_parameter("tiles", Vector2(3.0, 6.0))
		var pm := PlaneMesh.new()
		pm.size = Vector2(half * 2.0, STEP)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Array in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2((p[0] + 1) * 0.5, p[1]))
			st.set_color(Color(1, 1, 1, 0.12))
			st.add_vertex(Vector3(p[0] * half, 0, -p[1] * STEP))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		# 兩面都畫，不用管三角形繞的方向
		sh.code = LANE_CODE.replace("cull_back", "cull_disabled")
		mi.material_override = mat
		mi.cast_shadow = OFF
		add_child(mi)


var cfg: SnowConfig
var gate: ShrineGate
var cam: Camera3D
var sky: ShrineScene
var _shake := 0.0
var _lean := 0.0


func setup(config: SnowConfig) -> void:
	cfg = config
	sky = ShrineScene.new()
	sky.cfg = GameConfig.new()
	add_child(sky)
	sky._build_sky()
	sky._build_petals()
	YokaiKinds.preload_models()

	var first := Chunk.new()
	add_child(first)
	first.build(cfg.half_width)
	first.position.z = STEP
	var torii := Chunk.new()
	add_child(torii)
	torii.build_torii(cfg.half_width)
	torii.position.z = STEP * 2.0
	var count := ceili((cfg.length + 60.0) / STEP)
	for i in count:
		var copy := Node3D.new()
		copy.position.z = -i * STEP
		for c in first.get_children():
			copy.add_child(c.duplicate())
		if i % 3 == 1 and (i + 1) * STEP < cfg.length - 10.0:
			for c in torii.get_children():
				copy.add_child(c.duplicate())
		add_child(copy)

	gate = ShrineGate.new()
	gate.scale = Vector3.ONE * 1.9
	add_child(gate)
	gate.build()
	gate.position = Vector3(0, 0, -cfg.length - 30.0)

	cam = Camera3D.new()
	cam.fov = cfg.fov_slow
	cam.far = 420.0
	add_child(cam)
	cam.current = true


func shake(amount: float) -> void:
	_shake = clampf(maxf(_shake, amount), 0.0, 1.0)


## 球越大鏡頭退得越遠，但退得比長大慢，才看得出球變大。
func cam_goal(ball: Vector3, r: float) -> Array[Vector3]:
	var from := Vector3(ball.x * 0.82, 2.9 + r * 3.0, ball.z + 4.4 + r * 3.5)
	var to := Vector3(ball.x * 0.76, 0.4, ball.z - 5.0 - r * 2.2)
	return [from, to]


## 速度感：越快視野越開，往旁邊滑時鏡頭跟著斜一點。
func feel(delta: float, speed: float, side_speed: float, charge: bool) -> void:
	var fast := clampf(inverse_lerp(cfg.speed_min, cfg.speed_max, speed), 0.0, 1.0)
	var fov := cfg.fov_charge if charge else lerpf(cfg.fov_slow, cfg.fov_fast, fast)
	cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-4.0 * delta))
	_lean = lerpf(_lean, clampf(side_speed / 18.0, -1.0, 1.0) * cfg.lean_max, 1.0 - exp(-7.0 * delta))


func follow(ball: Vector3, r: float) -> void:
	var g := cam_goal(ball, r)
	cam.look_at_from_position(g[0], g[1])
	cam.rotate_object_local(Vector3.FORWARD, _lean)
	sky.position.z = cam.position.z


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta * 2.2, 0.0)
	var power := _shake * _shake * 0.45
	cam.h_offset = randf_range(-power, power)
	cam.v_offset = randf_range(-power, power)
