class_name PauseMenu3D
extends ColorRect
## Borderless AAA Tactical Pause Menu (Esc / Gamepad Start / Mobile II):
## - Resume, Music ON/OFF, SFX ON/OFF (full 2D 4.8 parity!), Graphics Preset, Language (EN/TR),
##   Hangar Sandbox toggle, and Exit Game.
## - Godot 4.8 Theme Sounds (&"UI" bus) + Control.offset_transform_scale button juice!

signal resume_requested
signal music_toggle_requested
signal sfx_toggle_requested
signal sandbox_toggle_requested
signal exit_requested

var _title_lbl: Label
var _resume_btn: Button
var _music_btn: Button
var _sfx_btn: Button
var _quality_btn: Button
var _lang_btn: Button
var _sandbox_btn: Button
var _exit_btn: Button

var _is_music_muted: bool = false
var _is_sfx_muted: bool = false
var _is_sandbox_on: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UITheme3D.get_theme()
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	color = Color(0.01, 0.015, 0.03, 0.78)
	visible = false

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# Sleek frameless translucent glass column with subtle left tactical stripe (NO clunky neon box!)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.035, 0.058, 0.88)
	sb.border_color = Color(0.28, 0.88, 1.0, 0.65)
	sb.border_width_left = 3
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 0
	sb.content_margin_left = 32
	sb.content_margin_right = 32
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 11)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_lbl.add_theme_font_size_override("font_size", 28)
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(_title_lbl)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 2)
	rule.color = Color(0.24, 0.86, 1.0, 0.55)
	vbox.add_child(rule)

	_resume_btn = _make_btn()
	_resume_btn.pressed.connect(func(): resume_requested.emit())
	vbox.add_child(_resume_btn)

	_music_btn = _make_btn()
	_music_btn.pressed.connect(func(): music_toggle_requested.emit())
	vbox.add_child(_music_btn)

	_sfx_btn = _make_btn()
	_sfx_btn.pressed.connect(func(): sfx_toggle_requested.emit())
	vbox.add_child(_sfx_btn)

	_quality_btn = _make_btn()
	_quality_btn.pressed.connect(func(): GraphicsSettings.cycle_preset())
	vbox.add_child(_quality_btn)

	_lang_btn = _make_btn()
	_lang_btn.pressed.connect(func(): Locale.toggle_language())
	vbox.add_child(_lang_btn)

	_sandbox_btn = _make_btn()
	_sandbox_btn.pressed.connect(func(): sandbox_toggle_requested.emit())
	vbox.add_child(_sandbox_btn)

	_exit_btn = _make_btn()
	_exit_btn.pressed.connect(func(): exit_requested.emit())
	_exit_btn.visible = not OS.has_feature("web")
	vbox.add_child(_exit_btn)

	Locale.language_changed.connect(_on_refresh_text)
	GraphicsSettings.quality_changed.connect(_on_refresh_text)
	refresh_labels()


func _exit_tree() -> void:
	if Locale != null and Locale.language_changed.is_connected(_on_refresh_text):
		Locale.language_changed.disconnect(_on_refresh_text)
	if GraphicsSettings != null and GraphicsSettings.quality_changed.is_connected(_on_refresh_text):
		GraphicsSettings.quality_changed.disconnect(_on_refresh_text)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or TouchControls.is_orientation_blocked():
		return
	var want_resume := false
	if event.is_action_pressed(&"ui_cancel"):
		want_resume = true
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		want_resume = true
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START:
		want_resume = true
	if want_resume:
		get_viewport().set_input_as_handled()
		resume_requested.emit()


func _make_btn() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(320, 46)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 16)
	UITheme3D.make_juicy_button(b)
	return b


func _on_refresh_text(_ignored: Variant = null) -> void:
	refresh_labels()


func sync_states(music_muted: bool, sandbox_on: bool, sfx_muted: bool = false) -> void:
	_is_music_muted = music_muted
	_is_sandbox_on = sandbox_on
	_is_sfx_muted = sfx_muted
	refresh_labels()


func refresh_labels() -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = Locale.t("paused")
	_resume_btn.text = Locale.t("resume")
	_music_btn.text = Locale.t("music_off") if _is_music_muted else Locale.t("music_on")
	if _sfx_btn != null:
		_sfx_btn.text = Locale.t("sfx_off") if _is_sfx_muted else Locale.t("sfx_on")
	_quality_btn.text = Locale.t(GraphicsSettings.get_preset_locale_key())
	_lang_btn.text = Locale.t("lang_button")
	_sandbox_btn.text = Locale.t("sandbox_on") if _is_sandbox_on else Locale.t("sandbox_off")
	_exit_btn.text = Locale.t("exit_game")


func open_menu(music_muted: bool, sandbox_on: bool, sfx_muted: bool = false) -> void:
	sync_states(music_muted, sandbox_on, sfx_muted)
	visible = true
	_resume_btn.grab_focus()
