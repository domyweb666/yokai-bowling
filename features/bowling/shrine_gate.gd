class_name ShrineGate
extends LowPoly
## 妖怪出來的神社：大門打開，門裡燒著紫色鬼火。原點在門口正下方的地面，正面朝 +Z。
## art/models/scene_shrine.glb 放進來就會換成模型，門口的鬼火照樣由這裡畫。

const TOMOE := preload("res://features/bowling/textures/crest_tomoe.png")
const SAKURA := preload("res://features/bowling/textures/sakura.png")
const PORTAL := preload("res://features/bowling/portal.gdshader")

const RED := Color(0.86, 0.2, 0.14)
const RED_DARK := Color(0.5, 0.1, 0.12)
const PURPLE := Color(0.38, 0.24, 0.62)
const PURPLE_DARK := Color(0.27, 0.17, 0.46)
const GOLD := Color(0.98, 0.76, 0.22)
const STONE := Color(0.55, 0.51, 0.62)
const STONE_DARK := Color(0.4, 0.37, 0.48)
const WOOD := Color(0.5, 0.25, 0.14)
const GLOW := Color(1.0, 0.78, 0.36)

## 整間的高度（到屋脊的金飾），也是模型縮放的目標
const HEIGHT := 8.0
const FLOOR_Y := 0.75
const DOOR := Vector2(2.9, 3.0)
const IDLE_POWER := 0.45
## 模型版的門洞：寬高、門檻離地高度、鬼火平面的前後位置（模型中心為 0）
const MODEL_DOOR := Vector2(2.6, 2.4)
const MODEL_FLOOR_Y := 1.2
const MODEL_DOOR_Z := 1.5

var _portal: ShaderMaterial
var _opening := DOOR
var _floor_y := FLOOR_Y
var _light: OmniLight3D


func build() -> void:
	var model := LowPoly.load_model("scene_shrine", HEIGHT)
	if model != null:
		add_child(model)
		_opening = MODEL_DOOR
		_floor_y = MODEL_FLOOR_Y
		# 往後推，讓門洞平面剛好落在原點
		model.position.z = -MODEL_DOOR_Z
		for sx: float in [-1.0, 1.0]:
			_fill_door(sx)
	else:
		_build_base()
		_build_body()
		_build_roof()
		_build_rope()
	for sx: float in [-1.0, 1.0]:
		_build_lamp(Vector3(sx * 4.5, 0, 1.1))
	_build_portal()


## 妖怪出來的起點：門裡面一點，還被鬼火擋著看不到。
func exit_point() -> Vector3:
	return to_global(Vector3(0, _floor_y, -0.9))


## 每一波出怪時，門口的火猛然竄高。
func flare() -> void:
	var t := create_tween()
	t.tween_method(_set_power, 1.3, 1.3, 0.8)
	t.tween_method(_set_power, 1.3, IDLE_POWER, 1.2)


func _set_power(p: float) -> void:
	_portal.set_shader_parameter("power", p)
	_light.light_energy = 1.5 + p * 3.0


func _build_portal() -> void:
	_portal = ShaderMaterial.new()
	_portal.shader = PORTAL
	var qm := QuadMesh.new()
	qm.size = _opening
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = _portal
	mi.position = Vector3(0, _floor_y + _opening.y * 0.5, 0.02)
	add_child(mi)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.75, 0.3, 1.0)
	_light.omni_range = 9.0
	_light.position = Vector3(0, 2.2, 1.6)
	add_child(_light)
	_set_power(IDLE_POWER)


func _build_base() -> void:
	_box(Vector3(9.4, 0.4, 5.6), STONE, Vector3(0, 0.2, -2.4))
	_box(Vector3(8.6, 0.36, 5.0), STONE_DARK, Vector3(0, 0.57, -2.4))
	for i in 3:
		_box(Vector3(3.6, 0.25, 0.45), STONE.lightened(0.05 * i), Vector3(0, 0.125 + i * 0.25, 1.35 - i * 0.42))
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.4, 0.62, 1.5), STONE, Vector3(sx * 2.0, 0.31, 0.85))


func _build_body() -> void:
	var wall_h := 3.5
	var top := FLOOR_Y + wall_h
	_box(Vector3(7.0, wall_h, 3.8), RED_DARK, Vector3(0, FLOOR_Y + wall_h * 0.5, -2.0))
	for sx: float in [-1.0, 1.0]:
		for x: float in [1.7, 3.5]:
			_box(Vector3(0.42, wall_h, 0.42), RED, Vector3(sx * x, FLOOR_Y + wall_h * 0.5, 0.0))
		# 透光的格子窗
		_box(Vector3(1.3, 1.5, 0.06), GLOW, Vector3(sx * 2.6, FLOOR_Y + 1.9, -0.08), Vector3.ZERO, true)
		for k in 4:
			_box(Vector3(0.09, 1.5, 0.08), WOOD, Vector3(sx * 2.6 + (k - 1.5) * 0.32, FLOOR_Y + 1.9, -0.03))
		_box(Vector3(1.4, 0.3, 0.2), RED, Vector3(sx * 2.6, FLOOR_Y + 0.75, 0.0))
		_door(sx)
		_box(Vector3(0.55, 0.45, 0.5), GOLD, Vector3(sx * 3.7, top - 0.1, 0.15))
	_box(Vector3(7.7, 0.45, 0.55), RED, Vector3(0, top, 0.0))
	_box(Vector3(3.4, 0.3, 0.5), RED, Vector3(0, FLOOR_Y + DOOR.y + 0.15, 0.0))


## 往外打開的門板，上面一個金色圓牌。
func _door(sx: float) -> void:
	var leaf := LowPoly.new()
	leaf.position = Vector3(sx * DOOR.x * 0.5, FLOOR_Y, 0.25)
	leaf.rotation_degrees.y = -sx * 28.0
	add_child(leaf)
	leaf._box(Vector3(1.4, DOOR.y - 0.1, 0.12), WOOD, Vector3(sx * 0.7, DOOR.y * 0.5, 0))
	leaf._box(Vector3(1.12, DOOR.y - 0.4, 0.14), WOOD.lightened(0.12), Vector3(sx * 0.7, DOOR.y * 0.5, 0))
	leaf._cyl(0.44, 0.08, GOLD, Vector3(sx * 0.7, DOOR.y * 0.52, 0.09), Vector3(90, 0, 0), -1.0, 16)
	leaf._decal(TOMOE, RED, 0.7, Vector3(sx * 0.7, DOOR.y * 0.52, 0.14))


## Tripo 模型的門只有外框，中間是空的，這裡補上門板和圓紋。
func _fill_door(sx: float) -> void:
	var leaf := LowPoly.new()
	leaf.position = Vector3(sx * 1.7, 2.3, 2.5 - MODEL_DOOR_Z)
	leaf.rotation_degrees.y = -sx * 56.0
	add_child(leaf)
	leaf._box(Vector3(1.3, 1.95, 0.06), WOOD.lightened(0.1), Vector3.ZERO)
	leaf._cyl(0.5, 0.05, GOLD, Vector3(0, 0, 0.05), Vector3(90, 0, 0), -1.0, 16)
	leaf._decal(TOMOE, RED, 0.8, Vector3(0, 0, 0.09))


## 屋頂曲線：中間高，往兩邊滑下來，到屋簷微微翹起。
func _roof_y(x: float) -> float:
	var t := absf(x) / 5.0
	return 4.75 + 2.35 * pow(1.0 - t, 1.7) + 0.5 * pow(t, 5.0)


func _build_roof() -> void:
	var seg := 7
	for sx: float in [-1.0, 1.0]:
		for i in seg:
			var x0 := 5.0 * i / seg
			var x1 := 5.0 * (i + 1) / seg
			var a := Vector2(x0, _roof_y(x0))
			var b := Vector2(x1, _roof_y(x1))
			var mid := (a + b) * 0.5
			var ang := rad_to_deg(atan2(b.y - a.y, b.x - a.x))
			var len := a.distance_to(b) + 0.1
			_box(Vector3(len, 0.3, 4.9), PURPLE_DARK, Vector3(sx * mid.x, mid.y, -1.7), Vector3(0, 0, sx * ang))
			# 正面比較厚的簷口
			_box(Vector3(len, 0.62, 0.45), PURPLE, Vector3(sx * mid.x, mid.y, 0.95), Vector3(0, 0, sx * ang))
		_box(Vector3(0.75, 0.6, 0.6), GOLD, Vector3(sx * 3.0, _roof_y(3.0) + 0.5, 0.2), Vector3(0, 0, -sx * 12.0))
		_box(Vector3(0.8, 0.6, 0.6), GOLD, Vector3(sx * 1.35, _roof_y(1.35) + 0.75, 0.1), Vector3(0, 0, -sx * 28.0))
	# 山牆和圓紋
	var gable := PrismMesh.new()
	gable.size = Vector3(6.0, 1.7, 0.3)
	_add(gable, RED, Vector3(0, 5.35, 0.6))
	_cyl(0.78, 0.14, GOLD, Vector3(0, 5.55, 0.95), Vector3(90, 0, 0), -1.0, 20)
	_cyl(0.68, 0.16, RED, Vector3(0, 5.55, 0.97), Vector3(90, 0, 0), -1.0, 20)
	_decal(TOMOE, Color(1.0, 0.86, 0.5), 1.1, Vector3(0, 5.55, 1.07))
	# 屋脊金飾
	_box(Vector3(1.05, 0.95, 0.7), GOLD, Vector3(0, 6.95, 1.05))
	_box(Vector3(1.2, 1.0, 4.6), GOLD.darkened(0.08), Vector3(0, 7.5, -1.5))


func _build_rope() -> void:
	var rope := Color(0.96, 0.74, 0.28)
	var pts: Array[Vector3] = []
	for i in 9:
		var t := i / 8.0
		pts.append(Vector3(lerpf(-2.7, 2.7, t), 4.6 - sin(t * PI) * 0.45, 0.75))
	for i in 8:
		var a := pts[i]
		var b := pts[i + 1]
		var thick := 0.17 + 0.09 * (1.0 - absf(i - 3.5) / 3.5)
		_cyl(thick, a.distance_to(b) + 0.1, rope, (a + b) * 0.5, Vector3(0, 0, rad_to_deg(atan2(b.y - a.y, b.x - a.x)) - 90.0), -1.0, 7)
	for i: int in [0, 8]:
		_ball(0.36, rope, pts[i])
	_ball(0.42, GOLD, Vector3(0, 3.75, 0.8))
	_cyl(0.47, 0.12, GOLD.darkened(0.2), Vector3(0, 3.7, 0.8), Vector3.ZERO, -1.0, 12)
	# 御幣：左右錯開的白紙
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			_box(Vector3(0.3, 0.32, 0.04), Color(0.98, 0.97, 0.94), Vector3(sx * 1.25 + (0.1 if k % 2 == 0 else -0.1), 3.95 - k * 0.27, 0.8), Vector3(0, 0, 18))


## 門口兩側的紅燈籠。
func _build_lamp(base: Vector3) -> void:
	_box(Vector3(1.1, 0.5, 1.1), STONE, base + Vector3(0, 0.25, 0))
	_box(Vector3(0.36, 1.2, 0.36), RED, base + Vector3(0, 1.05, 0))
	_box(Vector3(0.95, 0.16, 0.95), RED, base + Vector3(0, 1.7, 0))
	_box(Vector3(0.78, 0.86, 0.78), GLOW, base + Vector3(0, 2.2, 0), Vector3.ZERO, true)
	for dx: float in [-1.0, 1.0]:
		for dz: float in [-1.0, 1.0]:
			_box(Vector3(0.12, 0.9, 0.12), RED, base + Vector3(dx * 0.4, 2.2, dz * 0.4))
	_decal(SAKURA, Color(0.95, 0.42, 0.14), 0.55, base + Vector3(0, 2.2, 0.41), Vector3.ZERO, true)
	_cyl(1.0, 0.5, PURPLE, base + Vector3(0, 2.88, 0), Vector3(0, 45, 0), 0.15, 4)
	_ball(0.14, GOLD, base + Vector3(0, 3.2, 0))
