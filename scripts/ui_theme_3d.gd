class_name UITheme3D
extends RefCounted
## Unified Godot 4.8 Borderless AAA Tactical UI Theme, Theme Sounds (&"UI" bus),
## Control.offset_transform_scale button juice, Safe-Area Margin helper, and frame-safe hit-stop.

static var _cached_theme: Theme = null
static var _hover_wav: AudioStream = null
static var _click_wav: AudioStream = null
static var _hit_stop_active: bool = false


static func clear_cache() -> void:
	_cached_theme = null
	_hover_wav = null
	_click_wav = null
	_hit_stop_active = false
	Engine.time_scale = 1.0


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t := Theme.new()

	# Crisp drop-shadow defaults on all labels so borderless typography pops cleanly over any 3D VFX!
	t.set_color(&"font_color", &"Label", Color(0.92, 0.96, 1.0, 0.96))
	t.set_color(&"font_shadow_color", &"Label", Color(0.0, 0.0, 0.0, 0.88))
	t.set_constant(&"shadow_offset_x", &"Label", 1)
	t.set_constant(&"shadow_offset_y", &"Label", 2)
	t.set_constant(&"shadow_outline_size", &"Label", 4)

	# Sleek frameless tactical button StyleBoxes (clean left accent bar, ZERO clunky neon boxes!)
	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.04, 0.06, 0.10, 0.62)
	btn_norm.border_color = Color(0.28, 0.86, 1.0, 0.48)
	btn_norm.border_width_left = 3
	btn_norm.border_width_top = 0
	btn_norm.border_width_right = 0
	btn_norm.border_width_bottom = 1
	btn_norm.corner_radius_top_right = 4
	btn_norm.corner_radius_bottom_right = 4
	btn_norm.content_margin_left = 18
	btn_norm.content_margin_right = 18
	btn_norm.content_margin_top = 10
	btn_norm.content_margin_bottom = 10
	t.set_stylebox(&"normal", &"Button", btn_norm)

	var btn_hov := btn_norm.duplicate() as StyleBoxFlat
	btn_hov.bg_color = Color(0.10, 0.22, 0.34, 0.82)
	btn_hov.border_color = Color(0.32, 0.96, 1.0, 0.96)
	btn_hov.border_width_left = 4
	btn_hov.border_width_bottom = 2
	t.set_stylebox(&"hover", &"Button", btn_hov)
	t.set_stylebox(&"focus", &"Button", btn_hov)

	var btn_prs := btn_hov.duplicate() as StyleBoxFlat
	btn_prs.bg_color = Color(0.18, 0.42, 0.58, 0.92)
	t.set_stylebox(&"pressed", &"Button", btn_prs)

	t.set_color(&"font_color", &"Button", Color(0.92, 0.96, 1.0))
	t.set_color(&"font_hover_color", &"Button", Color(1.0, 1.0, 1.0))
	t.set_color(&"font_focus_color", &"Button", Color(1.0, 1.0, 1.0))
	t.set_color(&"font_pressed_color", &"Button", Color(0.75, 0.98, 1.0))

	# Sleek slim chamfered progress bar background
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.02, 0.03, 0.06, 0.72)
	pb_bg.border_color = Color(1.0, 1.0, 1.0, 0.16)
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(2)
	t.set_stylebox(&"background", &"ProgressBar", pb_bg)

	# Godot 4.8 Native Theme Sounds (automatically play on &"UI" bus configured in project.godot!)
	if _hover_wav == null and ResourceLoader.exists("res://assets/sfx/ui_hover.wav"):
		_hover_wav = ResourceLoader.load("res://assets/sfx/ui_hover.wav") as AudioStream
	if _click_wav == null and ResourceLoader.exists("res://assets/sfx/ui_click.wav"):
		_click_wav = ResourceLoader.load("res://assets/sfx/ui_click.wav") as AudioStream
	if _hover_wav != null:
		t.set_sound(&"hover_sound", &"Button", _hover_wav)
		t.set_sound(&"focus_sound", &"Button", _hover_wav)
	if _click_wav != null:
		t.set_sound(&"pressed_sound", &"Button", _click_wav)

	_cached_theme = t
	return _cached_theme


static func make_hud_pill_style(accent: Color = Color(0.24, 0.88, 1.0), border_left: int = 3, border_right: int = 0) -> StyleBoxFlat:
	## Sleek dark-glass tactical backing pill guaranteeing 100% legibility over bright 3D lighting & blooms!
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.055, 0.74)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.78)
	sb.border_width_left = border_left
	sb.border_width_right = border_right
	sb.border_width_top = 0
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func make_juicy_button(btn: BaseButton) -> void:
	## Godot 4.8 container-safe offset_transform_scale hover/focus/press bounce (kills overlapping tweens!).
	if btn == null:
		return
	btn.offset_transform_enabled = true
	btn.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	var anim_to := func(sc: Vector2, dur: float) -> void:
		if not is_instance_valid(btn) or not btn.is_inside_tree():
			return
		if btn.has_meta(&"_juice_tw"):
			var wr = btn.get_meta(&"_juice_tw")
			if wr is WeakRef:
				var prev = (wr as WeakRef).get_ref()
				if prev is Tween and (prev as Tween).is_valid():
					(prev as Tween).kill()
		var tw := btn.create_tween()
		btn.set_meta(&"_juice_tw", weakref(tw))
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_ignore_time_scale(true)
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "offset_transform_scale", sc, dur)
	btn.mouse_entered.connect(func(): anim_to.call(Vector2(1.045, 1.045), 0.12))
	btn.mouse_exited.connect(func(): anim_to.call(Vector2(1.045, 1.045) if btn.has_focus() else Vector2.ONE, 0.12))
	btn.focus_entered.connect(func(): anim_to.call(Vector2(1.045, 1.045), 0.12))
	btn.focus_exited.connect(func(): anim_to.call(Vector2(1.045, 1.045) if btn.is_hovered() else Vector2.ONE, 0.12))
	btn.button_down.connect(func(): anim_to.call(Vector2(0.95, 0.95), 0.06))
	btn.button_up.connect(func(): anim_to.call(Vector2(1.045, 1.045) if (btn.is_hovered() or btn.has_focus()) else Vector2.ONE, 0.10))


static func get_safe_margins(vp: Viewport) -> Dictionary:
	## Returns mobile display safe-area margins scaled into viewport coordinates (zero on desktop!).
	var out := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if vp == null or DisplayServer.get_name() == "headless":
		return out
	if not (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")):
		return out
	var scr_sz := Vector2(DisplayServer.screen_get_size())
	if scr_sz.x <= 1.0 or scr_sz.y <= 1.0:
		return out
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return out
	var vp_sz := vp.get_visible_rect().size
	var sx := vp_sz.x / scr_sz.x
	var sy := vp_sz.y / scr_sz.y
	out["left"] = maxf(0.0, float(safe.position.x) * sx)
	out["top"] = maxf(0.0, float(safe.position.y) * sy)
	out["right"] = maxf(0.0, float(scr_sz.x - (safe.position.x + safe.size.x)) * sx)
	out["bottom"] = maxf(0.0, float(scr_sz.y - (safe.position.y + safe.size.y)) * sy)
	return out


static func trigger_hit_stop(tree: SceneTree, duration_sec: float = 0.055, time_scale_val: float = 0.06) -> void:
	## Godot 4.8 frame-safe hit-stop w/ re-entrancy guard & unconditional Engine.time_scale restore!
	if tree == null or DisplayServer.get_name() == "headless" or tree.paused or _hit_stop_active:
		return
	_hit_stop_active = true
	Engine.time_scale = time_scale_val
	await tree.create_timer(duration_sec, true, false, true).timeout
	Engine.time_scale = 1.0
	_hit_stop_active = false


static func trigger_rumble(weak: float, strong: float, duration_sec: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for dev in Input.get_connected_joypads():
		Input.start_joy_vibration(dev, weak, strong, duration_sec)
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(int(duration_sec * 1000.0), clampf(maxf(weak, strong), 0.1, 1.0))
