extends CanvasLayer
## Global mobile touch controls & portrait-orientation guard (Autoload: TouchControls).
## - Full 6-DoF Space controls (Dual virtual sticks + UP + DOWN + BOOST + FIRE + II Pause)
## - Full 3D Boarding controls (Dual sticks + SLASH + JUMP + DODGE + II Pause)
## - Draws translucent dual-stick rings/thumbs, hides automatically when paused/modal,
##   releases all latches on portrait lock or focus loss, and translates cleanly via Locale!

signal pause_requested
signal touch_state_changed(enabled: bool)
signal orientation_block_changed(blocked: bool)

enum Mode { HIDDEN, SPACE, BOARDING }

var current_mode: int = Mode.HIDDEN
var move_vector: Vector2 = Vector2.ZERO
var aim_vector: Vector2 = Vector2.ZERO
var vertical_axis: float = 0.0
var is_firing_touch: bool = false

var _touch_enabled: bool = false
var _manual_override: bool = false
var _space_dash_latch: bool = false
var _boarding_jump_latch: bool = false
var _boarding_dodge_latch: bool = false
var _boarding_slash_latch: bool = false
var _was_paused_before_portrait: bool = false
var _portrait_locked: bool = false
var _up_held: bool = false
var _down_held: bool = false

var _move_finger: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _aim_finger: int = -1
var _aim_origin: Vector2 = Vector2.ZERO

var _root_ctl: Control
var _stick_canvas: Control
var _portrait_overlay: ColorRect
var _rotate_title_lbl: Label
var _rotate_body_lbl: Label
var _btn_box: HBoxContainer
var _pause_btn: Button
var _btn_dodge: Button
var _btn_down: Button
var _btn_jump: Button
var _btn_action: Button
var _has_mobile_pointer: bool = false
var _last_visible_state: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_has_mobile_pointer = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	_touch_enabled = _has_mobile_pointer
	_build_ui()
	Locale.language_changed.connect(_on_locale_changed)
	_refresh_visibility()


func _exit_tree() -> void:
	if Locale != null and Locale.language_changed.is_connected(_on_locale_changed):
		Locale.language_changed.disconnect(_on_locale_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release_all_inputs()


var _last_vp_size: Vector2 = Vector2.ZERO


func _apply_safe_area_insets() -> void:
	if _pause_btn == null or _btn_box == null:
		return
	var m := UITheme3D.get_safe_margins(get_viewport())
	var r_pad := float(m["right"])
	var t_pad := float(m["top"])
	var b_pad := float(m["bottom"])
	_pause_btn.offset_left = -76.0 - r_pad
	_pause_btn.offset_top = 18.0 + t_pad
	_pause_btn.offset_right = -20.0 - r_pad
	_pause_btn.offset_bottom = 66.0 + t_pad
	_btn_box.offset_left = -450.0 - r_pad
	_btn_box.offset_top = -108.0 - b_pad
	_btn_box.offset_right = -22.0 - r_pad
	_btn_box.offset_bottom = -22.0 - b_pad


func _build_ui() -> void:
	_root_ctl = Control.new()
	_root_ctl.anchor_left = 0.0
	_root_ctl.anchor_top = 0.0
	_root_ctl.anchor_right = 1.0
	_root_ctl.anchor_bottom = 1.0
	_root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_ctl)

	_stick_canvas = Control.new()
	_stick_canvas.anchor_left = 0.0
	_stick_canvas.anchor_top = 0.0
	_stick_canvas.anchor_right = 1.0
	_stick_canvas.anchor_bottom = 1.0
	_stick_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_canvas.draw.connect(_draw_sticks)
	_root_ctl.add_child(_stick_canvas)

	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.custom_minimum_size = Vector2(56, 48)
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.offset_left = -76
	_pause_btn.offset_top = 18
	_pause_btn.offset_right = -20
	_pause_btn.offset_bottom = 66
	_pause_btn.pressed.connect(func(): pause_requested.emit())
	_root_ctl.add_child(_pause_btn)

	_btn_box = HBoxContainer.new()
	_btn_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_box.offset_left = -450
	_btn_box.offset_top = -108
	_btn_box.offset_right = -22
	_btn_box.offset_bottom = -22
	_btn_box.alignment = BoxContainer.ALIGNMENT_END
	_btn_box.add_theme_constant_override("separation", 10)
	_root_ctl.add_child(_btn_box)

	_btn_dodge = Button.new()
	_btn_dodge.name = "BtnDodge"
	_btn_dodge.custom_minimum_size = Vector2(84, 72)
	_btn_dodge.button_down.connect(func():
		if current_mode == Mode.SPACE: _space_dash_latch = true
		else: _boarding_dodge_latch = true
	)
	_btn_box.add_child(_btn_dodge)

	_btn_down = Button.new()
	_btn_down.name = "BtnDown"
	_btn_down.text = Locale.t("touch_down")
	_btn_down.custom_minimum_size = Vector2(72, 72)
	_btn_down.button_down.connect(func():
		_down_held = true
		_update_vertical_axis()
	)
	_btn_down.button_up.connect(func():
		_down_held = false
		_update_vertical_axis()
	)
	_btn_box.add_child(_btn_down)

	_btn_jump = Button.new()
	_btn_jump.name = "BtnJump"
	_btn_jump.custom_minimum_size = Vector2(80, 72)
	_btn_jump.button_down.connect(func():
		if current_mode == Mode.SPACE:
			_up_held = true
			_update_vertical_axis()
		else:
			_boarding_jump_latch = true
	)
	_btn_jump.button_up.connect(func():
		if current_mode == Mode.SPACE:
			_up_held = false
			_update_vertical_axis()
	)
	_btn_box.add_child(_btn_jump)

	_btn_action = Button.new()
	_btn_action.name = "BtnAction"
	_btn_action.custom_minimum_size = Vector2(98, 72)
	_btn_action.button_down.connect(func():
		if current_mode == Mode.SPACE: is_firing_touch = true
		else: _boarding_slash_latch = true
	)
	_btn_action.button_up.connect(func(): is_firing_touch = false)
	_btn_box.add_child(_btn_action)

	_portrait_overlay = ColorRect.new()
	_portrait_overlay.anchor_left = 0.0
	_portrait_overlay.anchor_top = 0.0
	_portrait_overlay.anchor_right = 1.0
	_portrait_overlay.anchor_bottom = 1.0
	_portrait_overlay.color = Color(0.01, 0.02, 0.05, 0.94)
	_portrait_overlay.visible = false
	var pv := VBoxContainer.new()
	pv.set_anchors_preset(Control.PRESET_CENTER)
	pv.offset_left = -220
	pv.offset_top = -50
	pv.offset_right = 220
	pv.offset_bottom = 50
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	_portrait_overlay.add_child(pv)

	_rotate_title_lbl = Label.new()
	_rotate_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_title_lbl.add_theme_font_size_override("font_size", 28)
	_rotate_title_lbl.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	pv.add_child(_rotate_title_lbl)

	_rotate_body_lbl = Label.new()
	_rotate_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_body_lbl.add_theme_font_size_override("font_size", 16)
	pv.add_child(_rotate_body_lbl)
	add_child(_portrait_overlay)


func _update_vertical_axis() -> void:
	vertical_axis = (1.0 if _up_held else 0.0) - (1.0 if _down_held else 0.0)


func _release_all_inputs() -> void:
	move_vector = Vector2.ZERO
	aim_vector = Vector2.ZERO
	vertical_axis = 0.0
	_up_held = false
	_down_held = false
	is_firing_touch = false
	_space_dash_latch = false
	_boarding_jump_latch = false
	_boarding_dodge_latch = false
	_boarding_slash_latch = false
	_move_finger = -1
	_aim_finger = -1


func is_touch_active() -> bool:
	return _touch_enabled


func is_orientation_blocked() -> bool:
	return _portrait_locked


func toggle_desktop_touch() -> void:
	_manual_override = true
	_touch_enabled = not _touch_enabled
	if not _touch_enabled:
		_release_all_inputs()
		_clear_portrait_lock()
	touch_state_changed.emit(_touch_enabled)
	_refresh_visibility()


func set_mode(mode: int) -> void:
	current_mode = mode
	_release_all_inputs()
	_refresh_visibility()


func consume_space_dash() -> bool:
	var v := _space_dash_latch
	_space_dash_latch = false
	return v


func consume_boarding_jump() -> bool:
	var v := _boarding_jump_latch
	_boarding_jump_latch = false
	return v


func consume_boarding_dodge() -> bool:
	var v := _boarding_dodge_latch
	_boarding_dodge_latch = false
	return v


func consume_boarding_slash() -> bool:
	var v := _boarding_slash_latch
	_boarding_slash_latch = false
	return v


func _on_locale_changed(_lang: String) -> void:
	_refresh_visibility()


func _refresh_visibility() -> void:
	if _root_ctl == null:
		return
	var is_paused := get_tree() != null and get_tree().paused
	var vis := _touch_enabled and current_mode != Mode.HIDDEN and not is_paused and not _portrait_locked
	if _last_visible_state and not vis:
		_release_all_inputs()
	_last_visible_state = vis
	_root_ctl.visible = vis
	if _rotate_title_lbl != null:
		_rotate_title_lbl.text = Locale.t("rotate_title")
		_rotate_body_lbl.text = Locale.t("rotate_body")
	if _btn_dodge != null and _btn_down != null and _btn_jump != null and _btn_action != null:
		_btn_down.visible = (current_mode == Mode.SPACE)
		_btn_down.text = Locale.t("touch_down")
		if current_mode == Mode.SPACE:
			_btn_dodge.text = Locale.t("touch_dash")
			_btn_jump.text = Locale.t("touch_up")
			_btn_action.text = Locale.t("touch_fire")
		else:
			_btn_dodge.text = Locale.t("touch_dodge")
			_btn_jump.text = Locale.t("touch_jump")
			_btn_action.text = Locale.t("touch_slash")


func _draw_sticks() -> void:
	if not _root_ctl.visible:
		return
	var ring_c := Color(0.24, 0.90, 1.0, 0.38)
	var thumb_c := Color(0.32, 0.96, 1.0, 0.72)
	if _move_finger != -1:
		_stick_canvas.draw_arc(_move_origin, 64.0, 0.0, TAU, 28, ring_c, 2.5, true)
		_stick_canvas.draw_circle(_move_origin + move_vector * 48.0, 24.0, thumb_c)
	if _aim_finger != -1:
		_stick_canvas.draw_arc(_aim_origin, 64.0, 0.0, TAU, 28, Color(1.0, 0.72, 0.24, 0.38), 2.5, true)
		_stick_canvas.draw_circle(_aim_origin + aim_vector * 48.0, 24.0, Color(1.0, 0.78, 0.28, 0.72))


func _input(event: InputEvent) -> void:
	if _portrait_locked:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.keycode == KEY_F9:
			toggle_desktop_touch()
		elif not _manual_override and not _has_mobile_pointer and _touch_enabled:
			_touch_enabled = false
			_release_all_inputs()
			_clear_portrait_lock()
			touch_state_changed.emit(false)
			_refresh_visibility()
	elif event is InputEventScreenTouch:
		if not _touch_enabled:
			_touch_enabled = true
			touch_state_changed.emit(true)
			_refresh_visibility()
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)


func _handle_touch(ev: InputEventScreenTouch) -> void:
	if current_mode == Mode.HIDDEN or _portrait_locked or (get_tree() != null and get_tree().paused):
		if not ev.pressed:
			_release_all_inputs()
		return
	var vp := get_viewport().get_visible_rect().size
	var half_x := vp.x * 0.45
	if ev.pressed:
		if _pause_btn != null and _pause_btn.get_global_rect().grow(14.0).has_point(ev.position):
			return
		if _btn_box != null and _btn_box.get_global_rect().grow(14.0).has_point(ev.position):
			return
		if ev.position.x < half_x and _move_finger == -1:
			_move_finger = ev.index
			_move_origin = ev.position
		elif ev.position.x >= half_x and _aim_finger == -1:
			_aim_finger = ev.index
			_aim_origin = ev.position
	else:
		if ev.index == _move_finger:
			_move_finger = -1
			move_vector = Vector2.ZERO
		elif ev.index == _aim_finger:
			_aim_finger = -1
			aim_vector = Vector2.ZERO
	if _stick_canvas != null:
		_stick_canvas.queue_redraw()


func _handle_drag(ev: InputEventScreenDrag) -> void:
	if current_mode == Mode.HIDDEN or _portrait_locked or (get_tree() != null and get_tree().paused):
		return
	if ev.index == _move_finger:
		move_vector = ((ev.position - _move_origin) / 76.0).limit_length(1.0)
	elif ev.index == _aim_finger:
		aim_vector = ((ev.position - _aim_origin) / 86.0).limit_length(1.0)
	if _stick_canvas != null:
		_stick_canvas.queue_redraw()


func _clear_portrait_lock() -> void:
	if not _portrait_locked:
		return
	_portrait_locked = false
	_portrait_overlay.visible = false
	if not _was_paused_before_portrait and get_tree() != null:
		get_tree().paused = false
	orientation_block_changed.emit(false)


func _process(_delta: float) -> void:
	var is_paused := get_tree() != null and get_tree().paused
	var want_vis := _touch_enabled and current_mode != Mode.HIDDEN and not is_paused and not _portrait_locked
	if want_vis != _last_visible_state:
		_refresh_visibility()
	if not _touch_enabled:
		if _portrait_locked:
			_clear_portrait_lock()
		return
	var vp := get_viewport().get_visible_rect().size
	if vp != _last_vp_size:
		_last_vp_size = vp
		_apply_safe_area_insets()
		var is_port := vp.y > vp.x * 1.05
		if is_port and not _portrait_locked:
			_portrait_locked = true
			_release_all_inputs()
			_was_paused_before_portrait = get_tree().paused
			get_tree().paused = true
			_portrait_overlay.visible = true
			orientation_block_changed.emit(true)
		elif not is_port and _portrait_locked:
			_clear_portrait_lock()
