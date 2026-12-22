class_name LowPoly
extends Node3D
## 用簡單幾何體拼東西的共用積木。場景、神社、石像都繼承這個。

## 燈籠暖光的顏色、強度、照多遠（跟原本的 OmniLight3D 同一組數字，改成烘進頂點）
const WARM := Color(1.0, 0.72, 0.32)
const WARM_ENERGY := 1.3
const WARM_RANGE := 5.0
## 頂點透明度 1.0 代表的暖光量
const WARM_MAX := 3.0
## 大塊的面切到這麼細，烘進去的光才平順
const BAKE_STEP := 1.25

## 受光零件共用的材質：頂點色是顏色，頂點透明度是燈籠照到的暖光。
const LIT_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec3 warm : source_color;
uniform float warm_max;
void vertex() {
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.75;
	EMISSION = COLOR.rgb * warm * (COLOR.a * warm_max);
}
"""

static var _lit: ShaderMaterial
static var _flats := {}
## 單位形狀的頂點資料。讀網格資料要等顯示卡，同形狀只讀一次，重開一局也沿用。
static var _shapes := {}


## 合併到一半的大網格
class Part:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()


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


# ---------- 合併 ----------

static func _lit_material() -> ShaderMaterial:
	if _lit == null:
		var sh := Shader.new()
		sh.code = LIT_CODE
		_lit = ShaderMaterial.new()
		_lit.shader = sh
		_lit.set_shader_parameter("warm", WARM)
		_lit.set_shader_parameter("warm_max", WARM_MAX)
	return _lit


## 一點照到多少燈籠光，算法跟引擎的 OmniLight3D 一樣（沒有反光那部分）。
static func warm_at(pos: Vector3, normal: Vector3, lamps: PackedVector3Array) -> float:
	var sum := 0.0
	for lamp in lamps:
		var to := lamp - pos
		var d := to.length()
		if d >= WARM_RANGE or d < 0.01:
			continue
		var k := (d * d) / (WARM_RANGE * WARM_RANGE)
		var fade := 1.0 - k * k
		sum += maxf(normal.dot(to) / d, 0.0) * fade * fade / d
	return sum * WARM_ENERGY


## 把 root 底下用積木拼的靜態零件合併成幾個大網格，原本的節點刪掉。
## 只收「內建幾何體＋StandardMaterial3D」，模型、鬼火那種自訂材質不會動到。
## split_z：比它遠的另外一塊，門口的紫光就不會算到近處的東西。
static func merge(root: Node3D, lamps: PackedVector3Array, split_z: float) -> void:
	var groups := {}
	var inv := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mat := mi.material_override as StandardMaterial3D
		if mat == null or not mi.mesh is PrimitiveMesh:
			continue
		var xf := inv * mi.global_transform if root.is_inside_tree() else _xform_to(mi, root)
		var lit := mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
		var bake := lit and mat.albedo_texture == null
		var near_lamps := PackedVector3Array()
		var size := Vector3.ONE
		if mi.mesh is BoxMesh:
			size = (mi.mesh as BoxMesh).size
		elif mi.mesh is SphereMesh:
			size = Vector3.ONE * (mi.mesh as SphereMesh).radius
		if bake:
			# 積木的原點都在正中央，抓個夠大的範圍就好
			var reach := (xf * AABB(-size * 0.5, size) if mi.mesh is BoxMesh else xf * mi.mesh.get_aabb()).grow(WARM_RANGE)
			for lamp in lamps:
				if reach.has_point(lamp):
					near_lamps.append(lamp)
		var src := _shape(mi.mesh as PrimitiveMesh, not near_lamps.is_empty())
		xf = xf * Transform3D(Basis.from_scale(size), Vector3.ZERO)
		# 會發光的、星星月亮不投影
		var shadow := mi.cast_shadow if lit else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var key := [mat.albedo_texture, lit, mat.transparency, shadow]
		if not groups.has(key):
			groups[key] = [Part.new(), Part.new()]
		_append(groups[key], src, xf, mat.albedo_color, near_lamps, bake, split_z if lit else -INF)
		mi.get_parent().remove_child(mi)
		mi.free()

	for key: Array in groups:
		for part: Part in groups[key]:
			if part.index.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = part.verts
			arrays[Mesh.ARRAY_NORMAL] = part.normals
			arrays[Mesh.ARRAY_COLOR] = part.colors
			if key[0] != null:
				arrays[Mesh.ARRAY_TEX_UV] = part.uvs
			arrays[Mesh.ARRAY_INDEX] = part.index
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var node := MeshInstance3D.new()
			node.mesh = am
			node.material_override = _lit_material() if key[1] and key[0] == null else _flat_material(key[0], key[1], key[2])
			node.cast_shadow = key[3]
			root.add_child(node)


## 方塊和球用單位大小的樣板（之後再縮放），其他形狀照原尺寸。fine：大塊的方塊切細來接燈籠光。
static func _shape(mesh: PrimitiveMesh, fine: bool) -> Array:
	var key: Variant = mesh
	var unit := mesh
	if mesh is BoxMesh:
		var cuts := Vector3i((mesh as BoxMesh).size / BAKE_STEP) if fine else Vector3i.ZERO
		key = cuts
		if not _shapes.has(key):
			var bm := BoxMesh.new()
			bm.subdivide_width = cuts.x
			bm.subdivide_height = cuts.y
			bm.subdivide_depth = cuts.z
			unit = bm
	elif mesh is SphereMesh:
		var sm := mesh as SphereMesh
		key = Vector2i(sm.radial_segments, sm.rings)
		if not _shapes.has(key):
			sm = sm.duplicate() as SphereMesh
			sm.radius = 1.0
			sm.height = 2.0
			unit = sm
	elif mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		key = [cm.top_radius, cm.bottom_radius, cm.height, cm.radial_segments]
	elif mesh is QuadMesh:
		key = (mesh as QuadMesh).size
	else:
		return mesh.get_mesh_arrays()
	if not _shapes.has(key):
		_shapes[key] = unit.get_mesh_arrays()
	return _shapes[key]


static func _xform_to(node: Node3D, root: Node3D) -> Transform3D:
	var xf := node.transform
	var p := node.get_parent()
	while p != root:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## 不受光的零件和貼花用的材質，顏色一樣放在頂點。
static func _flat_material(tex: Texture2D, lit: bool, transparency: int) -> StandardMaterial3D:
	var key := [tex, lit, transparency]
	if _flats.has(key):
		return _flats[key]
	var m := StandardMaterial3D.new()
	_flats[key] = m
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = tex
	m.transparency = transparency
	m.roughness = 0.75 if tex == null else 1.0
	if not lit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## 一個零件接到大網格後面，三角形依遠近分到兩塊。
static func _append(parts: Array, src: Array, xf: Transform3D, color: Color, lamps: PackedVector3Array, bake: bool, split_z: float) -> void:
	var verts: PackedVector3Array = xf * (src[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	# 有縮放時法線要用反轉置矩陣，不然會歪
	var normals: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (src[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var colors := PackedColorArray()
	colors.resize(verts.size())
	for i in verts.size():
		normals[i] = normals[i].normalized()
		if bake:
			color.a = warm_at(verts[i], normals[i], lamps) / WARM_MAX
		colors[i] = color
	var index: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var z_min := INF
	var z_max := -INF
	for v in verts:
		z_min = minf(z_min, v.z)
		z_max = maxf(z_max, v.z)
	if z_min >= split_z:
		_push(parts[0], verts, normals, colors, src[Mesh.ARRAY_TEX_UV], index)
	elif z_max <= split_z:
		_push(parts[1], verts, normals, colors, src[Mesh.ARRAY_TEX_UV], index)
	else:
		# 跨兩塊的只有幾條長零件，用不到的頂點留著無妨
		var near := PackedInt32Array()
		var far := PackedInt32Array()
		for t in range(0, index.size(), 3):
			var tri := index.slice(t, t + 3)
			if (verts[tri[0]].z + verts[tri[1]].z + verts[tri[2]].z) / 3.0 < split_z:
				far.append_array(tri)
			else:
				near.append_array(tri)
		_push(parts[0], verts, normals, colors, src[Mesh.ARRAY_TEX_UV], near)
		_push(parts[1], verts, normals, colors, src[Mesh.ARRAY_TEX_UV], far)


static func _push(part: Part, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, index: PackedInt32Array) -> void:
	var base := part.verts.size()
	part.verts.append_array(verts)
	part.normals.append_array(normals)
	part.colors.append_array(colors)
	part.uvs.append_array(uvs)
	var at := part.index.size()
	part.index.resize(at + index.size())
	for i in index.size():
		part.index[at + i] = base + index[i]
