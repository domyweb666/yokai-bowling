class_name HudIcons
extends RefCounted
## 介面用的小圖示，全部用程式畫，不需要圖檔。


## 一盞燈籠：代表一條命。
class Lantern extends Control:
	var lit := true: set = set_lit

	func _init() -> void:
		custom_minimum_size = Vector2(62, 84)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_lit(on: bool) -> void:
		lit = on
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(31, 44)
		var body := Color(1.0, 0.5, 0.16) if lit else Color(0.27, 0.22, 0.32)
		var rib := Color(0.72, 0.24, 0.08) if lit else Color(0.17, 0.13, 0.22)
		var cap := Color(0.13, 0.08, 0.16)
		if lit:
			draw_circle(c, 40, Color(1.0, 0.65, 0.2, 0.2))
		draw_arc(Vector2(31, 14), 9, PI, TAU, 10, cap, 4.0, true)
		draw_set_transform(c, 0.0, Vector2(1.0, 1.05))
		draw_circle(Vector2.ZERO, 28, cap)
		draw_circle(Vector2.ZERO, 25, body)
		if lit:
			draw_circle(Vector2(0, 2), 15, Color(1.0, 0.86, 0.45, 0.9))
		draw_set_transform(Vector2.ZERO)
		for dy: float in [-13.0, 0.0, 13.0]:
			var w := sqrt(maxf(25.0 * 25.0 - dy * dy, 0.0)) - 2.0
			draw_line(c + Vector2(-w, dy), c + Vector2(w, dy), Color(rib, 0.75), 3.0, true)
		draw_rect(Rect2(17, 12, 28, 9), cap)
		draw_rect(Rect2(17, 68, 28, 9), cap)


## 剩餘球數旁邊的保齡球。
class BallIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(110, 110)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 52, Color(0.13, 0.08, 0.16))
		draw_circle(c, 46, Color(0.86, 0.2, 0.22))
		draw_circle(c + Vector2(-14, -16), 14, Color(1.0, 0.55, 0.5, 0.6))
		for p: Vector2 in [Vector2(8, -20), Vector2(24, -8), Vector2(6, -1)]:
			draw_circle(c + p, 6, Color(0.2, 0.05, 0.08))


## 球袋裡排隊的小球。
class BallDot extends Control:
	var color: Color

	func _init(c: Color) -> void:
		color = c
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 27, Color(0.13, 0.08, 0.16))
		draw_circle(c, 23, color)
		draw_circle(c + Vector2(-7, -8), 7, Color(1, 1, 1, 0.45))


## 暫停鍵中間的兩條直槓。
class PauseBars extends Control:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var h := size.y * 0.42
		for dx: float in [-13.0, 13.0]:
			draw_rect(Rect2(size.x * 0.5 + dx - 7.0, (size.y - h) * 0.5, 14, h), Color.WHITE)
