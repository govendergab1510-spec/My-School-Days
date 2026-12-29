class_name GameHUD
extends CanvasLayer
## High-definition 1920x1080 anime HUD for After Bell Brawl:
## Health & Spirit/Mood meters, School Period Clock, Combo/KO badge,
## Speech bubble for NPC dialogue, Speed Lines comic flash, Start overlay,
## Thumbstick (bottom-left), and Punch / Jump / Grab-Talk buttons (bottom-right).

signal start_requested
signal restart_requested
signal punch_pressed
signal jump_pressed
signal grab_pressed

var thumbstick: Thumbstick
var _title_overlay: Control
var _ko_overlay: Control
var _speed_lines: TextureRect
var _hp_bar: ProgressBar
var _hp_trail: ProgressBar
var _spirit_bar: ProgressBar
var _clock_lbl: Label
var _period_lbl: Label
var _score_lbl: Label
var _combo_lbl: Label
var _speech_panel: PanelContainer
var _speech_name: Label
var _speech_text: Label
var _speech_timer: float = 0.0
var _speed_timer: float = 0.0
var _font_display: Font
var _font_body: Font


func _ready() -> void:
	layer = 10
	_load_fonts()
	_build_ui()
	GameClock.clock_updated.connect(_on_clock)
	GameClock.score_updated.connect(_on_score)


func _load_fonts() -> void:
	var fd: FontFile = load("res://assets/fonts/Fredoka.ttf")
	var fdv := FontVariation.new()
	fdv.base_font = fd
	fdv.variation_opentype = {2003265652: 700}
	_font_display = fdv

	var fb: FontFile = load("res://assets/fonts/Nunito.ttf")
	var fbv := FontVariation.new()
	fbv.base_font = fb
	fbv.variation_opentype = {2003265652: 700}
	_font_body = fbv


func _box(bg: Color, radius: int = 18, border: int = 5, border_col: Color = Color(0.11, 0.08, 0.17, 1.0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_width_left = border
	sb.border_width_top = border
	sb.border_width_right = border
	sb.border_width_bottom = border + 4
	sb.border_color = border_col
	sb.shadow_color = Color(0.08, 0.05, 0.14, 0.30)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _style_btn(btn: Button, bg: Color, text_col: Color, fsize: int = 34, radius: int = 999) -> void:
	btn.add_theme_font_override("font", _font_display)
	btn.add_theme_font_size_override("font_size", fsize)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_stylebox_override("normal", _box(bg, radius, 5))
	btn.add_theme_stylebox_override("hover", _box(bg.lightened(0.10), radius, 5))
	btn.add_theme_stylebox_override("pressed", _box(bg.darkened(0.12), radius, 4))


func _make_meter(fill_col: Color, bg_col: Color, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.custom_minimum_size = Vector2(400, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.corner_radius_top_left = 10
	bg.corner_radius_top_right = 10
	bg.corner_radius_bottom_left = 10
	bg.corner_radius_bottom_right = 10
	bg.border_width_left = 4
	bg.border_width_top = 4
	bg.border_width_right = 4
	bg.border_width_bottom = 4
	bg.border_color = Color(0.11, 0.08, 0.17, 1.0)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.corner_radius_top_left = 8
	fg.corner_radius_top_right = 8
	fg.corner_radius_bottom_left = 8
	fg.corner_radius_bottom_right = 8
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _lbl(txt: String, size: int, col: Color, display: bool = true) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", _font_display if display else _font_body)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.11, 0.08, 0.17, 1.0))
	l.add_theme_constant_override("outline_size", 6 if size >= 32 else 4)
	return l


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# High-contrast anime comic speed-lines overlay (only visible during heavy impacts!)
	_speed_lines = TextureRect.new()
	_speed_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_speed_lines.texture = SpriteLoader.load_png("res://assets/sprites/fx/speed_lines.png")
	_speed_lines.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_speed_lines.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_lines.visible = false
	root.add_child(_speed_lines)

	# --- TOP-LEFT: Anime Health & Spirit/Mood Meters ---
	var stats_card := PanelContainer.new()
	stats_card.position = Vector2(30, 26)
	stats_card.add_theme_stylebox_override("panel", _box(Color(1.0, 0.97, 0.93, 0.94), 22, 5))
	root.add_child(stats_card)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	stats_card.add_child(sv)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	sv.add_child(hdr)
	hdr.add_child(_lbl("HARU", 30, Color(1.0, 0.34, 0.56)))
	hdr.add_child(_lbl("HP / SPIRIT", 20, Color(0.28, 0.24, 0.36), false))

	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(400, 32)
	sv.add_child(hp_wrap)
	_hp_trail = _make_meter(Color(1.0, 0.85, 0.25), Color(0.20, 0.16, 0.25), 32)
	_hp_trail.size = Vector2(400, 32)
	hp_wrap.add_child(_hp_trail)
	_hp_bar = _make_meter(Color(1.0, 0.28, 0.42), Color(0.0, 0.0, 0.0, 0.0), 32)
	_hp_bar.size = Vector2(400, 32)
	hp_wrap.add_child(_hp_bar)

	_spirit_bar = _make_meter(Color(0.26, 0.78, 1.0), Color(0.18, 0.16, 0.28), 22)
	sv.add_child(_spirit_bar)

	# --- TOP-CENTER: School Period Clock ---
	var clk_card := PanelContainer.new()
	clk_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clk_card.offset_left = -210
	clk_card.offset_top = 24
	clk_card.offset_right = 210
	clk_card.offset_bottom = 128
	clk_card.add_theme_stylebox_override("panel", _box(Color(1.0, 0.96, 0.88, 0.95), 22, 5))
	root.add_child(clk_card)

	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 2)
	clk_card.add_child(cv)
	_clock_lbl = _lbl("14:55", 34, Color(0.15, 0.11, 0.24))
	_clock_lbl.add_theme_constant_override("outline_size", 0)
	_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_clock_lbl)
	_period_lbl = _lbl("After Bell Soon!", 24, Color(0.95, 0.28, 0.48))
	_period_lbl.add_theme_constant_override("outline_size", 0)
	_period_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_period_lbl)

	# --- TOP-RIGHT: Score & Combo ---
	var sc_card := PanelContainer.new()
	sc_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sc_card.offset_left = -330
	sc_card.offset_top = 26
	sc_card.offset_right = -30
	sc_card.offset_bottom = 128
	sc_card.add_theme_stylebox_override("panel", _box(Color(1.0, 0.96, 0.92, 0.94), 22, 5))
	root.add_child(sc_card)

	var scv := VBoxContainer.new()
	scv.alignment = BoxContainer.ALIGNMENT_CENTER
	sc_card.add_child(scv)
	_score_lbl = _lbl("SCORE 0  •  KO 0", 24, Color(0.16, 0.12, 0.24))
	_score_lbl.add_theme_constant_override("outline_size", 0)
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scv.add_child(_score_lbl)
	_combo_lbl = _lbl("", 28, Color(1.0, 0.45, 0.18))
	_combo_lbl.add_theme_constant_override("outline_size", 0)
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scv.add_child(_combo_lbl)

	# --- Speech Bubble ---
	_speech_panel = PanelContainer.new()
	_speech_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speech_panel.offset_left = -430
	_speech_panel.offset_top = -230
	_speech_panel.offset_right = 430
	_speech_panel.offset_bottom = -88
	_speech_panel.add_theme_stylebox_override("panel", _box(Color(1.0, 0.98, 0.95, 0.97), 24, 5))
	_speech_panel.visible = false
	root.add_child(_speech_panel)
	var spv := VBoxContainer.new()
	_speech_panel.add_child(spv)
	_speech_name = _lbl("NPC", 26, Color(0.95, 0.30, 0.50))
	_speech_name.add_theme_constant_override("outline_size", 0)
	spv.add_child(_speech_name)
	_speech_text = _lbl("", 24, Color(0.16, 0.12, 0.24), false)
	_speech_text.add_theme_constant_override("outline_size", 0)
	_speech_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spv.add_child(_speech_text)

	# --- BOTTOM-LEFT: Android Virtual Thumbstick ---
	thumbstick = Thumbstick.new()
	thumbstick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	thumbstick.offset_left = 44
	thumbstick.offset_top = -324
	thumbstick.offset_right = 324
	thumbstick.offset_bottom = -44
	root.add_child(thumbstick)

	# --- BOTTOM-RIGHT: Punch, Jump, Grab/Talk Buttons ---
	var punch_btn := Button.new()
	punch_btn.text = "PUNCH"
	punch_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	punch_btn.offset_left = -260
	punch_btn.offset_top = -250
	punch_btn.offset_right = -52
	punch_btn.offset_bottom = -46
	_style_btn(punch_btn, Color(1.0, 0.28, 0.44), Color.WHITE, 36, 110)
	punch_btn.pressed.connect(func(): punch_pressed.emit())
	root.add_child(punch_btn)

	var jump_btn := Button.new()
	jump_btn.text = "JUMP"
	jump_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_btn.offset_left = -456
	jump_btn.offset_top = -184
	jump_btn.offset_right = -290
	jump_btn.offset_bottom = -44
	_style_btn(jump_btn, Color(0.24, 0.72, 1.0), Color.WHITE, 30, 80)
	jump_btn.pressed.connect(func(): jump_pressed.emit())
	root.add_child(jump_btn)

	var grab_btn := Button.new()
	grab_btn.text = "GRAB / TALK"
	grab_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grab_btn.offset_left = -428
	grab_btn.offset_top = -318
	grab_btn.offset_right = -210
	grab_btn.offset_bottom = -208
	_style_btn(grab_btn, Color(1.0, 0.78, 0.22), Color(0.14, 0.10, 0.20), 24, 58)
	grab_btn.pressed.connect(func(): grab_pressed.emit())
	root.add_child(grab_btn)

	# --- Title Start Overlay ---
	_title_overlay = Control.new()
	_title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_title_overlay)

	var dim := Panel.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_theme_stylebox_override("panel", _box(Color(0.12, 0.08, 0.20, 0.45), 0, 0))
	_title_overlay.add_child(dim)

	var t_center := CenterContainer.new()
	t_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_overlay.add_child(t_center)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 22)
	t_center.add_child(tv)

	var logo := _lbl("AFTER BELL BRAWL", 92, Color(1.0, 0.90, 0.28))
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_constant_override("outline_size", 16)
	tv.add_child(logo)

	var sub := _lbl("2.5D Anime School-Life & Street Brawler", 34, Color.WHITE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(sub)

	var start_b := Button.new()
	start_b.text = "TAP TO START!"
	start_b.custom_minimum_size = Vector2(440, 108)
	start_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_btn(start_b, Color(1.0, 0.34, 0.56), Color.WHITE, 44, 34)
	start_b.pressed.connect(func():
		AudioManager.play_sfx("school_bell", -1.5)
		_title_overlay.visible = false
		start_requested.emit()
	)
	tv.add_child(start_b)

	# --- KO Overlay ---
	_ko_overlay = Control.new()
	_ko_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ko_overlay.visible = false
	root.add_child(_ko_overlay)

	var k_center := CenterContainer.new()
	k_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ko_overlay.add_child(k_center)
	var kv := VBoxContainer.new()
	kv.add_theme_constant_override("separation", 24)
	k_center.add_child(kv)
	var ko_lbl := _lbl("KNOCKED OUT!", 84, Color(1.0, 0.30, 0.42))
	ko_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kv.add_child(ko_lbl)
	var retry := Button.new()
	retry.text = "GET BACK UP!"
	retry.custom_minimum_size = Vector2(380, 94)
	retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_btn(retry, Color(0.24, 0.78, 0.56), Color.WHITE, 36, 28)
	retry.pressed.connect(func():
		_ko_overlay.visible = false
		restart_requested.emit()
	)
	kv.add_child(retry)


func update_meters(hp: float, max_hp: float, spirit: float, max_spirit: float) -> void:
	_hp_bar.value = (hp / maxf(1.0, max_hp)) * 100.0
	_spirit_bar.value = (spirit / maxf(1.0, max_spirit)) * 100.0


func flash_speed_lines(duration: float = 0.14) -> void:
	if _speed_lines.texture != null:
		_speed_lines.visible = true
		_speed_timer = duration


func show_speech(speaker: String, line: String) -> void:
	_speech_name.text = speaker
	_speech_text.text = line
	_speech_panel.visible = true
	_speech_timer = 4.0


func show_ko() -> void:
	_ko_overlay.visible = true


func _on_clock(time_txt: String, period_name: String, is_brawl: bool) -> void:
	_clock_lbl.text = time_txt
	_period_lbl.text = period_name
	_period_lbl.add_theme_color_override("font_color", Color(0.95, 0.22, 0.38) if is_brawl else Color(0.22, 0.48, 0.84))


func _on_score(score: int, combo: int, kos: int) -> void:
	_score_lbl.text = "SCORE %d  •  KO %d" % [score, kos]
	_combo_lbl.text = "%d HIT COMBO!" % combo if combo >= 2 else ""


func _process(delta: float) -> void:
	_hp_trail.value = lerpf(_hp_trail.value, _hp_bar.value, delta * 3.8)
	if _speech_timer > 0.0:
		_speech_timer -= delta
		if _speech_timer <= 0.0:
			_speech_panel.visible = false
	if _speed_timer > 0.0:
		_speed_timer -= delta
		if _speed_timer <= 0.0:
			_speed_lines.visible = false
