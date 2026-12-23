class_name SnowHud
extends Hud
## 滾雪球的介面：黏了幾隻、離神社多遠、結果。面板和按鈕樣式沿用保齡球版。

const HINT := "手指左右滑，球就跟著走\n白瓶身撞下去，紅瓶身快閃開"

var _bar_fill: Panel
var _bar_w := 0.0
var _count_tween: Tween
var _meter: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top)
	_build_snow_top()
	_build_middle()
	_hint.text = HINT
	# 大字放上面，不擋前面的路
	_banner.anchor_top = 0.2
	_banner.anchor_bottom = 0.2
	_banner.add_theme_font_size_override("font_size", 84)
	_build_pause()
	_mode_btn.text = "回保齡球版"
	_build_over()
	_over_btn.text = "再滾一次"
	_fit_safe_area()
	get_viewport().size_changed.connect(_fit_safe_area)


func _process(_delta: float) -> void:
	pass


func _build_snow_top() -> void:
	_pause_btn = Button.new()
	_pause_btn.position = Vector2(MARGIN, 0)
	_pause_btn.size = Vector2(108, 108)
	_style_button(_pause_btn, PANEL, EDGE)
	_pause_btn.add_child(HudIcons.PauseBars.new())
	_pause_btn.pressed.connect(func() -> void: set_paused(true))
	_top.add_child(_pause_btn)

	# 離神社多遠
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 17, 4))
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = MARGIN + 140
	bar.offset_right = -MARGIN
	bar.offset_top = 36
	bar.offset_bottom = 70
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(bar)
	_bar_fill = Panel.new()
	_bar_fill.add_theme_stylebox_override("panel", _box(GOLD, Color.TRANSPARENT, 11, 0))
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.offset_left = 6
	_bar_fill.offset_top = 6
	_bar_fill.offset_bottom = -6
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_bar_fill)

	_score = _make_label("0 隻", 128)
	_score.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_score.offset_top = 96
	_top.add_child(_score)

	_meter = _make_label("", 150, GOLD)
	_meter.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_meter.offset_top = 250
	_top.add_child(_meter)


func set_progress(t: float) -> void:
	_bar_fill.anchor_right = clampf(t, 0.03, 1.0)
	_bar_fill.offset_right = -6


func set_count(n: int, lost := false) -> void:
	_score.text = "%d 隻" % n
	_score.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35) if lost else Color.WHITE)
	if _count_tween:
		_count_tween.kill()
	_score.pivot_offset = _score.size * 0.5
	_score.scale = Vector2.ONE * (1.3 if lost else 1.14)
	_count_tween = _score.create_tween()
	_count_tween.tween_property(_score, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT)


func clear_flash() -> void:
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0


func hide_hint() -> void:
	_hint_box.visible = false


func set_meter(m: int) -> void:
	_meter.text = "%s 公尺" % comma(m)


func show_result(title: String, body: String, good: bool) -> void:
	_over_title.text = title
	_over_title.add_theme_color_override("font_color", GOLD if good else Color.WHITE)
	_over_text.text = body
	_meter.text = ""
	_pause_btn.visible = false
	_over.visible = true
	_over_btn.disabled = true
	await get_tree().create_timer(0.4).timeout
	if is_instance_valid(_over_btn):
		_over_btn.disabled = false


func _switch_mode() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://features/bowling/main.tscn")
