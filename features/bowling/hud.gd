class_name Hud
extends CanvasLayer
## 畫面上的分數、連鎖、燈籠、波數、妖力，以及暫停和結束畫面。
## 只讀 ScoreKeeper，不改遊戲狀態；玩家按了什麼用訊號通知外面。

signal restart_requested
signal pause_changed(paused: bool)
signal settings_changed
signal charm_picked(id: String)

const INK := Color(0.1, 0.05, 0.15)
const PANEL := Color(0.14, 0.08, 0.24, 0.86)
const EDGE := Color(0.62, 0.48, 0.86)
const GOLD := Color(1.0, 0.82, 0.36)
const RED := Color(0.86, 0.24, 0.18)
const GAUGE_SIZE := Vector2(236, 30)
const MARGIN := 36.0

const HINT_AIM := "手指往上滑，球就照那條線滾\n一球碰到兩隻同類，就能封印"
const HINT_STEER := "滑彎的，球也會跟著彎\n球有限，用完牠們會衝過來"
const HINT_TURN_1 := "手指往上滑，球就照那條線滾\n撞倒的妖怪全部收伏"
const HINT_TURN_2 := "每丟一球，牠們往前跳一步\n別讓牠們跳過紅線"
const NUMERALS: Array[String] = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
## 投到第幾球之後不再顯示說明
const HINT_THROWS := 3

## 回合制：左下角改成顯示接下來的球。要在加進場景前設定
var turn_mode := false

var _root: Control
var _top: Control
var _score: Label
var _chain: Label
var _chain_tween: Tween
var _shown_chain := 0
var _best: Label
var _wave: Label
var _lives: HBoxContainer
var _lamps: Array[HudIcons.Lantern] = []
var _gauge: Panel
var _gauge_fill: Panel
var _gauge_style: StyleBoxFlat
var _banner: Label
var _banner_tween: Tween
var _hint_box: PanelContainer
var _hint: Label
var _throws := 0
var _frenzy: Frenzy

## 只在手機上自動暫停，電腦切視窗不停
var pause_on_leave := OS.has_feature("mobile")

var _pause_btn: Button
var _pause_menu: Control
var _sound_btn: Button
var _haptic_btn: Button
var _over: Control
var _over_title: Label
var _over_text: Label
var _over_btn: Button
var _balls: Label
var _ball_name: Label
var _next_row: HBoxContainer
var _mode_btn: Button
var _charm_view: Control
var _charm_row: VBoxContainer
var _shown_cards: Array[Dictionary] = []


# ---------- 小工具 ----------

func _make_label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", size / 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _box(fill: Color, edge: Color, radius := 22, border := 4, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


func _style_button(b: Button, fill: Color, edge: Color, radius := 26) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _box(fill, edge, radius))
	b.add_theme_stylebox_override("hover", _box(fill, edge, radius))
	b.add_theme_stylebox_override("disabled", _box(fill, edge, radius))
	b.add_theme_stylebox_override("pressed", _box(fill.darkened(0.3), edge, radius))


func _make_button(text: String, fill: Color, edge: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(560, 124)
	b.add_theme_font_size_override("font_size", 52)
	_style_button(b, fill, edge)
	b.pressed.connect(action)
	return b


## 蓋住整個畫面的深色底，中間一塊面板。回傳 [整層, 面板裡的直排容器]。
func _make_overlay() -> Array:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.1, 0.66)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(PANEL, 0.96), EDGE, 40, 6, 64))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 30)
	panel.add_child(col)
	return [shade, col]


# ---------- 建立畫面 ----------

func _ready() -> void:
	# 暫停時選單還要能按
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top)
	_build_top()
	_build_middle()
	_build_balls()
	_build_charms()
	_build_pause()
	_build_over()
	_fit_safe_area()
	get_viewport().size_changed.connect(_fit_safe_area)


## 避開瀏海和動態島。
func _fit_safe_area() -> void:
	var top := 0.0
	if OS.has_feature("mobile"):
		var win := DisplayServer.window_get_size()
		if win.y > 0:
			top = DisplayServer.get_display_safe_area().position.y * _root.get_viewport_rect().size.y / float(win.y)
	_top.offset_top = maxf(top + 12.0, 44.0)


func _build_top() -> void:
	_pause_btn = Button.new()
	_pause_btn.position = Vector2(MARGIN, 0)
	_pause_btn.size = Vector2(108, 108)
	_style_button(_pause_btn, PANEL, EDGE)
	_pause_btn.add_child(HudIcons.PauseBars.new())
	_pause_btn.pressed.connect(func() -> void: set_paused(true))
	_top.add_child(_pause_btn)

	_wave = _make_label("第一夜 1／10", 42)
	# 放在燈籠下面，分數變長時才不會疊到
	_wave.position = Vector2(MARGIN, 220)
	_wave.add_theme_stylebox_override("normal", _box(PANEL, EDGE, 18, 3, 12))
	_top.add_child(_wave)

	_lives = HBoxContainer.new()
	_lives.position = Vector2(MARGIN, 126)
	_lives.add_theme_constant_override("separation", 16)
	_lives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_lives)

	_score = _make_label("0", 112)
	_score.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_score.offset_top = -16
	_top.add_child(_score)

	_chain = _make_label("", 88, GOLD)
	_chain.add_theme_color_override("font_outline_color", Color(0.6, 0.12, 0.05))
	_chain.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_chain.offset_top = 118
	_top.add_child(_chain)

	var best_box := PanelContainer.new()
	best_box.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 22, 4, 16))
	best_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	best_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	best_box.offset_right = -MARGIN
	best_box.offset_left = -MARGIN
	best_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(best_box)
	_best = _make_label("最高分\n0", 36, Color(1, 0.92, 0.7))
	_best.custom_minimum_size.x = 180
	best_box.add_child(_best)

	# 妖力槽：右邊最高分下面
	_gauge = Panel.new()
	_gauge.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 15, 4))
	_gauge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_gauge.offset_left = -MARGIN - GAUGE_SIZE.x
	_gauge.offset_right = -MARGIN
	_gauge.offset_top = 202
	_gauge.offset_bottom = 202 + GAUGE_SIZE.y
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_gauge)
	_gauge_fill = Panel.new()
	_gauge_style = _box(Color(0.72, 0.4, 1.0), Color.TRANSPARENT, 10, 0)
	_gauge_fill.add_theme_stylebox_override("panel", _gauge_style)
	_gauge_fill.position = Vector2(5, 5)
	_gauge_fill.size = Vector2(0, GAUGE_SIZE.y - 10)
	_gauge_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.add_child(_gauge_fill)
	var name_label := _make_label("妖力", 38)
	name_label.position = Vector2(2, -50)
	_gauge.add_child(name_label)


func _build_middle() -> void:
	# 大字和說明放在球道中段，不擋妖怪也不擋球
	_banner = _make_label("", 120)
	_banner.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_banner.anchor_top = 0.4
	_banner.anchor_bottom = 0.4
	_banner.modulate.a = 0.0
	_root.add_child(_banner)

	_hint_box = PanelContainer.new()
	_hint_box.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 26, 4, 26))
	_hint_box.set_anchors_preset(Control.PRESET_CENTER)
	_hint_box.anchor_top = 0.58
	_hint_box.anchor_bottom = 0.58
	_hint_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint_box)
	_hint = _make_label(HINT_TURN_1 if turn_mode else HINT_AIM, 44)
	_hint_box.add_child(_hint)


## 左下角：剩幾顆球。
func _build_balls() -> void:
	if turn_mode:
		_build_queue()
		return
	var box := HBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = MARGIN
	box.offset_bottom = -80
	box.offset_top = -80
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	box.add_child(HudIcons.BallIcon.new())
	_balls = _make_label("", 96)
	box.add_child(_balls)


## 回合制左下角：手上這顆的名字，下面一排是接下來的球。
func _build_queue() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_left = MARGIN
	col.offset_bottom = -64
	col.offset_top = -64
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(col)
	_ball_name = _make_label("", 56)
	_ball_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_ball_name)
	_next_row = HBoxContainer.new()
	_next_row.add_theme_constant_override("separation", 8)
	_next_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_next_row)


func set_queue(queue: Array[Ball.Type]) -> void:
	_ball_name.text = Ball.TYPE_NAME[queue[0]]
	_ball_name.add_theme_color_override("font_color", Ball.TYPE_COLOR[queue[0]].lightened(0.45))
	for c in _next_row.get_children():
		c.queue_free()
	_next_row.add_child(_make_label("接著", 36, Color(0.88, 0.84, 0.96)))
	for i in range(1, queue.size()):
		_next_row.add_child(HudIcons.BallDot.new(Ball.TYPE_COLOR[queue[i]]))
	if queue.size() == 1:
		_next_row.add_child(_make_label("重新洗牌", 36, Color(0.88, 0.84, 0.96)))


func _build_charms() -> void:
	var made := _make_overlay()
	_charm_view = made[0]
	var col := made[1] as VBoxContainer
	col.add_child(_make_label("挑一張" if turn_mode else "挑一張符咒", 76, GOLD))
	_charm_row = VBoxContainer.new()
	_charm_row.add_theme_constant_override("separation", 26)
	col.add_child(_charm_row)


func _make_charm_card(c: Dictionary, level: int) -> Button:
	var b := _make_button("", PANEL, c.color, func() -> void: _pick_charm(c.id))
	b.custom_minimum_size = Vector2(780, 220)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 28
	row.add_theme_constant_override("separation", 32)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var seal := PanelContainer.new()
	seal.add_theme_stylebox_override("panel", _box(c.color, GOLD, 80, 6))
	seal.custom_minimum_size = Vector2(160, 160)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(seal)
	var icon := _make_label(c.icon, 92)
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.add_child(icon)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	for l: Label in [_make_label(c.name + ("（第 %d 張）" % (level + 1) if level > 0 else ""), 54), _make_label(c.desc, 40, Color(0.88, 0.84, 0.96))]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.add_child(l)
	return b


func _pick_charm(id: String) -> void:
	if not _charm_view.visible:
		return
	_charm_view.visible = false
	charm_picked.emit(id)


func _build_pause() -> void:
	var made := _make_overlay()
	_pause_menu = made[0]
	var col := made[1] as VBoxContainer
	col.add_child(_make_label("暫停", 84))
	col.add_child(_make_button("繼續", RED, GOLD, func() -> void: set_paused(false)))
	_sound_btn = _make_button("", PANEL, EDGE, _toggle_sound)
	col.add_child(_sound_btn)
	_haptic_btn = _make_button("", PANEL, EDGE, _toggle_haptics)
	col.add_child(_haptic_btn)
	col.add_child(_make_button("重新開始", PANEL, EDGE, _restart))
	_mode_btn = _make_button("改玩舊玩法" if turn_mode else "改玩新玩法", PANEL, GOLD, _switch_mode)
	col.add_child(_mode_btn)
	_refresh_settings()


func _build_over() -> void:
	var made := _make_overlay()
	_over = made[0]
	var col := made[1] as VBoxContainer
	_over_title = _make_label("", 84)
	col.add_child(_over_title)
	_over_text = _make_label("", 56)
	_over_text.add_theme_constant_override("line_spacing", 14)
	col.add_child(_over_text)
	_over_btn = _make_button("再玩一次", RED, GOLD, _restart)
	col.add_child(_over_btn)


# ---------- 暫停與設定 ----------

func set_paused(on: bool) -> void:
	if _over.visible or on == _pause_menu.visible:
		return
	_pause_menu.visible = on
	get_tree().paused = on
	pause_changed.emit(on)


func _restart() -> void:
	get_tree().paused = false
	restart_requested.emit()


## 換玩法要重新開一局。
func _switch_mode() -> void:
	Settings.turn_mode = not Settings.turn_mode
	Settings.save_file()
	_restart()


func _toggle_sound() -> void:
	Settings.sound = not Settings.sound
	_settings_edited()


func _toggle_haptics() -> void:
	Settings.haptics = not Settings.haptics
	_settings_edited()
	Settings.buzz(30)


func _settings_edited() -> void:
	Settings.save_file()
	_refresh_settings()
	settings_changed.emit()


func _refresh_settings() -> void:
	_sound_btn.text = "聲音：%s" % ("開" if Settings.sound else "關")
	_haptic_btn.text = "震動：%s" % ("開" if Settings.haptics else "關")


func _notification(what: int) -> void:
	# 手機切到別的 app、來電、拉下通知中心時自動暫停
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and pause_on_leave and _pause_menu != null:
		set_paused(true)


# ---------- 給 Main 呼叫 ----------

func bind_frenzy(frenzy: Frenzy) -> void:
	_frenzy = frenzy


## 畫面中央閃一行大字（百鬼夜行、大將來襲、全部封印）。
func flash(text: String, color := Color(0.6, 0.9, 1.0)) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_interval(1.0)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5)


func _process(_delta: float) -> void:
	if _frenzy == null or _gauge_fill == null:
		return
	var w := (GAUGE_SIZE.x - 10) * _frenzy.ratio()
	_gauge_fill.visible = w > 1.0
	_gauge_fill.size.x = w
	_gauge_style.bg_color = Color(0.45, 0.9, 1.0) if _frenzy.active else Color(0.72, 0.4, 1.0)


## 投出一球：前幾球依序換說明，之後收起來。
func on_throw() -> void:
	_throws += 1
	_hint.text = HINT_TURN_2 if turn_mode else HINT_STEER
	_hint_box.visible = _throws < HINT_THROWS


## 瞄準時把說明藏起來，才不會蓋住箭頭。
func set_aiming(on: bool) -> void:
	_hint_box.visible = not on and _throws < HINT_THROWS


func set_round(night: int, n: int, per_night: int) -> void:
	_wave.text = "第%s夜 %d／%d" % [_numeral(night), n, per_night]


static func _numeral(n: int) -> String:
	return NUMERALS[n - 1] if n <= NUMERALS.size() else str(n)


func set_balls(n: int) -> void:
	_balls.text = "x%d" % n
	_balls.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if n <= 1 else Color.WHITE)


func show_charms(cards: Array[Dictionary], charms: Charms) -> void:
	for c in _charm_row.get_children():
		c.queue_free()
	for c in cards:
		_charm_row.add_child(_make_charm_card(c, charms.level(c.id)))
	_shown_cards = cards
	_charm_view.visible = true
	# 剛出現時先不能按，免得上一劃的手指誤觸
	for b: Button in _charm_row.get_children():
		if not b.is_queued_for_deletion():
			b.disabled = true
			get_tree().create_timer(0.35).timeout.connect(b.set_disabled.bind(false))


static func comma(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s


func refresh(sk: ScoreKeeper) -> void:
	_score.text = comma(sk.score)
	_best.text = "最高分\n%s" % comma(maxi(sk.best, sk.score))
	_chain.text = "連鎖 x%d" % sk.chain if sk.chain >= 2 else ""
	if sk.chain >= 2 and sk.chain != _shown_chain:
		_pop_chain()
	_shown_chain = sk.chain
	while _lamps.size() < sk.cfg.lives:
		var lamp := HudIcons.Lantern.new()
		_lives.add_child(lamp)
		_lamps.append(lamp)
	for i in _lamps.size():
		_lamps[i].lit = i < sk.lives


func _pop_chain() -> void:
	if _chain_tween:
		_chain_tween.kill()
	_chain.pivot_offset = _chain.size * 0.5
	_chain.scale = Vector2.ONE * 1.45
	_chain_tween = _chain.create_tween()
	_chain_tween.tween_property(_chain, "scale", Vector2.ONE, 0.22).set_ease(Tween.EASE_OUT)


func show_game_over(sk: ScoreKeeper, night: int, n: int) -> void:
	_over_title.text = "新紀錄！" if sk.is_record else "遊戲結束"
	_over_title.add_theme_color_override("font_color", GOLD if sk.is_record else Color.WHITE)
	_over_text.text = "撐到第%s夜第 %d 關\n分數 %s\n最高連鎖 x%d\n最高分 %s" % [_numeral(night), n, comma(sk.score), sk.best_chain, comma(sk.best)]
	_hint_box.visible = false
	_pause_btn.visible = false
	_over.visible = true
	# 剛結束時先不能按，免得手指還在滑就誤觸重開
	_over_btn.disabled = true
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(_over_btn):
		_over_btn.disabled = false
