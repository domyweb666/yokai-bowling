class_name LowPoly
extends Node3D
## 用簡單幾何體拼東西的共用積木。場景、神社、石像都繼承這個。

var _mats := {}


func _mat(color: Color, unshaded := false) -> StandardMaterial3D:
	var key := "%s%s" % [color.to_html(), unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


func _add(mesh: Mesh, color: Color, pos: Vector3, rot_deg := Vector3.ZERO, unshaded := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, unshaded)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	add_child(mi)
	return mi


func _box(size: Vector3, color: Color, pos: Vector3, rot_deg := Vector3.ZERO, unshaded := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add(bm, color, pos, rot_deg, unshaded)


func _cyl(radius: float, height: float, color: Color, pos: Vector3, rot_deg := Vector3.ZERO, top := -1.0, sides := 10) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top < 0.0 else top
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	return _add(cm, color, pos, rot_deg)


func _ball(radius: float, color: Color, pos: Vector3, unshaded := false) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	return _add(sm, color, pos, Vector3.ZERO, unshaded)


## 貼一張平面圖案（紋樣、櫻花），朝 +Z。
func _decal(tex: Texture2D, color: Color, size: float, pos: Vector3, rot_deg := Vector3.ZERO, unshaded := false) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot_deg
	add_child(mi)
	return mi


## art/models/{file}.glb 有的話就載入，縮放到指定高度、底部貼地。沒有就回傳 null，由程式自己拼。
## Tripo 匯出的模型正面朝 +X，轉成朝 +Z。
static func load_model(file: String, height: float) -> Node3D:
	var path := "res://art/models/%s.glb" % file
	if not ResourceLoader.exists(path):
		return null
	var model := (load(path) as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.add_child(model)
	model.rotation_degrees.y = -90.0
	var box := AABB()
	var first := true
	for n: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var xf := n.transform
		var p := n.get_parent()
		while p != holder:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var b := xf * n.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if box.size.y <= 0.0:
		return holder
	var k := height / box.size.y
	holder.scale = Vector3.ONE * k
	model.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	return holder
