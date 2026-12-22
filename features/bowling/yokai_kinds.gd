class_name YokaiKinds
extends RefCounted
## 八種妖怪的頭部模組。art/models/yokai_head_{id}.glb 存在就用 Tripo 模型，
## 沒有就用灰盒幾何體。其他程式只認 kind 編號，不用跟著改。

const HEAD_Y := 0.87
const HEAD_RADIUS := 0.45
const MODEL_PATH := "res://art/models/yokai_head_%s.glb"
## 模型縮放到這個高度（含角、帽子等突出物），底部對齊灰盒頭的底部。
const MODEL_HEIGHT := 1.15
## Tripo 匯出的模型臉朝 +X，轉成朝 +Z。
const MODEL_YAW_DEG := -90.0

const KINDS: Array[Dictionary] = [
	{"id": "oni", "name": "赤鬼", "color": Color(0.86, 0.16, 0.14), "shape": "horns"},
	{"id": "kappa", "name": "河童", "color": Color(0.30, 0.68, 0.22), "shape": "dish"},
	{"id": "tengu", "name": "天狗", "color": Color(0.75, 0.10, 0.25), "shape": "nose"},
	{"id": "kitsune", "name": "狐妖", "color": Color(0.96, 0.62, 0.15), "shape": "ears"},
	{"id": "nekomata", "name": "貓又", "color": Color(0.58, 0.30, 0.85), "shape": "ears"},
	{"id": "yukionna", "name": "雪女", "color": Color(0.62, 0.80, 0.98), "shape": "hair"},
	{"id": "karakasa", "name": "唐傘小僧", "color": Color(0.98, 0.85, 0.20), "shape": "cone"},
	{"id": "chochin", "name": "提燈小僧", "color": Color(1.0, 0.50, 0.10), "shape": "lantern"},
]

## 讀過的模型：id -> _model_parts 的結果
static var _models := {}


static func count() -> int:
	return KINDS.size()


static func color_of(kind: int) -> Color:
	return KINDS[kind]["color"]


static func name_of(kind: int) -> String:
	return KINDS[kind]["name"]


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m


static func _part(mesh: Mesh, color: Color, pos: Vector3, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	return mi


## 回傳一顆頭，原點在頭的中心，臉朝 +Z（朝玩家）。
static func make_head(kind: int) -> Node3D:
	var info: Dictionary = KINDS[kind]
	var color: Color = info["color"]
	var head := Node3D.new()
	head.name = "Head"
	var model := _make_model(info["id"])
	if model != null:
		head.add_child(model)
		return head
	var r := HEAD_RADIUS

	var skull := SphereMesh.new()
	skull.radius = r
	skull.height = r * 2.0
	skull.radial_segments = 12
	skull.rings = 6
	head.add_child(_part(skull, color, Vector3.ZERO))

	# 眼睛
	var eye := SphereMesh.new()
	eye.radius = 0.07
	eye.height = 0.14
	eye.radial_segments = 8
	eye.rings = 4
	for sx: float in [-1.0, 1.0]:
		head.add_child(_part(eye, Color(0.05, 0.05, 0.08), Vector3(sx * 0.14, 0.06, r * 0.9)))

	match info["shape"]:
		"horns":
			var horn := CylinderMesh.new()
			horn.top_radius = 0.0
			horn.bottom_radius = 0.08
			horn.height = 0.26
			horn.radial_segments = 6
			for sx: float in [-1.0, 1.0]:
				head.add_child(_part(horn, Color(0.98, 0.82, 0.2), Vector3(sx * 0.2, r + 0.05, 0.0), Vector3(0, 0, -sx * 15.0)))
		"dish":
			var dish := CylinderMesh.new()
			dish.top_radius = 0.2
			dish.bottom_radius = 0.2
			dish.height = 0.1
			dish.radial_segments = 10
			head.add_child(_part(dish, Color(0.45, 0.8, 1.0), Vector3(0, r, 0)))
			var beak := BoxMesh.new()
			beak.size = Vector3(0.22, 0.08, 0.18)
			head.add_child(_part(beak, Color(1.0, 0.8, 0.1), Vector3(0, -0.08, r)))
		"nose":
			var nose := CylinderMesh.new()
			nose.top_radius = 0.07
			nose.bottom_radius = 0.07
			nose.height = 0.45
			nose.radial_segments = 8
			head.add_child(_part(nose, color.lightened(0.15), Vector3(0, -0.04, r + 0.15), Vector3(90, 0, 0)))
			var hat := BoxMesh.new()
			hat.size = Vector3(0.22, 0.16, 0.22)
			head.add_child(_part(hat, Color(0.12, 0.12, 0.14), Vector3(0, r + 0.04, 0)))
		"ears":
			var ear := PrismMesh.new()
			ear.size = Vector3(0.22, 0.3, 0.1)
			for sx: float in [-1.0, 1.0]:
				head.add_child(_part(ear, color.darkened(0.1), Vector3(sx * 0.22, r + 0.06, 0)))
			if info["id"] == "kitsune":
				var muzzle := SphereMesh.new()
				muzzle.radius = 0.13
				muzzle.height = 0.2
				muzzle.radial_segments = 8
				muzzle.rings = 4
				head.add_child(_part(muzzle, Color(1, 0.97, 0.9), Vector3(0, -0.1, r * 0.85)))
		"hair":
			var hair := CylinderMesh.new()
			hair.top_radius = r * 0.9
			hair.bottom_radius = r * 1.15
			hair.height = 0.5
			hair.radial_segments = 10
			head.add_child(_part(hair, color.darkened(0.12), Vector3(0, -0.12, -0.08)))
			var flake := BoxMesh.new()
			flake.size = Vector3(0.14, 0.14, 0.04)
			head.add_child(_part(flake, Color.WHITE, Vector3(0.24, 0.24, 0.2), Vector3(0, 0, 45)))
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.03
			cone.bottom_radius = r * 1.6
			cone.height = 0.36
			cone.radial_segments = 10
			head.add_child(_part(cone, Color(0.88, 0.2, 0.2), Vector3(0, r * 0.75, 0)))
			var tongue := BoxMesh.new()
			tongue.size = Vector3(0.12, 0.2, 0.05)
			head.add_child(_part(tongue, Color(0.95, 0.3, 0.35), Vector3(0, -0.2, r * 0.9)))
		"lantern":
			var band := CylinderMesh.new()
			band.top_radius = 0.2
			band.bottom_radius = 0.2
			band.height = 0.08
			band.radial_segments = 10
			head.add_child(_part(band, Color(0.15, 0.12, 0.1), Vector3(0, r, 0)))
			head.add_child(_part(band, Color(0.15, 0.12, 0.1), Vector3(0, -r, 0)))
			var mouth := BoxMesh.new()
			mouth.size = Vector3(0.3, 0.08, 0.05)
			head.add_child(_part(mouth, Color(0.08, 0.05, 0.05), Vector3(0, -0.14, r * 0.92)))
	return head


## 全部的頭先讀進來，開場做一次，出怪時就不用讀檔。
static func preload_models() -> void:
	for info in KINDS:
		_model_parts(info["id"])


static func _make_model(id: String) -> Node3D:
	var parts := _model_parts(id)
	if parts.is_empty():
		return null
	var model := Node3D.new()
	for part: Array in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		model.add_child(mi)
	return model


## 模型拆成 [網格, 縮放好的位置]，每種只讀一次、只量一次大小，之後共用。
static func _model_parts(id: String) -> Array:
	if _models.has(id):
		return _models[id]
	var parts := []
	_models[id] = parts
	var path := MODEL_PATH % id
	if not ResourceLoader.exists(path):
		return parts
	var scene := load(path) as PackedScene
	if scene == null:
		return parts
	var model := scene.instantiate() as Node3D
	model.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(MODEL_YAW_DEG)), Vector3.ZERO)
	var box := _bounds(model, Transform3D.IDENTITY)
	var fit := Transform3D.IDENTITY
	if box.size.y > 0.0:
		var s := MODEL_HEIGHT / box.size.y
		var center := box.get_center()
		fit = Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(-center.x * s, -HEAD_RADIUS - box.position.y * s, -center.z * s))
	_collect(model, fit, parts)
	model.free()
	return parts


static func _collect(node: Node, xf: Transform3D, parts: Array) -> void:
	if node is Node3D:
		xf = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		parts.append([(node as MeshInstance3D).mesh, xf])
	for c in node.get_children():
		_collect(c, xf, parts)


static func _bounds(node: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var has := false
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = here * (node as MeshInstance3D).mesh.get_aabb()
		has = true
	for c in node.get_children():
		var b := _bounds(c, here)
		if b.size == Vector3.ZERO:
			continue
		out = out.merge(b) if has else b
		has = true
	return out
