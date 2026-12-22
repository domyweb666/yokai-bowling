class_name ShrineScene
extends LowPoly
## 夜櫻神社的場景：球道、石欄、鳥居、出怪的神社、狐狸石像、旗幟、燈籠、櫻花樹、月亮、花瓣。
## 只有球道和石欄有碰撞，其他都是布景。

const WOOD := preload("res://features/bowling/textures/lane_wood.png")

const TOMOE := preload("res://features/bowling/textures/crest_tomoe.png")
const SAKURA := preload("res://features/bowling/textures/sakura.png")
const PETAL := preload("res://features/bowling/textures/petal.png")

const SKY_TOP := Color(0.03, 0.03, 0.12)
const SKY_HORIZON := Color(0.28, 0.12, 0.34)
const SKY_HORIZON_FRENZY := Color(0.08, 0.34, 0.5)

const RED := Color(0.86, 0.2, 0.14)
const DARK := Color(0.13, 0.1, 0.16)
const STONE := Color(0.5, 0.48, 0.56)
const STONE_DARK := Color(0.33, 0.31, 0.4)
const GLOW := Color(1.0, 0.72, 0.32)
const GOLD := Color(0.95, 0.75, 0.25)

## 地面這種底下沒東西的不用投影
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const SHADOW_DISTANCE := 48.0
## 比這更遠的布景另外切一塊，只有那塊會算門口的紫光
const FAR_FROM_GATE := 11.5

## 球道面：木紋，加上兩側燈籠映在地板上的暖光（邊緣亮、中間淡）。
## 頂點透明度是燈籠照到的光，跟其他布景一樣烘好的。
const LANE_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 warm : source_color;
uniform vec3 sheen : source_color;
uniform float warm_max;
uniform vec2 tiles;
void fragment() {
	vec3 col = texture(wood, UV * tiles).rgb;
	float edge = clamp(1.0 - min(UV.x, 1.0 - UV.x) / 0.32, 0.0, 1.0);
	ALBEDO = col;
	ROUGHNESS = 0.32;
	SPECULAR = 0.6;
	EMISSION = col * warm * (COLOR.a * warm_max) + sheen * (0.04 + 0.38 * edge);
}
"""

## 鏡頭版本：名字、高度、前後位置、看向的高度、看向的遠近、視野角
const CAM_PRESETS: Array[Array] = [
	["A", 4.3, 9.1, 0.6, -7.5, 46.0],
	["B", 2.7, 7.4, 1.0, -6.0, 55.0],
	["C", 3.5, 8.4, 0.8, -7.0, 50.0],
	["D", 5.6, 9.0, 0.2, -8.5, 44.0],
	["E", 7.5, 7.5, 0.0, -9.0, 44.0],
	["F", 5.3, 10.8, 0.3, -7.5, 44.0],
]

static var _lane_shader: Shader

var cfg: GameConfig
var cam_index := 0
## 妖怪出來的那間神社
var gate: ShrineGate
var _cam: Camera3D
var _sky: ProceduralSkyMaterial
var _shake := 0.0
var _blossoms: Array[Transform3D] = []
## 石燈籠的光源位置，最後一起烘進布景
var _lamps := PackedVector3Array()


func setup(config: GameConfig) -> void:
	cfg = config
	# 布景不會動，鏡頭震動走 offset，都不需要物理插值
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_sky()
	_build_lane()
	_build_torii()
	_build_shrine()
	_build_sides()
	_build_blossoms()
	_build_petals()
	_build_lane_top()
	LowPoly.merge(self, _lamps, _split_z())
	# 妖怪模型先讀進來，第一次出怪才不會頓
	YokaiKinds.preload_models()

	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	set_camera(cfg.cam_preset)


func set_camera(index: int) -> void:
	cam_index = posmod(index, CAM_PRESETS.size())
	var p: Array = CAM_PRESETS[cam_index]
	_cam.fov = p[5]
	_cam.look_at_from_position(Vector3(0, p[1], p[2]), Vector3(0, p[3], p[4]))


func camera_name() -> String:
	return CAM_PRESETS[cam_index][0]


## 鏡頭震動，0~1。同時很多次撞擊時取最大的，不會疊到失控。
func shake(amount: float) -> void:
	_shake = clampf(maxf(_shake, amount), 0.0, 1.0)


func _process(delta: float) -> void:
	if _cam == null or (_shake <= 0.0 and _cam.h_offset == 0.0 and _cam.v_offset == 0.0):
		return
	_shake = maxf(_shake - delta * 2.2, 0.0)
	var power := _shake * _shake * 0.22
	_cam.h_offset = randf_range(-power, power)
	_cam.v_offset = randf_range(-power, power)


## 百鬼夜行時天空變色。
func set_frenzy(on: bool) -> void:
	create_tween().tween_property(_sky, "sky_horizon_color", SKY_HORIZON_FRENZY if on else SKY_HORIZON, 0.5)


# ---------- 小工具 ----------

func _split_z() -> float:
	return cfg.lane_far_z - 4.5 + FAR_FROM_GATE


func _solid(size: Vector3, pos: Vector3, layer := 1, bounce := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.5 if bounce <= 0.0 else 0.0
	pm.bounce = bounce
	body.physics_material_override = pm
	add_child(body)
	return body


# ---------- 天空與燈光 ----------

func _build_sky() -> void:
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_top_color = SKY_TOP
	_sky.sky_horizon_color = SKY_HORIZON
	_sky.sky_curve = 0.25
	_sky.ground_bottom_color = Color(0.02, 0.02, 0.06)
	_sky.ground_horizon_color = SKY_HORIZON
	_sky.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = _sky
	# 天空變色時每格都要重算反射，漸層天空用最小的就夠
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.54, 0.7)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moonlight := DirectionalLight3D.new()
	moonlight.rotation_degrees = Vector3(-50, 25, 0)
	moonlight.light_color = Color(1.0, 0.9, 0.82)
	moonlight.light_energy = 1.05
	moonlight.shadow_enabled = true
	# 一層陰影就好，範圍蓋到妖怪列隊的地方
	moonlight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moonlight.directional_shadow_max_distance = SHADOW_DISTANCE
	add_child(moonlight)

	# 月亮和光暈
	var moon_pos := Vector3(8.7, 13.4, cfg.lane_far_z - 21.0)
	_ball(2.0, Color(1.0, 0.95, 0.8), moon_pos, true)
	_ball(2.9, Color(1.0, 0.9, 0.7, 0.16), moon_pos, true)
	# 星星
	for i in 46:
		var p := Vector3(randf_range(-34, 34), randf_range(9, 30), cfg.lane_far_z - randf_range(20, 28))
		_ball(randf_range(0.05, 0.12), Color(0.9, 0.9, 1.0), p, true)


# ---------- 球道 ----------

func _build_lane() -> void:
	var far := cfg.lane_far_z - 2.0
	var length := cfg.lane_near_z - far
	var mid_z := (cfg.lane_near_z + far) * 0.5
	_solid(Vector3(cfg.lane_width, 0.5, length), Vector3(0, -0.25, mid_z))
	_box(Vector3(cfg.lane_width, 0.5, length), Color(0.45, 0.25, 0.14), Vector3(0, -0.252, mid_z)).cast_shadow = OFF
	# 兩側朱漆護欄
	if cfg.rail_height > 0.0:
		for sx: float in [-1.0, 1.0]:
			var x := sx * (cfg.lane_width * 0.5 + 0.15)
			_solid(Vector3(0.3, cfg.rail_height, length), Vector3(x, cfg.rail_height * 0.5, mid_z))
			_box(Vector3(0.3, cfg.rail_height + 0.5, length), Color(0.5, 0.13, 0.12), Vector3(x, cfg.rail_height * 0.5 - 0.25, mid_z))
			_box(Vector3(0.4, 0.09, length), RED, Vector3(x, cfg.rail_height, mid_z))
			_box(Vector3(0.03, 0.05, length), GOLD, Vector3(x - sx * 0.165, cfg.rail_height * 0.55, mid_z), Vector3.ZERO, true)
			# 補平護欄外面原本的溝
			_box(Vector3(0.9, 0.3, length), STONE_DARK, Vector3(sx * (cfg.lane_width * 0.5 + 0.72), -0.1, mid_z)).cast_shadow = OFF
	# 只擋球的隱形牆：比護欄高，球一定會彈回來，不會翻出去
	for sx: float in [-1.0, 1.0]:
		var bumper := _solid(Vector3(0.6, 3.0, length + 4.0), Vector3(sx * (cfg.lane_width * 0.5 + 0.29), 1.5, mid_z - 2.0), 4, cfg.bumper_bounce)
		bumper.add_to_group("bumper")
	# 只擋妖怪的隱形牆（第 2 層，球不會碰到）：兩側和鳥居前
	if not cfg.ringout_enabled:
		var wh := cfg.wall_height
		for sx: float in [-1.0, 1.0]:
			_solid(Vector3(0.4, wh, length + 4.0), Vector3(sx * (cfg.lane_width * 0.5 + 0.2), wh * 0.5, mid_z), 2)
		_solid(Vector3(cfg.lane_width + 1.0, wh, 0.4), Vector3(0, wh * 0.5, far + 0.2), 2)
		_solid(Vector3(cfg.lane_width + 1.0, wh, 0.4), Vector3(0, wh * 0.5, cfg.lane_near_z + 1.5), 2)
	# 警戒線
	_box(Vector3(cfg.lane_width, 0.02, 0.14), Color(1.0, 0.25, 0.2), Vector3(0, 0.012, cfg.warn_line_z), Vector3.ZERO, true)


## 木紋面，切成小格才烘得進燈籠光。遠近分兩塊，門口的紫光只算遠的那塊。
func _build_lane_top() -> void:
	var far := cfg.lane_far_z - 2.0
	var length := cfg.lane_near_z - far
	if _lane_shader == null:
		_lane_shader = Shader.new()
		_lane_shader.code = LANE_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _lane_shader
	mat.set_shader_parameter("wood", WOOD)
	mat.set_shader_parameter("warm", WARM)
	mat.set_shader_parameter("sheen", Color(1.0, 0.6, 0.2))
	mat.set_shader_parameter("warm_max", WARM_MAX)
	mat.set_shader_parameter("tiles", Vector2(2.0, length / cfg.lane_width))
	const COLS := 8
	for span: Vector2 in [Vector2(far, _split_z()), Vector2(_split_z(), cfg.lane_near_z)]:
		var rows := ceili(span.y - span.x)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in rows + 1:
			for c in COLS + 1:
				var u := float(c) / COLS
				var pos := Vector3((u - 0.5) * cfg.lane_width, 0.001, lerpf(span.x, span.y, float(r) / rows))
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(u, (pos.z - far) / length))
				st.set_color(Color(1, 1, 1, warm_at(pos, Vector3.UP, _lamps) / WARM_MAX))
				st.add_vertex(pos)
		for r in rows:
			for c in COLS:
				var i := r * (COLS + 1) + c
				for k: int in [i, i + 1, i + COLS + 1, i + 1, i + COLS + 2, i + COLS + 1]:
					st.add_index(k)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = OFF
		add_child(mi)


# ---------- 鳥居 ----------

func _build_torii() -> void:
	var z := cfg.lane_far_z + 3.5
	var w := 5.3
	for sx: float in [-1.0, 1.0]:
		_cyl(0.46, 8.2, RED, Vector3(sx * w, 3.9, z))
		_cyl(0.64, 0.9, DARK, Vector3(sx * w, 0.1, z))
	# 上樑：黑色笠木壓在紅色島木上，兩端微微上翹
	_box(Vector3(12.6, 0.5, 0.9), RED, Vector3(0, 7.95, z))
	_box(Vector3(13.4, 0.34, 1.15), DARK, Vector3(0, 8.36, z))
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(1.8, 0.34, 1.15), DARK, Vector3(sx * 7.1, 8.53, z), Vector3(0, 0, sx * 12.0))
	# 貫
	_box(Vector3(12.0, 0.42, 0.6), RED, Vector3(0, 6.85, z))
	# 匾額
	_box(Vector3(0.95, 1.1, 0.2), DARK, Vector3(0, 7.4, z + 0.4))
	_box(Vector3(0.7, 0.86, 0.22), GOLD, Vector3(0, 7.4, z + 0.42))


# ---------- 出怪的神社 ----------

func _build_shrine() -> void:
	gate = ShrineGate.new()
	gate.position = Vector3(0, 0, cfg.lane_far_z - 4.5)
	# 跑道拉長後放大一點，遠遠看還是夠氣派
	gate.scale = Vector3.ONE * 1.12
	add_child(gate)
	gate.build()


# ---------- 兩側：石台、石燈籠、櫻花樹 ----------

func _build_sides() -> void:
	var far := cfg.lane_far_z - 2.0
	var length := cfg.lane_near_z - far
	var mid_z := (cfg.lane_near_z + far) * 0.5
	var half := cfg.lane_width * 0.5
	for sx: float in [-1.0, 1.0]:
		# 石台比球道低一點
		_box(Vector3(7.0, 0.6, length + 8.0), STONE_DARK, Vector3(sx * (half + 4.6), -0.5, mid_z - 2.0)).cast_shadow = OFF
		_box(Vector3(0.5, 0.25, length + 8.0), STONE, Vector3(sx * (half + 1.35), -0.1, mid_z - 2.0)).cast_shadow = OFF
		# 紅欄杆
		for k in int(length / 2.4):
			var pz := cfg.lane_near_z - 1.5 - k * 2.4
			_box(Vector3(0.16, 1.0, 0.16), RED, Vector3(sx * (half + 3.3), 0.3, pz))
		_box(Vector3(0.1, 0.12, length), RED, Vector3(sx * (half + 3.3), 0.7, mid_z))
		_box(Vector3(0.1, 0.1, length), RED, Vector3(sx * (half + 3.3), 0.35, mid_z))
		var lz := -1.5
		while lz > cfg.lane_far_z:
			_lantern(Vector3(sx * (half + 2.2), -0.2, lz))
			lz -= 6.5
		_fox(Vector3(sx * (half + 1.95), -0.2, -11.3), -sx)
		_banner(Vector3(sx * (half + 1.9), -0.2, -18.0), sx)
		_hanging_lantern(Vector3(sx * (half + 2.9), -0.2, -14.6), sx)
		_tree(Vector3(sx * (half + 4.4), 0.6, -10.0), 1.15)
		_tree(Vector3(sx * (half + 6.3), -0.2, -19.0), 1.4)
		_tree(Vector3(sx * (half + 5.8), -0.2, -26.0), 1.5)
		_tree(Vector3(sx * (half + 6.0), -0.2, -33.5), 1.6)
		_tree(Vector3(sx * (half + 5.4), -0.2, cfg.lane_far_z + 1.5), 1.7)
		_tree(Vector3(sx * (half + 7.0), -0.2, cfg.lane_far_z - 6.0), 2.1)


## 狐狸石像。art/models/scene_fox.glb 放進來就會改用模型。
func _fox(base: Vector3, facing: float) -> void:
	var fox: Node3D = LowPoly.load_model("scene_fox", FoxStatue.HEIGHT)
	if fox == null:
		fox = FoxStatue.new()
		(fox as FoxStatue).build()
	add_child(fox)
	fox.position = base
	# 面向玩家，再往球道內側轉一點
	fox.rotation_degrees.y = facing * 38.0


## 直立的神社旗，中間一個三巴紋。
func _banner(base: Vector3, sx: float) -> void:
	var cloth := Color(0.62, 0.1, 0.3)
	_cyl(0.07, 5.0, DARK, base + Vector3(sx * 0.75, 2.5, 0), Vector3.ZERO, -1.0, 6)
	_box(Vector3(1.75, 0.09, 0.09), DARK, base + Vector3(0, 4.7, 0))
	_box(Vector3(1.4, 2.7, 0.05), cloth, base + Vector3(-sx * 0.05, 3.3, 0))
	# 下擺的燕尾
	for k: float in [-1.0, 1.0]:
		_box(Vector3(0.5, 0.5, 0.05), cloth, base + Vector3(-sx * 0.05 + k * 0.35, 1.95, 0), Vector3(0, 0, 45))
	_decal(TOMOE, Color(1.0, 0.86, 0.9), 1.05, base + Vector3(-sx * 0.05, 3.45, 0.04))


## 吊在木架上的紙燈籠。
func _hanging_lantern(base: Vector3, sx: float) -> void:
	_cyl(0.09, 5.2, DARK, base + Vector3(sx * 0.5, 2.6, 0), Vector3.ZERO, -1.0, 6)
	_box(Vector3(1.5, 0.12, 0.12), DARK, base + Vector3(-sx * 0.1, 5.0, 0))
	var c := base + Vector3(-sx * 0.55, 4.15, 0)
	_cyl(0.03, 0.4, DARK, c + Vector3(0, 0.7, 0), Vector3.ZERO, -1.0, 4)
	_cyl(0.44, 0.9, GLOW, c, Vector3.ZERO, 0.52, 8).material_override = _mat(Color(1.0, 0.78, 0.42), true)
	_cyl(0.4, 0.14, DARK, c + Vector3(0, 0.5, 0), Vector3.ZERO, 0.3, 8)
	_cyl(0.3, 0.12, DARK, c + Vector3(0, -0.5, 0), Vector3.ZERO, 0.4, 8)
	_decal(SAKURA, Color(0.9, 0.38, 0.12), 0.5, c + Vector3(0, 0, 0.53), Vector3.ZERO, true)


func _lantern(base: Vector3) -> void:
	_box(Vector3(0.9, 0.3, 0.9), STONE, base + Vector3(0, 0.15, 0))
	_cyl(0.2, 1.3, STONE, base + Vector3(0, 0.95, 0), Vector3.ZERO, -1.0, 6)
	_box(Vector3(0.85, 0.16, 0.85), STONE, base + Vector3(0, 1.68, 0))
	_box(Vector3(0.62, 0.62, 0.62), GLOW, base + Vector3(0, 2.07, 0), Vector3.ZERO, true)
	for dx: float in [-1.0, 1.0]:
		for dz: float in [-1.0, 1.0]:
			_box(Vector3(0.09, 0.62, 0.09), STONE_DARK, base + Vector3(dx * 0.31, 2.07, dz * 0.31))
	_decal(SAKURA, Color(1.0, 0.97, 0.85), 0.46, base + Vector3(0, 2.07, 0.33), Vector3.ZERO, true)
	_cyl(0.78, 0.42, STONE_DARK, base + Vector3(0, 2.59, 0), Vector3(0, 45, 0), 0.12, 4)
	_ball(0.1, STONE_DARK, base + Vector3(0, 2.86, 0))
	_lamps.append(base + Vector3(0, 2.1, 0))


func _tree(base: Vector3, s: float) -> void:
	var bark := Color(0.28, 0.17, 0.16)
	_cyl(0.2 * s, 3.2 * s, bark, base + Vector3(0, 1.6 * s, 0), Vector3(0, 0, 6), 0.13 * s, 6)
	_cyl(0.1 * s, 1.6 * s, bark, base + Vector3(-0.55 * s, 3.0 * s, 0.1), Vector3(0, 0, 42), 0.06 * s, 5)
	_cyl(0.1 * s, 1.5 * s, bark, base + Vector3(0.45 * s, 3.2 * s, -0.1), Vector3(0, 0, -38), 0.06 * s, 5)
	var pinks: Array[Color] = [Color(0.82, 0.42, 0.62), Color(0.74, 0.34, 0.56), Color(0.88, 0.5, 0.68)]
	var blobs: Array[Vector3] = [
		Vector3(0, 4.0, 0), Vector3(-1.1, 3.7, 0.3), Vector3(1.0, 3.8, -0.2),
		Vector3(-0.4, 4.7, -0.3), Vector3(0.6, 4.6, 0.4), Vector3(0.0, 3.5, 0.9),
	]
	for i in blobs.size():
		var rad := randf_range(0.85, 1.15) * s
		_ball(rad, pinks[i % pinks.size()], base + blobs[i] * s)
		for k in 26:
			# 只撒朝鏡頭的那半面，看不到的不浪費
			var n := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(0.05, 1)).normalized()
			_blossoms.append(Transform3D(
				Basis.looking_at(-n, Vector3.UP).rotated(n, randf() * TAU).scaled(Vector3.ONE * randf_range(0.32, 0.52)),
				base + blobs[i] * s + n * rad * 0.99))


## 全部櫻花合成一次畫完，手機才不會吃力。
func _build_blossoms() -> void:
	var qm := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_texture = SAKURA
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = qm
	mm.instance_count = _blossoms.size()
	for i in _blossoms.size():
		mm.set_instance_transform(i, _blossoms[i])
		mm.set_instance_color(i, Color(0.95, 0.62, 0.78).lerp(Color(1.0, 0.86, 0.92), randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = OFF
	add_child(node)


# ---------- 飄落的花瓣 ----------

func _build_petals() -> void:
	var p := CPUParticles3D.new()
	p.amount = 46
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(6.0, 0.5, 13.0)
	p.position = Vector3(0, 8.0, -6.0)
	p.direction = Vector3(0.4, -1.0, 0.1)
	p.spread = 25.0
	p.gravity = Vector3(0.25, -0.35, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.1
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.17)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.75, 0.86)
	mat.albedo_texture = PETAL
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = mat
	p.mesh = qm
	p.cast_shadow = OFF
	add_child(p)
