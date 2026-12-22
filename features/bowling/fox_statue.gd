class_name FoxStatue
extends LowPoly
## 坐在石座上的狐狸石像，正面朝 +Z，原點在石座底部。
## 這是程式拼的版本；有 art/models/scene_fox.glb 時場景會直接用模型。

const TOMOE := preload("res://features/bowling/textures/crest_tomoe.png")
const HEIGHT := 3.3

const FUR := Color(0.86, 0.84, 0.92)
const FUR_SHADE := Color(0.7, 0.67, 0.79)
const STONE := Color(0.6, 0.56, 0.66)
const STONE_DARK := Color(0.45, 0.42, 0.52)
const MOSS := Color(0.45, 0.58, 0.2)
const RED := Color(0.85, 0.14, 0.12)
const INK := Color(0.1, 0.07, 0.1)


func build() -> void:
	# 石座
	_box(Vector3(1.5, 0.28, 1.4), STONE, Vector3(0, 0.14, 0))
	_cyl(0.92, 0.75, STONE_DARK, Vector3(0, 0.62, 0), Vector3(0, 45, 0), 0.74, 4)
	_box(Vector3(1.24, 0.22, 1.2), STONE.lightened(0.08), Vector3(0, 1.08, 0))
	_decal(TOMOE, STONE_DARK.darkened(0.35), 0.5, Vector3(0, 0.62, 0.62), Vector3(-10, 0, 0))
	_box(Vector3(0.36, 0.05, 0.4), MOSS, Vector3(-0.46, 1.18, 0.42))
	_box(Vector3(0.3, 0.05, 0.3), MOSS, Vector3(0.55, 0.28, 0.52))
	var y := 1.19
	# 身體：前面高、後面低的坐姿
	_oval(Vector3(0.36, 0.5, 0.34), FUR, Vector3(0, y + 0.55, 0.08), Vector3(14, 0, 0))
	_oval(Vector3(0.42, 0.36, 0.42), FUR_SHADE, Vector3(0, y + 0.32, -0.2))
	for sx: float in [-1.0, 1.0]:
		_oval(Vector3(0.17, 0.27, 0.3), FUR, Vector3(sx * 0.35, y + 0.26, -0.08))
		_cyl(0.1, 0.62, FUR, Vector3(sx * 0.15, y + 0.33, 0.34), Vector3.ZERO, 0.12, 7)
		_oval(Vector3(0.12, 0.08, 0.17), FUR, Vector3(sx * 0.15, y + 0.06, 0.41))
		_oval(Vector3(0.11, 0.08, 0.17), FUR_SHADE, Vector3(sx * 0.38, y + 0.06, 0.24))
	# 尾巴：一節一節往上捲
	var tail: Array[Vector4] = [
		Vector4(0.0, 0.2, -0.5, 0.16), Vector4(0.0, 0.45, -0.66, 0.2), Vector4(0.0, 0.75, -0.68, 0.2),
		Vector4(0.0, 1.02, -0.58, 0.15), Vector4(0.0, 1.22, -0.5, 0.09),
	]
	for t in tail:
		_oval(Vector3(t.w, t.w * 1.25, t.w), FUR_SHADE if t.w < 0.18 else FUR, Vector3(t.x, y + t.y, t.z))
	# 紅圍巾
	_cyl(0.34, 0.16, RED, Vector3(0, y + 0.98, 0.14), Vector3(8, 0, 0), 0.29, 9)
	_box(Vector3(0.34, 0.46, 0.07), RED, Vector3(0, y + 0.72, 0.42), Vector3(-10, 0, 0))
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.16, 0.38, 0.06), RED.darkened(0.15), Vector3(sx * 0.19, y + 0.74, 0.39), Vector3(-10, sx * 14, sx * 8))
	# 頭
	var h := Vector3(0, y + 1.32, 0.16)
	_oval(Vector3(0.38, 0.34, 0.34), FUR.lightened(0.15), h)
	_cyl(0.2, 0.34, FUR.lightened(0.15), h + Vector3(0, -0.1, 0.36), Vector3(90, 0, 0), 0.07, 7)
	_oval(Vector3(0.055, 0.045, 0.045), INK, h + Vector3(0, -0.07, 0.54))
	for sx: float in [-1.0, 1.0]:
		_cyl(0.16, 0.5, FUR, h + Vector3(sx * 0.22, 0.42, -0.03), Vector3(0, 0, -sx * 10), 0.0, 4)
		_cyl(0.09, 0.36, RED, h + Vector3(sx * 0.215, 0.39, 0.055), Vector3(0, 0, -sx * 10), 0.0, 4)
		# 瞇瞇眼和紅色臉紋
		_box(Vector3(0.17, 0.035, 0.05), INK, h + Vector3(sx * 0.17, 0.04, 0.3), Vector3(0, sx * 28, sx * 16))
		_box(Vector3(0.12, 0.03, 0.05), RED, h + Vector3(sx * 0.26, -0.06, 0.25), Vector3(0, sx * 45, sx * 14))
	_box(Vector3(0.05, 0.14, 0.04), RED, h + Vector3(0, 0.19, 0.29), Vector3(-32, 0, 0))


func _oval(radii: Vector3, color: Color, pos: Vector3, rot_deg := Vector3.ZERO) -> void:
	var mi := _ball(1.0, color, pos)
	mi.rotation_degrees = rot_deg
	mi.scale = radii
