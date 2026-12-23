class_name SnowHud
extends Hud
## 滾雪球的介面：黏了幾隻、離神社多遠、結果。面板和按鈕樣式沿用保齡球版。

signal ball_picked(kind: int)

const ICON := "res://features/snowball/icons/%s.png"
const HINT := "手指左右滑，球就跟著走\n白瓶身撞下去，紅瓶身快閃開"

var _bar_fill: Panel
var _bar_w := 0.0
var _count_tween: Tween
var _meter: Label
var _picker: VBoxContainer
var _picker_text: Label
var _picks := {}
var _weight_box: Panel
var _weight_fill: Panel
var _weight_style: StyleBoxFlat
var _weight_text: Label
var _need := 1
var _boss_name := ""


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
	_hint_box.anchor_top = 0.53
	_hint_box.anchor_bottom = 0.53
	# 大字放上面，不擋前面的路
	_banner.anchor_top = 0.24
	_banner.anchor_bottom = 0.24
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

	# 你幾斤、大將幾斤
	_weight_box = Panel.new()
	_weight_box.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 30, 4))
	_weight_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_weight_box.offset_left = -330
	_weight_box.offset_right = 330
	_weight_box.offset_top = 276
	_weight_box.offset_bottom = 340
	_weight_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_weight_box)
	_weight_style = _box(EDGE, Color.TRANSPARENT, 24, 0)
	_weight_fill = Panel.new()
	_weight_fill.add_theme_stylebox_override("panel", _weight_style)
	_weight_fill.position = Vector2(8, 8)
	_weight_fill.size = Vector2(48, 48)
	_weight_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weight_box.add_child(_weight_fill)
	_weight_text = _make_label("", 38)
	_weight_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weight_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weight_box.add_child(_weight_text)

	_meter = _make_label("", 150, GOLD)
	_meter.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_meter.offset_top = 250
	_top.add_child(_meter)


## 開局前挑球：收服的可以點，還沒的只看得到黑影。第一隻大將還沒打贏就不顯示。
func build_picker(cfg: SnowConfig, mine: Array[int]) -> void:
	_picker = VBoxContainer.new()
	_picker.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_picker.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_picker.offset_left = MARGIN
	_picker.offset_right = -MARGIN
	_picker.offset_top = -90
	_picker.offset_bottom = -90
	_picker.add_theme_constant_override("separation", 12)
	_picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picker.visible = mine.size() > 1
	_root.add_child(_picker)
	_picker_text = _make_label("", 42)
	_picker.add_child(_picker_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picker.add_child(row)
	var all: Array[int] = [SnowBalls.PLAIN]
	for b: Array in cfg.bosses:
		all.append(b[0])
	for kind in all:
		var b := Button.new()
		b.custom_minimum_size = Vector2(105, 120)
		_style_button(b, PANEL, EDGE, 20)
		var pic := TextureRect.new()
		pic.texture = load(ICON % ("plain" if kind == SnowBalls.PLAIN else str(YokaiKinds.KINDS[kind]["id"])))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		if mine.has(kind):
			b.pressed.connect(func() -> void: ball_picked.emit(kind))
			_picks[kind] = b
		else:
			b.disabled = true
			pic.modulate = Color(0, 0, 0, 0.6)
		row.add_child(b)


func show_ball(kind: int) -> void:
	_picker_text.text = "%s：%s" % [SnowBalls.name_of(kind), SnowBalls.text_of(kind)]
	for k: int in _picks:
		if k == kind:
			_style_button(_picks[k], Color(0.45, 0.28, 0.7), GOLD, 20)
		else:
			_style_button(_picks[k], PANEL, EDGE, 20)


func hide_picker() -> void:
	_picker.visible = false


func on_picker(at: Vector2) -> bool:
	return _picker.visible and _picker.get_global_rect().grow(16.0).has_point(at)


func set_progress(t: float) -> void:
	_bar_fill.anchor_right = clampf(t, 0.03, 1.0)
	_bar_fill.offset_right = -6


func set_boss(level: int, boss_name: String, need: int) -> void:
	_need = need
	_boss_name = boss_name
	var intro := "第 %d 隻：%s %d 斤\n黏得比牠重，才撞得飛" % [level, boss_name, need]
	_hint.text = HINT + "\n\n" + intro if level == 1 else intro
	set_weight(0.0)


func set_weight(mass: float) -> void:
	var t := clampf(mass / _need, 0.0, 1.0)
	_weight_text.text = "%d / %s %d 斤" % [int(mass), _boss_name, _need]
	_weight_fill.visible = t > 0.0
	_weight_fill.size.x = maxf(644.0 * t, 48.0)
	_weight_style.bg_color = Color(0.85, 0.55, 0.1) if t >= 1.0 else Color(0.5, 0.3, 0.8)


func hide_weight() -> void:
	_weight_box.visible = false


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


func show_result(title: String, body: String, good: bool, next: String) -> void:
	_over_title.text = title
	_over_title.add_theme_color_override("font_color", GOLD if good else Color.WHITE)
	_over_text.text = body
	_over_btn.text = next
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
