class_name Fx
extends Node3D
## 所有一次性的畫面特效：撞擊火花、封印的符紙和光圈、飄字。
## 只負責畫，不碰遊戲狀態。

const FONT := preload("res://features/bowling/game_font.ttf")
## 同時存在的粒子團上限，連鎖很大時手機才不會卡
const MAX_BURSTS := 14
const PAPER := Color(1.0, 0.95, 0.78)

var default_radius := 1.9

var _bursts := 0


## 妖怪被球打中：幾顆往上噴的火花。
func hit(pos: Vector3) -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	_burst(pos, qm, Color(1.0, 0.85, 0.45), 8, 0.35, 5.0, -9.0)


## 同類封印：符紙四散，加上妖怪顏色的碎光和光圈。
func seal(pos: Vector3, color: Color) -> void:
	var paper := QuadMesh.new()
	paper.size = Vector2(0.2, 0.36)
	_burst(pos, paper, PAPER, 12, 0.9, 5.5, -7.0)
	var bit := QuadMesh.new()
	bit.size = Vector2(0.18, 0.18)
	_burst(pos, bit, color.lightened(0.25), 12, 0.6, 7.0, -6.0)
	ring(pos, color)


func ring(pos: Vector3, color: Color, radius := 0.0) -> void:
	if radius <= 0.0:
		radius = default_radius
	# 貼著地面往外擴的光圈
	var tm := TorusMesh.new()
	tm.inner_radius = 0.82
	tm.outer_radius = 1.0
	tm.rings = 28
	tm.ring_segments = 4
	_grow(tm, Vector3(pos.x, 0.12, pos.z), Color(color.lightened(0.3), 0.9), Vector3(radius, 0.25, radius), 0.38)
	# 中間一閃而過的光球
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	_grow(sm, pos, Color(color.lightened(0.5), 0.45), Vector3.ONE * radius * 0.6, 0.2)


func text(pos: Vector3, content: String, color: Color, size := 96) -> void:
	var l := Label3D.new()
	l.text = content
	l.font = FONT
	l.font_size = size
	l.outline_size = size / 4
	l.pixel_size = 0.008
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.outline_render_priority = 4
	l.position = pos
	l.scale = Vector3.ONE * 0.4
	add_child(l)
	var pop := l.create_tween()
	pop.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var t := l.create_tween().set_parallel(true)
	t.tween_property(l, "position:y", pos.y + 1.4, 0.9)
	t.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.6)
	t.tween_property(l, "outline_modulate:a", 0.0, 0.3).set_delay(0.6)
	t.chain().tween_callback(l.queue_free)


func _glow_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


func _grow(mesh: Mesh, pos: Vector3, color: Color, to_scale: Vector3, sec: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _glow_mat(color)
	mi.material_override = mat
	mi.position = pos
	mi.scale = to_scale * 0.15
	add_child(mi)
	var t := mi.create_tween().set_parallel(true)
	t.tween_property(mi, "scale", to_scale, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(mat, "albedo_color:a", 0.0, sec)
	t.chain().tween_callback(mi.queue_free)


func _burst(pos: Vector3, quad: QuadMesh, color: Color, amount: int, life: float, speed: float, gravity: float) -> void:
	if _bursts >= MAX_BURSTS:
		return
	_bursts += 1
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.6, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	var mat := _glow_mat(color)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	add_child(p)
	p.emitting = true
	var t := p.create_tween()
	t.tween_interval(life + 0.1)
	t.tween_callback(func() -> void:
		_bursts -= 1
		p.queue_free())
