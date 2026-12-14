class_name BossIntroOverlay3D
extends ColorRect
## Full-screen 16:9 Aspect-Safe Boss Intro .ogv Cutscene Player (Godot 4.8 Parity):
## - Returns bool from play_intro() (never hangs on missing stream!)
## - 0.45s skip lock (consumes leaked input!), Keyboard/Mouse/Touch/Gamepad skip,
##   app-pause & portrait-pause safety, 4.8 resize_font_to_fit w/ min/max bounds!

signal finished

var _video_player: VideoStreamPlayer
var _skip_label: Label
var _boss_title_label: Label
var _skip_lock_left: float = 0.0
var _active: bool = false
var _app_paused: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UITheme3D.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.0, 0.0, 0.0, 1.0)
	visible = false

	# Letterbox cleanly at 16:9 on ultrawide / tall mobile displays!
	var aspect := AspectRatioContainer.new()
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aspect.ratio = 16.0 / 9.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	add_child(aspect)

	_video_player = VideoStreamPlayer.new()
	_video_player.expand = true
	_video_player.bus = &"SFX"
	_video_player.finished.connect(_finish_intro)
	aspect.add_child(_video_player)

	_boss_title_label = Label.new()
	_boss_title_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_title_label.offset_top = 28
	_boss_title_label.offset_bottom = 80
	_boss_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_title_label.add_theme_font_size_override("font_size", 30)
	_boss_title_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.18))
	_boss_title_label.resize_font_to_fit = true
	_boss_title_label.minimum_font_size = 16
	_boss_title_label.maximum_font_size = 32
	add_child(_boss_title_label)

	_skip_label = Label.new()
	_skip_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_label.offset_left = -440
	_skip_label.offset_top = -54
	_skip_label.offset_right = -28
	_skip_label.offset_bottom = -18
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_label.add_theme_font_size_override("font_size", 16)
	_skip_label.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0, 0.88))
	_skip_label.resize_font_to_fit = true
	_skip_label.minimum_font_size = 11
	_skip_label.maximum_font_size = 16
	add_child(_skip_label)

	Locale.language_changed.connect(_on_locale_changed)


func _exit_tree() -> void:
	if Locale != null and Locale.language_changed.is_connected(_on_locale_changed):
		Locale.language_changed.disconnect(_on_locale_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_app_paused = true
		if _active and _video_player != null:
			_video_player.paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_app_paused = false
		if _active and _video_player != null:
			_video_player.paused = TouchControls.is_orientation_blocked()


func _on_locale_changed(_lang: String) -> void:
	if _skip_label != null:
		_skip_label.text = Locale.t("skip_intro_touch") if TouchControls.is_touch_active() else Locale.t("skip_intro")


func play_intro(video_path: String, boss_title: String) -> bool:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(video_path):
		return false
	var stream := ResourceLoader.load(video_path) as VideoStream
	if stream == null:
		return false

	_boss_title_label.text = boss_title
	_skip_label.text = Locale.t("skip_intro_touch") if TouchControls.is_touch_active() else Locale.t("skip_intro")
	_skip_lock_left = 0.45
	_active = true
	visible = true
	_video_player.stream = stream
	_video_player.paused = _app_paused or TouchControls.is_orientation_blocked()
	_video_player.play()
	return true


func _process(delta: float) -> void:
	if not _active:
		return
	var blocked := _app_paused or TouchControls.is_orientation_blocked()
	if _video_player.paused != blocked:
		_video_player.paused = blocked
	if blocked:
		return
	_skip_lock_left = maxf(0.0, _skip_lock_left - delta)


func _input(event: InputEvent) -> void:
	if not _active or TouchControls.is_orientation_blocked():
		return
	var is_skip := false
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if kc == KEY_SPACE or kc == KEY_ESCAPE or kc == KEY_ENTER:
			is_skip = true
	elif event is InputEventJoypadButton and event.pressed:
		var jb: int = (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_A or jb == JOY_BUTTON_B or jb == JOY_BUTTON_START:
			is_skip = true
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		is_skip = true
	elif event is InputEventScreenTouch and event.pressed:
		is_skip = true

	if is_skip:
		get_viewport().set_input_as_handled()
		if _skip_lock_left <= 0.0:
			_finish_intro()


func _finish_intro() -> void:
	if not _active:
		return
	_active = false
	_video_player.stop()
	_video_player.stream = null
	visible = false
	finished.emit()
