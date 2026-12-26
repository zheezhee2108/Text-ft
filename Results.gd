extends Control

var btn_retry: Rect2
var btn_title: Rect2

func _ready() -> void:
	Engine.time_scale = 1.0
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		if btn_retry.has_point(event.position):
			get_tree().change_scene_to_file("res://scenes/Main.tscn")
		elif btn_title.has_point(event.position):
			get_tree().change_scene_to_file("res://scenes/Title.tscn")

func _draw() -> void:
	var w := size.x
	var h := size.y
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, w, h), GameData.COL_COBALT if GameData.last_won else GameData.COL_BLACK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(w * 0.65, 0), Vector2(w * 0.45, h), Vector2(0, h)
	]), GameData.COL_BLACK if GameData.last_won else GameData.COL_NAVY)

	var title_txt := "TIMELINE BROKEN" if GameData.last_won else "LOOP AGAIN"
	draw_set_transform(Vector2(68, 130), deg_to_rad(-6.0), Vector2.ONE)
	draw_rect(Rect2(-12, -62, 620, 84), GameData.COL_WHITE)
	draw_string(font, Vector2(12, 0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, GameData.COL_BLACK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	draw_string(font, Vector2(72, 230), "SCORE:  %d  /  %d" % [GameData.last_score, GameData.TARGET_SCORE], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, GameData.COL_WHITE)
	draw_string(font, Vector2(72, 275), "TIME:   " + GameData.format_time(GameData.last_time_sec), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, GameData.COL_WHITE)
	draw_string(font, Vector2(72, 320), "KILLS:  %d" % GameData.last_kills, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, GameData.COL_WHITE)
	draw_string(font, Vector2(72, 365), "SHARDS EARNED:  +%d  (TOTAL: %d)" % [GameData.last_currency_earned, GameData.currency], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, GameData.COL_COBALT if not GameData.last_won else GameData.COL_WHITE)

	btn_retry = Rect2(72, h - 140, 240, 62)
	btn_title = Rect2(336, h - 140, 240, 62)
	draw_rect(btn_retry, GameData.COL_WHITE)
	draw_string(font, btn_retry.position + Vector2(68, 39), "RETRY", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, GameData.COL_BLACK)
	draw_rect(btn_title, GameData.COL_COBALT)
	draw_string(font, btn_title.position + Vector2(68, 39), "TITLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, GameData.COL_WHITE)
