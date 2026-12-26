extends Control

var start_btn: Button
var butterfly_phase: float = 0.0
var cracking: bool = false
var crack_t: float = 0.0

func _ready() -> void:
	Engine.time_scale = 1.0
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Invisible full-screen button for quick Tap to Start on mobile
	start_btn = Button.new()
	start_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_btn.flat = true
	start_btn.focus_mode = Control.FOCUS_NONE
	start_btn.pressed.connect(_on_start_pressed)
	add_child(start_btn)

func _process(delta: float) -> void:
	butterfly_phase += delta * 2.4
	if cracking:
		crack_t += delta * 3.4
		if crack_t >= 1.0:
			get_tree().change_scene_to_file("res://scenes/Main.tscn")
	queue_redraw()

func _on_start_pressed() -> void:
	if not cracking:
		cracking = true
		crack_t = 0.0
		if OS.has_feature("android"):
			Input.vibrate_handheld(30)

func _draw() -> void:
	var w := size.x
	var h := size.y
	# Background Black
	draw_rect(Rect2(0, 0, w, h), GameData.COL_BLACK)
	# Slanted Cobalt right half
	var split_x_top := w * 0.56
	var split_x_bot := w * 0.44
	draw_colored_polygon(PackedVector2Array([
		Vector2(split_x_top, 0),
		Vector2(w, 0),
		Vector2(w, h),
		Vector2(split_x_bot, h)
	]), GameData.COL_COBALT)
	# Thin hard White divider stripe
	draw_colored_polygon(PackedVector2Array([
		Vector2(split_x_top - 10, 0),
		Vector2(split_x_top + 6, 0),
		Vector2(split_x_bot + 6, h),
		Vector2(split_x_bot - 10, h)
	]), GameData.COL_WHITE)

	# Huge deep navy background word ("LOOP")
	var font := ThemeDB.fallback_font
	draw_set_transform(Vector2(w * 0.48, h * 0.40), deg_to_rad(-8.0), Vector2.ONE)
	draw_string(font, Vector2.ZERO, "LOOP", HORIZONTAL_ALIGNMENT_LEFT, -1, 148, GameData.COL_NAVY)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Flat silhouette placeholder for Yuna art on the right
	var yx := w * 0.72
	var yy := h * 0.24
	draw_colored_polygon(PackedVector2Array([
		Vector2(yx - 22, yy + 30),
		Vector2(yx + 28, yy + 10),
		Vector2(yx + 64, yy + 120),
		Vector2(yx + 120, h),
		Vector2(yx - 115, h),
		Vector2(yx - 65, yy + 185)
	]), GameData.COL_BLACK)
	# Diamond head/halo highlight
	draw_colored_polygon(PackedVector2Array([
		Vector2(yx, yy - 12),
		Vector2(yx + 34, yy + 48),
		Vector2(yx, yy + 82),
		Vector2(yx - 34, yy + 48)
	]), GameData.COL_WHITE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(yx, yy - 2),
		Vector2(yx + 24, yy + 48),
		Vector2(yx, yy + 72),
		Vector2(yx - 24, yy + 48)
	]), GameData.COL_BLACK)

	# Geometric Butterfly emblem above Yuna
	var bf_pos := Vector2(w * 0.72, h * 0.16 + sin(butterfly_phase) * 7.0)
	var flap := 0.72 + abs(sin(butterfly_phase * 2.2)) * 0.35
	draw_colored_polygon(PackedVector2Array([
		bf_pos,
		bf_pos + Vector2(-42 * flap, -26),
		bf_pos + Vector2(-28 * flap, 10)
	]), GameData.COL_WHITE)
	draw_colored_polygon(PackedVector2Array([
		bf_pos,
		bf_pos + Vector2(42 * flap, -26),
		bf_pos + Vector2(28 * flap, 10)
	]), GameData.COL_WHITE)

	# Main Title slanted slabs (left side)
	draw_set_transform(Vector2(62, 165), deg_to_rad(-8.0), Vector2.ONE)
	draw_rect(Rect2(-12, -80, 490, 96), GameData.COL_WHITE)
	draw_string(font, Vector2(8, -10), "BUTTERFLY", HORIZONTAL_ALIGNMENT_LEFT, -1, 78, GameData.COL_BLACK)
	draw_rect(Rect2(-4, 24, 515, 84), GameData.COL_COBALT)
	draw_string(font, Vector2(12, 88), "PROTOTYPE", HORIZONTAL_ALIGNMENT_LEFT, -1, 66, GameData.COL_WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Currency / Best score tag
	draw_rect(Rect2(w - 290, 32, 254, 42), GameData.COL_WHITE)
	draw_string(font, Vector2(w - 274, 60), "BEST %d  |  SHARDS %d" % [GameData.best_score, GameData.currency], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GameData.COL_BLACK)

	# Build info tag
	draw_string(font, Vector2(56, h - 140), "STAGE 1 BUILD  //  YUNA YUMEGAWA", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GameData.COL_COBALT)
	draw_string(font, Vector2(56, h - 110), "GODOT 4  •  ANDROID LANDSCAPE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GameData.COL_WHITE)

	# TAP TO START slab
	var blink := 0.55 + 0.45 * abs(sin(butterfly_phase * 1.4))
	var slab_col := GameData.COL_WHITE if blink > 0.72 else GameData.COL_COBALT
	var txt_col := GameData.COL_BLACK if blink > 0.72 else GameData.COL_WHITE
	draw_set_transform(Vector2(62, h - 62), deg_to_rad(-6.0), Vector2.ONE)
	draw_rect(Rect2(-8, -36, 300, 50), slab_col)
	draw_string(font, Vector2(20, -2), "TAP TO START  ▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, txt_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Transition crack wipe
	if cracking:
		var cw := w * crack_t
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0),
			Vector2(cw + 120, 0),
			Vector2(cw - 80, h),
			Vector2(0, h)
		]), GameData.COL_WHITE)
		draw_line(Vector2(cw + 120, 0), Vector2(cw - 80, h), GameData.COL_COBALT, 8.0)
