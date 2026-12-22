class_name Fx
extends Node3D
## 所有一次性的畫面特效：撞擊火花、封印的符紙和光圈、飄字。
## 只負責畫，不碰遊戲狀態。用過的節點收回來重複用，撞擊當下不用新建東西。

const FONT := preload("res://features/bowling/game_font.ttf")
## 同時存在的粒子團上限，連鎖很大時手機才不會卡
const MAX_BURSTS := 14
const PAPER := Color(1.0, 0.95, 0.78)
## 飄字固定用這個字級，大小靠縮放，才不會每種大小都重做一次字形
const FONT_SIZE := 128

## 粒子種類：紙片大小、數量、壽命、初速、重力
const BURSTS := {
	"spark": [Vector2(0.14, 0.14), 8, 0.35, 5.0, -9.0],
	"paper": [Vector2(0.2, 0.36), 12, 0.9, 5.5, -7.0],
	"bit": [Vector2(0.18, 0.18), 12, 0.6, 7.0, -6.0],
}

static var _burst_mat: StandardMaterial3D
static var _shrink: Curve
static var _burst_meshes := {}
static var _ring_mesh: TorusMesh
static var _flash_mesh: SphereMesh

var default_radius := 1.9

var _bursts := 0
## 閒置的節點：種類 -> 節點陣列
var _idle := {}


func _init() -> void:
	# 特效自己用 tween 動，不跟物理插值
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## 開場先把每種特效各畫一次，第一次撞擊才不會卡在編譯著色器。
## 藏在球道地板底下：鏡頭範圍內、會送去畫，但被地板擋住。
func prewarm() -> void:
	var spot := Vector3(0.0, -2.5, -10.0)
	for kind: String in BURSTS:
		_burst(kind, spot, PAPER)
	_grow("ring", _ring_shape(), spot, Color(1, 1, 1, 0.5), Vector3.ONE * 0.5, 0.2)
	_grow("flash", _flash_shape(), spot, Color(1, 1, 1, 0.5), Vector3.ONE * 0.5, 0.2)
	# 鬼火的材質不同，也要畫一次
	var wisp := FrenzyFx.make_wisps(1)
	wisp.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, spot))
	wisp.multimesh.set_instance_color(0, Color.WHITE)
	add_child(wisp)
	wisp.create_tween().tween_callback(wisp.queue_free).set_delay(0.2)
	# 飄字不會被地板擋住，所以縮到看不見；常用的字順便做好字形
	var l := _take("text", _make_label) as Label3D
	l.text = "0123456789+x 大將擊破"
	l.position = spot
	l.scale = Vector3.ONE * 0.001
	l.modulate = Color(1, 1, 1, 0.01)
	l.outline_modulate = Color(0, 0, 0, 0.01)
	l.create_tween().tween_callback(_give.bind("text", l)).set_delay(0.2)


## 妖怪被球打中：幾顆往上噴的火花。
func hit(pos: Vector3) -> void:
	_burst("spark", pos, Color(1.0, 0.85, 0.45))


## 同類封印：符紙四散，加上妖怪顏色的碎光和光圈。
func seal(pos: Vector3, color: Color) -> void:
	_burst("paper", pos, PAPER)
	_burst("bit", pos, color.lightened(0.25))
	ring(pos, color)


func ring(pos: Vector3, color: Color, radius := 0.0) -> void:
	if radius <= 0.0:
		radius = default_radius
	# 貼著地面往外擴的光圈
	_grow("ring", _ring_shape(), Vector3(pos.x, 0.12, pos.z), Color(color.lightened(0.3), 0.9), Vector3(radius, 0.25, radius), 0.38)
	# 中間一閃而過的光球
	_grow("flash", _flash_shape(), pos, Color(color.lightened(0.5), 0.45), Vector3.ONE * radius * 0.6, 0.2)


func text(pos: Vector3, content: String, color: Color, size := 96) -> void:
	var l := _take("text", _make_label) as Label3D
	var full := Vector3.ONE * (float(size) / FONT_SIZE)
	l.text = content
	l.modulate = color
	l.outline_modulate = Color.BLACK
	l.position = pos
	l.scale = full * 0.4
	var pop := l.create_tween()
	pop.tween_property(l, "scale", full, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var t := l.create_tween().set_parallel(true)
	t.tween_property(l, "position:y", pos.y + 1.4, 0.9)
	t.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.6)
	t.tween_property(l, "outline_modulate:a", 0.0, 0.3).set_delay(0.6)
	t.chain().tween_callback(_give.bind("text", l))


# ---------- 重複使用的節點 ----------

func _take(kind: String, make: Callable) -> Node3D:
	var pool: Array = _idle.get_or_add(kind, [])
	var node: Node3D
	if pool.is_empty():
		node = make.call()
		add_child(node)
	else:
		node = pool.pop_back()
	node.visible = true
	return node


func _give(kind: String, node: Node3D) -> void:
	node.visible = false
	_idle[kind].append(node)


func _make_label() -> Label3D:
	var l := Label3D.new()
	l.font = FONT
	l.font_size = FONT_SIZE
	l.outline_size = FONT_SIZE / 4
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.outline_render_priority = 4
	return l


static func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _ring_shape() -> TorusMesh:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.82
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 28
		_ring_mesh.ring_segments = 4
	return _ring_mesh


static func _flash_shape() -> SphereMesh:
	if _flash_mesh == null:
		_flash_mesh = SphereMesh.new()
		_flash_mesh.radius = 1.0
		_flash_mesh.height = 2.0
		_flash_mesh.radial_segments = 16
		_flash_mesh.rings = 8
	return _flash_mesh


func _make_grower(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 各自淡出，所以材質一個節點一份
	mi.material_override = _glow_mat()
	return mi


func _grow(kind: String, mesh: Mesh, pos: Vector3, color: Color, to_scale: Vector3, sec: float) -> void:
	var mi := _take(kind, _make_grower.bind(mesh)) as MeshInstance3D
	var mat := mi.material_override as StandardMaterial3D
	mat.albedo_color = color
	mi.position = pos
	mi.scale = to_scale * 0.15
	var t := mi.create_tween().set_parallel(true)
	t.tween_property(mi, "scale", to_scale, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(mat, "albedo_color:a", 0.0, sec)
	t.chain().tween_callback(_give.bind(kind, mi))


static func _burst_mesh(kind: String) -> QuadMesh:
	if _burst_meshes.has(kind):
		return _burst_meshes[kind]
	if _burst_mat == null:
		_burst_mat = _glow_mat()
		_burst_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_burst_mat.billboard_keep_scale = true
		# 顏色由粒子帶，全部粒子共用這一份材質
		_burst_mat.vertex_color_use_as_albedo = true
		_burst_mat.vertex_color_is_srgb = true
	var quad := QuadMesh.new()
	quad.size = BURSTS[kind][0]
	quad.material = _burst_mat
	_burst_meshes[kind] = quad
	return quad


func _make_burst(kind: String) -> CPUParticles3D:
	if _shrink == null:
		_shrink = Curve.new()
		_shrink.add_point(Vector2(0, 1))
		_shrink.add_point(Vector2(0.6, 1))
		_shrink.add_point(Vector2(1, 0))
	var spec: Array = BURSTS[kind]
	var speed: float = spec[3]
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = spec[1]
	p.lifetime = spec[2]
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, spec[4], 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _shrink
	p.mesh = _burst_mesh(kind)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _burst(kind: String, pos: Vector3, color: Color) -> void:
	if _bursts >= MAX_BURSTS:
		return
	_bursts += 1
	var p := _take(kind, _make_burst.bind(kind)) as CPUParticles3D
	p.color = color
	p.position = pos
	p.restart()
	var t := p.create_tween()
	t.tween_interval(p.lifetime + 0.1)
	t.tween_callback(func() -> void:
		_bursts -= 1
		_give(kind, p))
