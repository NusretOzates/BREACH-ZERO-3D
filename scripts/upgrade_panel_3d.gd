class_name UpgradePanel3D
extends ColorRect
## Borderless AAA Tactical Post-Boss 3-Card Upgrade Modal:
## - Frameless glass module cards with top accent header bars & vector glyphs (ZERO clunky outline boxes!)
## - Godot 4.8 Theme Sounds (&"UI" bus), offset_transform_scale hover bounce, [1]/[2]/[3] & Gamepad support!

signal upgrade_chosen(upgrade_id: String)

const ALL_UPGRADES: Array[Dictionary] = [
	{"id": "piercing", "icon": ">>>", "title": "upg_piercing_title", "badge": "upg_piercing_badge", "desc": "upg_piercing_desc", "max": 99, "color": Color(0.18, 0.92, 1.0)},
	{"id": "ricochet", "icon": "<->", "title": "upg_ricochet_title", "badge": "upg_ricochet_badge", "desc": "upg_ricochet_desc", "max": 99, "color": Color(0.24, 0.72, 1.0)},
	{"id": "dash_nova", "icon": "(*)", "title": "upg_dash_nova_title", "badge": "upg_dash_nova_badge", "desc": "upg_dash_nova_desc", "max": 1, "color": Color(0.76, 0.42, 1.0)},
	{"id": "rocket_core", "icon": "^|^", "title": "upg_rocket_core_title", "badge": "upg_rocket_core_badge", "desc": "upg_rocket_core_desc", "max": 4, "color": Color(1.0, 0.46, 0.14)},
	{"id": "overclock", "icon": "+++", "title": "upg_overclock_title", "badge": "upg_overclock_badge", "desc": "upg_overclock_desc", "max": 3, "color": Color(1.0, 0.82, 0.18)},
	{"id": "nano_repair", "icon": "[+]", "title": "upg_nano_repair_title", "badge": "upg_nano_repair_badge", "desc": "upg_nano_repair_desc", "max": 1, "color": Color(0.18, 0.96, 0.48)},
]

var _title_lbl: Label
var _hint_lbl: Label
var _cards_row: HBoxContainer
var _current_ids: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UITheme3D.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.01, 0.015, 0.032, 0.82)
	visible = false

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 48.0
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 26)
	center.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 34)
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(_title_lbl)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 28)
	vbox.add_child(_cards_row)

	var hint_pill := PanelContainer.new()
	hint_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint_pill.add_theme_stylebox_override("panel", UITheme3D.make_hud_pill_style(Color(0.32, 0.86, 1.0), 0, 0))
	vbox.add_child(hint_pill)

	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 14)
	_hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 0.94))
	hint_pill.add_child(_hint_lbl)

	Locale.language_changed.connect(_on_lang_changed)


func _exit_tree() -> void:
	if Locale != null and Locale.language_changed.is_connected(_on_lang_changed):
		Locale.language_changed.disconnect(_on_lang_changed)


func _on_lang_changed(_lang: String) -> void:
	if visible:
		_refresh_cards()


func _input(event: InputEvent) -> void:
	if not visible or TouchControls.is_orientation_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		var pick_idx := -1
		if kc == KEY_1: pick_idx = 0
		elif kc == KEY_2: pick_idx = 1
		elif kc == KEY_3: pick_idx = 2
		if pick_idx >= 0 and pick_idx < _current_ids.size():
			get_viewport().set_input_as_handled()
			var chosen := _current_ids[pick_idx]
			visible = false
			upgrade_chosen.emit(chosen)


func open_for_player(player: Player3D) -> void:
	var pool: Array[Dictionary] = []
	for item in ALL_UPGRADES:
		var uid := String(item["id"])
		var max_s := int(item["max"])
		var cur_s := player.get_upgrade_stack(uid) if player != null else 0
		if cur_s < max_s:
			pool.append(item)

	if pool.is_empty():
		pool = ALL_UPGRADES.duplicate()
	pool.shuffle()
	_current_ids.clear()
	for i in range(mini(3, pool.size())):
		_current_ids.append(String(pool[i]["id"]))

	visible = true
	_refresh_cards()


func _refresh_cards() -> void:
	_title_lbl.text = Locale.t("upgrade_title")
	_hint_lbl.text = Locale.t("upgrade_hint")
	for child in _cards_row.get_children():
		child.queue_free()

	var first_btn: Button = null
	for i in range(_current_ids.size()):
		var meta := _find_meta(_current_ids[i])
		var card := _build_card(meta, i + 1)
		_cards_row.add_child(card)
		if first_btn == null:
			first_btn = card
	if first_btn != null:
		first_btn.grab_focus()


func _find_meta(uid: String) -> Dictionary:
	for item in ALL_UPGRADES:
		if String(item["id"]) == uid:
			return item
	return ALL_UPGRADES[0]


func _build_card(meta: Dictionary, slot_num: int) -> Button:
	var uid := String(meta["id"])
	var accent: Color = meta["color"]

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(310, 276)
	btn.focus_mode = Control.FOCUS_ALL

	# Sleek frameless obsidian card with top accent blade (ZERO boxy full-outline borders!)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.028, 0.042, 0.072, 0.90)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	sb.border_width_top = 4
	sb.border_width_left = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 1
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 20
	sb.content_margin_bottom = 18
	btn.add_theme_stylebox_override("normal", sb)

	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.06, 0.10, 0.17, 0.96)
	sb_h.border_color = accent
	sb_h.border_width_top = 4
	sb_h.border_width_bottom = 1
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("focus", sb_h)
	UITheme3D.make_juicy_button(btn)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 20
	box.offset_top = 18
	box.offset_right = -20
	box.offset_bottom = -16
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	btn.add_child(box)

	var icon_ctl := _UpgradeVectorIcon.new()
	icon_ctl.icon_id = uid
	icon_ctl.accent = accent
	icon_ctl.custom_minimum_size = Vector2(68, 60)
	icon_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon_ctl)

	var t_lbl := Label.new()
	t_lbl.text = Locale.t(String(meta["title"]))
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_size_override("font_size", 21)
	t_lbl.add_theme_color_override("font_color", Color(0.97, 0.99, 1.0))
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t_lbl)

	var badge_lbl := Label.new()
	badge_lbl.text = Locale.t(String(meta["badge"]))
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_font_size_override("font_size", 13)
	badge_lbl.add_theme_color_override("font_color", accent)
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(badge_lbl)

	var d_lbl := Label.new()
	d_lbl.text = Locale.t(String(meta["desc"]))
	d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_lbl.add_theme_font_size_override("font_size", 14)
	d_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(d_lbl)

	var key_lbl := Label.new()
	key_lbl.text = "[ %d ]" % slot_num
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.add_theme_font_size_override("font_size", 14)
	key_lbl.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.90))
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(key_lbl)

	btn.pressed.connect(func():
		visible = false
		upgrade_chosen.emit(uid)
	)
	return btn


class _UpgradeVectorIcon extends Control:
	var icon_id: String = "piercing"
	var accent: Color = Color.CYAN

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 25.0, Color(accent.r, accent.g, accent.b, 0.16))
		draw_arc(c, 25.0, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.72), 1.6, true)
		var hi := Color(1.0, 1.0, 1.0, 0.95)
		match icon_id:
			"piercing":
				for dx: float in [-11.0, 0.0, 11.0]:
					draw_polyline(PackedVector2Array([
						c + Vector2(dx - 5.0, -10.0),
						c + Vector2(dx + 4.0, 0.0),
						c + Vector2(dx - 5.0, 10.0),
					]), accent, 3.0, true)
			"ricochet":
				draw_polyline(PackedVector2Array([
					c + Vector2(-15.0, 9.0),
					c + Vector2(-2.0, -9.0),
					c + Vector2(14.0, 5.0),
				]), accent, 2.8, true)
				draw_circle(c + Vector2(-2.0, -9.0), 4.0, hi)
				draw_arc(c + Vector2(14.0, 5.0), 5.5, 0.0, TAU, 16, accent, 2.0, true)
			"dash_nova":
				for i in range(8):
					var a := TAU * float(i) / 8.0
					var r_out := 17.0 if (i % 2 == 0) else 11.0
					draw_line(c + Vector2(cos(a), sin(a)) * 4.0, c + Vector2(cos(a), sin(a)) * r_out, accent, 2.4, true)
				draw_circle(c, 5.0, hi)
			"rocket_core":
				var body := PackedVector2Array([
					c + Vector2(0.0, -16.0), c + Vector2(6.0, -4.0),
					c + Vector2(6.0, 10.0), c + Vector2(-6.0, 10.0), c + Vector2(-6.0, -4.0),
				])
				draw_colored_polygon(body, accent)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-6.0, 4.0), c + Vector2(-12.0, 12.0), c + Vector2(-6.0, 11.0)]), hi)
				draw_colored_polygon(PackedVector2Array([c + Vector2(6.0, 4.0), c + Vector2(12.0, 12.0), c + Vector2(6.0, 11.0)]), hi)
			"overclock":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(3.0, -16.0), c + Vector2(-8.0, 1.0), c + Vector2(0.0, 1.0),
					c + Vector2(-4.0, 16.0), c + Vector2(9.0, -2.0), c + Vector2(1.0, -2.0),
				]), accent)
			"nano_repair":
				draw_rect(Rect2(c + Vector2(-4.0, -13.0), Vector2(8.0, 26.0)), accent)
				draw_rect(Rect2(c + Vector2(-13.0, -4.0), Vector2(26.0, 8.0)), accent)
				draw_circle(c, 3.0, hi)
