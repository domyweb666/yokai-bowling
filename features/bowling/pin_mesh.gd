class_name PinMesh
extends RefCounted
## 所有妖怪共用的保齡球瓶身。用一條輪廓線繞一圈產生，改 PROFILE 就能調胖瘦。
## 原點在瓶身中間，高度 -0.5 ~ 0.5，跟碰撞用的膠囊對齊。

## 輪廓：(高度, 半徑)，由下往上
const PROFILE: Array[Vector2] = [
	Vector2(-0.50, 0.00),
	Vector2(-0.50, 0.17),
	Vector2(-0.43, 0.23),
	Vector2(-0.24, 0.30),
	Vector2(-0.04, 0.30),
	Vector2(0.14, 0.22),
	Vector2(0.30, 0.14),
	Vector2(0.42, 0.13),
	Vector2(0.50, 0.15),
	Vector2(0.50, 0.00),
]
const SEGMENTS := 12

static var _mesh: ArrayMesh
static var _mats := {}


static func get_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		var a0 := TAU * i / SEGMENTS
		var a1 := TAU * (i + 1) / SEGMENTS
		for j in PROFILE.size() - 1:
			var p0 := PROFILE[j]
			var p1 := PROFILE[j + 1]
			var v00 := Vector3(p0.y * cos(a0), p0.x, p0.y * sin(a0))
			var v01 := Vector3(p0.y * cos(a1), p0.x, p0.y * sin(a1))
			var v10 := Vector3(p1.y * cos(a0), p1.x, p1.y * sin(a0))
			var v11 := Vector3(p1.y * cos(a1), p1.x, p1.y * sin(a1))
			for v: Vector3 in [v00, v01, v10, v10, v01, v11]:
				st.add_vertex(v)
	# 不共用頂點，算出來是一面一面的低多邊形質感
	st.generate_normals()
	_mesh = st.commit()
	return _mesh


## 同色共用一份。要改單獨一隻的顏色，先 duplicate() 再改。
static func material(color: Color) -> StandardMaterial3D:
	if _mats.has(color):
		return _mats[color]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	_mats[color] = mat
	return mat
