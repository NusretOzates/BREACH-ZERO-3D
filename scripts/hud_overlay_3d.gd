class_name HudOverlay3D
extends Control
## Borderless AAA Starfighter Tactical Cockpit HUD Overlay:
## - Sleek Top-Left Circular 3D Orbital Radar Compass (live relative blips for enemies, bosses, & pickups!)
## - Center bore sight + dynamic mouse steering reticle with clean dark shadow contrast
## - High-contrast corner target brackets, distance readouts & off-screen directional chevrons!

var player_ref: Player3D = null
var cam_ref: Camera3D = null
var active_flight: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw_corner_brackets(sp: Vector2, r: float, col: Color, thickness: float) -> void:
	var arm := r * 0.48
	var shadow := Color(0.0, 0.0, 0.0, 0.72)
	var corners := [
		[Vector2(-r, -r), Vector2(-r + arm, -r), Vector2(-r, -r + arm)],
		[Vector2(r, -r), Vector2(r - arm, -r), Vector2(r, -r + arm)],
		[Vector2(r, r), Vector2(r - arm, r), Vector2(r, r - arm)],
		[Vector2(-r, r), Vector2(-r + arm, r), Vector2(-r, r - arm)],
	]
	for c in corners:
		var p0: Vector2 = sp + c[0]
		var p1: Vector2 = sp + c[1]
		var p2: Vector2 = sp + c[2]
		draw_line(p0, p1, shadow, thickness + 2.2, true)
		draw_line(p0, p2, shadow, thickness + 2.2, true)
		draw_line(p0, p1, col, thickness, true)
		draw_line(p0, p2, col, thickness, true)


func _draw_tactical_radar(origin: Vector2, radius: float) -> void:
	# Sleek borderless circular tactical radar inspired by AAA combat HUDs!
	draw_circle(origin, radius, Color(0.015, 0.025, 0.045, 0.56))
	draw_arc(origin, radius, 0.0, TAU, 48, Color(0.32, 0.88, 1.0, 0.52), 1.6, true)
	draw_arc(origin, radius * 0.55, 0.0, TAU, 36, Color(0.32, 0.88, 1.0, 0.18), 1.0, true)

	# Forward field-of-view radar cone
	var cone_pts := PackedVector2Array([
		origin,
		origin + Vector2(-radius * 0.52, -radius * 0.84),
		origin + Vector2( radius * 0.52, -radius * 0.84),
	])
	draw_colored_polygon(cone_pts, Color(0.24, 0.90, 1.0, 0.09))
	draw_line(origin, origin + Vector2(0, -radius), Color(0.24, 0.92, 1.0, 0.25), 1.0, true)

	# Compass cardinal ticks
	for i in range(4):
		var a := float(i) * PI * 0.5
		var d := Vector2(cos(a), sin(a))
		draw_line(origin + d * (radius - 6.0), origin + d * radius, Color(0.65, 0.92, 1.0, 0.65), 1.6, true)

	# Player chevron at center
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(0, -6.0),
		origin + Vector2(4.5, 4.5),
		origin + Vector2(0, 2.0),
		origin + Vector2(-4.5, 4.5),
	]), Color(0.32, 0.96, 1.0, 0.95))

	var inv_b := player_ref.global_basis.inverse()
	var max_range := 145.0

	# Pickup blips (emerald/gold)
	for pnode in get_tree().get_nodes_in_group(&"pickups"):
		if not is_instance_valid(pnode) or pnode.is_queued_for_deletion() or not (pnode is Pickup3D):
			continue
		var pk := pnode as Pickup3D
		var local := inv_b * (pk.global_position - player_ref.global_position)
		var v2 := Vector2(local.x, local.z) / max_range
		if v2.length() > 0.94:
			v2 = v2.normalized() * 0.94
		var pcol := Pickup3D.COLORS[clampi(pk.pickup_type, 0, 2)]
		draw_circle(origin + v2 * (radius - 5.0), 2.8, pcol)

	# Enemy & Boss blips
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		var n3 := node as Node3D
		var local := inv_b * (n3.global_position - player_ref.global_position)
		var v2 := Vector2(local.x, local.z) / max_range
		if v2.length() > 0.94:
			v2 = v2.normalized() * 0.94
		var pos := origin + v2 * (radius - 5.0)
		if n3.is_in_group(&"bosses"):
			draw_circle(pos, 5.2, Color(1.0, 0.48, 0.12, 0.98))
			draw_arc(pos, 7.2, 0.0, TAU, 16, Color(1.0, 0.72, 0.24, 0.85), 1.4, true)
		else:
			draw_circle(pos, 3.0, Color(1.0, 0.28, 0.22, 0.92))


func _draw() -> void:
	if not active_flight or player_ref == null or cam_ref == null or not is_instance_valid(player_ref) or not player_ref.visible:
		return
	var vp := get_viewport_rect().size
	var center := vp * 0.5
	var safe := UITheme3D.get_safe_margins(get_viewport())

	# 1. Top-Left Circular 3D Tactical Radar Compass!
	var radar_r := 54.0
	var radar_center := Vector2(26.0 + float(safe["left"]) + radar_r, 22.0 + float(safe["top"]) + radar_r)
	_draw_tactical_radar(radar_center, radar_r)

	# 2. Center bore reticle + dynamic mouse steering reticle
	if not player_ref.is_showcase_mode and not TouchControls.is_touch_active():
		var shadow_c := Color(0.0, 0.0, 0.0, 0.52)
		var bore_col := Color(0.32, 0.92, 1.0, 0.48)
		draw_arc(center, 18.0, 0.0, TAU, 28, shadow_c, 3.0, true)
		draw_arc(center, 18.0, 0.0, TAU, 28, bore_col, 1.4, true)
		draw_line(center + Vector2(-26, 0), center + Vector2(-12, 0), bore_col, 1.4)
		draw_line(center + Vector2(12, 0), center + Vector2(26, 0), bore_col, 1.4)

		if not player_ref.using_gamepad_aim:
			var mp := get_viewport().get_mouse_position()
			mp.x = clampf(mp.x, 36.0, vp.x - 36.0)
			mp.y = clampf(mp.y, 76.0, vp.y - 36.0)
			var ret_col := Color(0.22, 0.96, 1.0, 0.90)
			if mp.distance_to(center) > 20.0:
				var n := (mp - center).normalized()
				draw_line(center + n * 22.0, mp - n * 16.0, Color(0.22, 0.94, 1.0, 0.24), 1.4, true)
			draw_arc(mp, 12.0, 0.0, TAU, 24, shadow_c, 3.2, true)
			draw_arc(mp, 12.0, 0.0, TAU, 24, ret_col, 1.6, true)
			draw_circle(mp, 2.2, Color(0.92, 1.0, 1.0, 0.98))
			draw_line(mp + Vector2(-18, 0), mp + Vector2(-9, 0), ret_col, 1.6)
			draw_line(mp + Vector2(9, 0), mp + Vector2(18, 0), ret_col, 1.6)
			draw_line(mp + Vector2(0, -18), mp + Vector2(0, -9), ret_col, 1.6)
			draw_line(mp + Vector2(0, 9), mp + Vector2(0, 18), ret_col, 1.6)

	var font := ThemeDB.fallback_font

	# 3. 3D Pickup Pod Markers
	for pnode in get_tree().get_nodes_in_group(&"pickups"):
		if not is_instance_valid(pnode) or pnode.is_queued_for_deletion() or not (pnode is Pickup3D):
			continue
		var pk := pnode as Pickup3D
		if cam_ref.is_position_behind(pk.global_position):
			continue
		var sp := cam_ref.unproject_position(pk.global_position)
		if sp.x > 24.0 and sp.x < vp.x - 24.0 and sp.y > 24.0 and sp.y < vp.y - 24.0:
			var pcol := Pickup3D.COLORS[clampi(pk.pickup_type, 0, 2)]
			draw_arc(sp, 11.0, 0.0, TAU, 20, Color(0, 0, 0, 0.65), 3.4, true)
			draw_arc(sp, 11.0, 0.0, TAU, 20, pcol, 1.8, true)

	# 4. High-Contrast Enemy & Boss Corner Brackets + Off-screen Arrows
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is Node3D):
			continue
		var n3 := node as Node3D
		var is_boss := n3.is_in_group(&"bosses")
		var col := Color(1.0, 0.56, 0.14, 0.95) if is_boss else Color(1.0, 0.30, 0.24, 0.90)
		var dist := player_ref.global_position.distance_to(n3.global_position)
		var behind := cam_ref.is_position_behind(n3.global_position)
		var sp := cam_ref.unproject_position(n3.global_position)

		if not behind and sp.x > 28.0 and sp.x < vp.x - 28.0 and sp.y > 28.0 and sp.y < vp.y - 28.0:
			var is_locked := (player_ref.locked_target == n3)
			var r := 32.0 if is_boss else 16.0
			_draw_corner_brackets(sp, r, Color(0.24, 0.96, 1.0, 0.96) if is_locked else col, 2.4 if (is_boss or is_locked) else 1.7)
			if is_locked:
				var dr := r + 7.0
				var diamond := PackedVector2Array([
					sp + Vector2(0, -dr), sp + Vector2(dr, 0),
					sp + Vector2(0, dr), sp + Vector2(-dr, 0), sp + Vector2(0, -dr)
				])
				draw_polyline(diamond, Color(0.28, 0.96, 1.0, 0.72), 1.5, true)
			if font != null:
				var d_txt := "%dm" % int(dist)
				var txt_pos := sp + Vector2(r + 6, 4)
				draw_string(font, txt_pos + Vector2(1, 1), d_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.85))
				draw_string(font, txt_pos, d_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.96, 0.98, 1.0, 0.95))
		else:
			var dir2 := (sp - center)
			if behind:
				dir2 = -dir2
			if dir2.length_squared() < 0.01:
				dir2 = Vector2.UP
			dir2 = dir2.normalized()
			var edge := center + dir2 * (minf(vp.x, vp.y) * 0.43)
			edge.x = clampf(edge.x, 44.0, vp.x - 44.0)
			edge.y = clampf(edge.y, 64.0, vp.y - 68.0)
			var perp := Vector2(-dir2.y, dir2.x)
			var sz := 13.0 if is_boss else 9.0
			var tri := PackedVector2Array([edge + dir2 * sz, edge - dir2 * sz * 0.7 + perp * sz * 0.7, edge - dir2 * sz * 0.7 - perp * sz * 0.7])
			draw_colored_polygon(tri, col)
