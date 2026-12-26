extends Node2D

# Arena bounds (large enough to kite comfortably)
const ARENA_HALF_W: float = 1100.0
const ARENA_HALF_H: float = 700.0

# Player (Yuna Yumegawa)
var player_pos: Vector2 = Vector2.ZERO
var player_vel: Vector2 = Vector2.ZERO
var player_hp: float = 100.0
var player_max_hp: float = 100.0
var player_speed: float = 285.0
var player_radius: float = 18.0
var player_facing: Vector2 = Vector2.RIGHT
var invuln_timer: float = 0.0
var damaged_show_timer: float = 0.0
var hit_flash_timer: float = 0.0

# Dodge
var dodge_charges: int = 2
var dodge_max_charges: int = 2
var dodge_recharge_timer: float = 0.0
const DODGE_RECHARGE_SEC: float = 2.4
var dodge_active_timer: float = 0.0
var dodge_dir: Vector2 = Vector2.RIGHT
const DODGE_DURATION: float = 0.18
const DODGE_SPEED: float = 820.0

# Progression & Run state
var run_time: float = 0.0
var score: int = 0
var kills: int = 0
var xp: float = 0.0
var xp_to_next: float = 50.0
var level: int = 1
var level_flash_timer: float = 0.0
var paused_run: bool = false
var paradox: float = 0.0 # 0..100

# Auto-attack (Cobalt Shard weapon)
var fire_timer: float = 0.0
var fire_interval: float = 0.48
var bullets: Array[Dictionary] = []

# Enemies (1 type in Stage 1: Void Shard Stalker)
var enemies: Array[Dictionary] = []
var xp_gems: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var dmg_numbers: Array[Dictionary] = []
var spawn_timer: float = 0.0

# Time powers & Calculation
var calc_active: bool = false
var calc_cooldown: float = 0.0
const CALC_COOLDOWN_MAX: float = 6.0
var calc_remaining: float = 0.0
const CALC_DURATION_MAX: float = 4.0
var radial_hover_idx: int = -1
var radial_touch_id: int = -1

var stop_active_timer: float = 0.0
var stop_cooldown: float = 0.0
const STOP_DURATION: float = 3.0
const STOP_COOLDOWN_MAX: float = 10.0

var rewind_cooldown: float = 0.0
const REWIND_COOLDOWN_MAX: float = 12.0
var rewind_banner_timer: float = 0.0
var state_history: Array[Dictionary] = [] # snapshots for safe 3s Rewind
var history_timer: float = 0.0

var ult_cooldown: float = 0.0
const ULT_COOLDOWN_MAX: float = 20.0
var ult_active_timer: float = 0.0

# Callout text beside Yuna
var callout_text: String = ""
var callout_timer: float = 0.0

# Camera
var cam_pos: Vector2 = Vector2.ZERO
var shake_timer: float = 0.0
var shake_mag: float = 0.0

# Touch Controls (Floating joystick bottom-left + action buttons bottom-right)
var joy_touch_id: int = -1
var joy_origin: Vector2 = Vector2.ZERO
var joy_current: Vector2 = Vector2.ZERO
var joy_vec: Vector2 = Vector2.ZERO
const JOY_MAX_RADIUS: float = 68.0

# HUD & CanvasLayer
var hud_layer: CanvasLayer
var hud_draw: Control

# Button rects computed dynamically on draw/resize
var btn_rects: Dictionary = {}
var pause_btn_rects: Dictionary = {}

# Boss milestone notification (Stage 1 debug markers)
var boss_alert_text: String = ""
var boss_alert_timer: float = 0.0

func _ready() -> void:
	Engine.time_scale = 1.0
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	hud_draw = Control.new()
	hud_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_draw.draw.connect(_draw_hud)
	hud_layer.add_child(hud_draw)

	# Seed a few starting enemies so combat feels alive immediately
	for i in range(6):
		_spawn_enemy()

func _notification(what: int) -> void:
	# PRD Acceptance: Switching apps pauses the run
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not paused_run and run_time > 0.2:
			_set_paused(true)

func _set_paused(p: bool) -> void:
	paused_run = p
	if p:
		calc_active = false
		Engine.time_scale = 1.0
	hud_draw.queue_redraw()

func _process(raw_delta: float) -> void:
	if paused_run:
		hud_draw.queue_redraw()
		return

	# Unscaled delta for Calculation UI & cooldowns while slowed
	var real_delta := raw_delta / max(Engine.time_scale, 0.05)

	# Manage Calculation slow-mo (20%)
	if Input.is_action_pressed("radial") and calc_cooldown <= 0.0 and not calc_active:
		_open_calculation()
	elif not Input.is_action_pressed("radial") and radial_touch_id == -1 and calc_active:
		_close_calculation(false)

	if calc_active:
		calc_remaining -= real_delta
		if calc_remaining <= 0.0:
			_close_calculation(false)
		Engine.time_scale = 0.2
	else:
		Engine.time_scale = 1.0
		calc_cooldown = max(0.0, calc_cooldown - real_delta)

	var dt := raw_delta # affected by time_scale for world simulation
	run_time += dt

	# Keyboard / Gamepad triggers
	if Input.is_action_just_pressed("pause"):
		_set_paused(true)
		return
	if Input.is_action_just_pressed("dodge"):
		_try_dodge()
	if Input.is_action_just_pressed("time_1"):
		_try_stop()
	if Input.is_action_just_pressed("time_2"):
		_try_rewind()
	if Input.is_action_just_pressed("ultimate"):
		_try_ultimate()

	# Timers
	invuln_timer = max(0.0, invuln_timer - dt)
	damaged_show_timer = max(0.0, damaged_show_timer - real_delta)
	hit_flash_timer = max(0.0, hit_flash_timer - real_delta)
	level_flash_timer = max(0.0, level_flash_timer - real_delta)
	callout_timer = max(0.0, callout_timer - real_delta)
	rewind_banner_timer = max(0.0, rewind_banner_timer - real_delta)
	boss_alert_timer = max(0.0, boss_alert_timer - real_delta)
	stop_active_timer = max(0.0, stop_active_timer - real_delta)
	stop_cooldown = max(0.0, stop_cooldown - real_delta)
	rewind_cooldown = max(0.0, rewind_cooldown - real_delta)
	ult_cooldown = max(0.0, ult_cooldown - real_delta)
	ult_active_timer = max(0.0, ult_active_timer - real_delta)

	if shake_timer > 0.0:
		shake_timer = max(0.0, shake_timer - real_delta)

	# Dodge recharge
	if dodge_charges < dodge_max_charges:
		dodge_recharge_timer += real_delta
		if dodge_recharge_timer >= DODGE_RECHARGE_SEC:
			dodge_recharge_timer = 0.0
			dodge_charges += 1

	# Player movement
	var move_input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if joy_vec.length() > 0.08:
		move_input = joy_vec
	if move_input.length() > 1.0:
		move_input = move_input.normalized()

	if move_input.length() > 0.08:
		player_facing = move_input.normalized()

	if dodge_active_timer > 0.0:
		dodge_active_timer -= real_delta
		player_pos += dodge_dir * DODGE_SPEED * real_delta
	else:
		# During STOP, Yuna still moves smoothly at full pace
		var move_dt := real_delta if stop_active_timer > 0.0 else dt
		player_pos += move_input * player_speed * move_dt

	player_pos.x = clamp(player_pos.x, -ARENA_HALF_W + player_radius, ARENA_HALF_W - player_radius)
	player_pos.y = clamp(player_pos.y, -ARENA_HALF_H + player_radius, ARENA_HALF_H - player_radius)

	# Record Rewind history every 0.1s (keep ~3.2s)
	history_timer += dt
	if history_timer >= 0.1:
		history_timer = 0.0
		state_history.append({
			"pos": player_pos,
			"hp": player_hp,
			"t": run_time
		})
		while state_history.size() > 35:
			state_history.pop_front()

	# Smooth camera follow
	cam_pos = cam_pos.lerp(player_pos, min(1.0, real_delta * 7.5))

	# Auto-attack (Cobalt Shard)
	fire_timer -= dt if stop_active_timer <= 0.0 else real_delta
	if fire_timer <= 0.0 and enemies.size() > 0:
		_fire_auto_weapon()
		fire_timer = fire_interval

	# Spawn enemies scaled by run minute
	var minute := run_time / 60.0
	var max_enemies := int(min(90, 14 + minute * 2.5))
	var spawn_rate := max(0.32, 1.35 - minute * 0.025)
	if stop_active_timer <= 0.0:
		spawn_timer -= dt
		if spawn_timer <= 0.0 and enemies.size() < max_enemies:
			_spawn_enemy()
			spawn_timer = spawn_rate

	# Update bullets
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b["pos"] += b["vel"] * (real_delta if stop_active_timer > 0.0 else dt)
		b["life"] -= real_delta if stop_active_timer > 0.0 else dt
		var hit := false
		for j in range(enemies.size() - 1, -1, -1):
			var e: Dictionary = enemies[j]
			if b["pos"].distance_to(e["pos"]) <= e["r"] + 8.0:
				e["hp"] -= b["dmg"]
				e["flash"] = 0.1
				_spawn_dmg_number(e["pos"], int(b["dmg"]))
				_spawn_burst(b["pos"], GameData.COL_COBALT, 3)
				hit = true
				if e["hp"] <= 0.0:
					_kill_enemy(j)
				break
		if hit or b["life"] <= 0.0:
			bullets.remove_at(i)

	# Update enemies (frozen during STOP!)
	if stop_active_timer <= 0.0:
		for i in range(enemies.size() - 1, -1, -1):
			var e: Dictionary = enemies[i]
			e["flash"] = max(0.0, e["flash"] - dt)
			var dir: Vector2 = (player_pos - e["pos"]).normalized()
			e["vel"] = dir * e["spd"]
			e["pos"] += e["vel"] * dt

			# Contact damage check
			if e["pos"].distance_to(player_pos) <= e["r"] + player_radius:
				if invuln_timer <= 0.0 and dodge_active_timer <= 0.0 and ult_active_timer <= 0.0:
					_damage_player(12.0)

	# Update XP gems
	for i in range(xp_gems.size() - 1, -1, -1):
		var g: Dictionary = xp_gems[i]
		var dist: float = player_pos.distance_to(g["pos"])
		if dist < 115.0:
			g["pos"] = g["pos"].lerp(player_pos, min(1.0, real_delta * 9.0))
		if dist < 26.0:
			_add_xp(g["val"])
			xp_gems.remove_at(i)

	# Update particles (capped for 60 FPS mobile safety)
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["pos"] += p["vel"] * real_delta
		p["life"] -= real_delta
		if p["life"] <= 0.0:
			particles.remove_at(i)

	# Update damage numbers
	for i in range(dmg_numbers.size() - 1, -1, -1):
		var d: Dictionary = dmg_numbers[i]
		d["pos"].y -= 38.0 * real_delta
		d["life"] -= real_delta
		if d["life"] <= 0.0:
			dmg_numbers.remove_at(i)

	# Check win condition (Target Score breaks the timeline)
	if score >= GameData.TARGET_SCORE:
		_finish_run(true)
		return

	queue_redraw()
	hud_draw.queue_redraw()

func _spawn_enemy() -> void:
	var vp := get_viewport_rect().size
	var angle := randf() * TAU
	var dist := max(vp.x, vp.y) * 0.56 + 40.0
	var pos := player_pos + Vector2(cos(angle), sin(angle)) * dist
	pos.x = clamp(pos.x, -ARENA_HALF_W + 24.0, ARENA_HALF_W - 24.0)
	pos.y = clamp(pos.y, -ARENA_HALF_H + 24.0, ARENA_HALF_H - 24.0)
	var scale_mult := 1.0 + (run_time / 60.0) * 0.08
	enemies.append({
		"pos": pos,
		"vel": Vector2.ZERO,
		"r": 16.0,
		"hp": 24.0 * scale_mult,
		"max_hp": 24.0 * scale_mult,
		"spd": 96.0 + randf() * 24.0 + min(55.0, run_time * 0.04),
		"flash": 0.0
	})

func _fire_auto_weapon() -> void:
	var nearest_idx := -1
	var best_dist := 999999.0
	for i in range(enemies.size()):
		var d: float = player_pos.distance_to(enemies[i]["pos"])
		if d < best_dist:
			best_dist = d
			nearest_idx = i
	if nearest_idx == -1:
		return
	var dir: Vector2 = (enemies[nearest_idx]["pos"] - player_pos).normalized()
	bullets.append({
		"pos": player_pos + dir * 20.0,
		"vel": dir * 680.0,
		"dmg": 14.0 + (level - 1) * 3.0,
		"life": 1.4
	})

func _kill_enemy(idx: int) -> void:
	var e: Dictionary = enemies[idx]
	xp_gems.append({"pos": e["pos"], "val": 14.0})
	_spawn_burst(e["pos"], GameData.COL_WHITE, 6)
	enemies.remove_at(idx)
	kills += 1
	score += 50

func _add_xp(val: float) -> void:
	xp += val
	if xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = floor(xp_to_next * 1.28)
		level_flash_timer = 0.25
		fire_interval = max(0.18, fire_interval * 0.94)
		score += 120
		_show_callout("LEVEL %d" % level)

func _damage_player(amount: float) -> void:
	player_hp = max(0.0, player_hp - amount)
	invuln_timer = 0.65
	damaged_show_timer = 3.0
	hit_flash_timer = 0.14
	if GameData.shake_enabled:
		shake_timer = 0.2
		shake_mag = 9.0
	if OS.has_feature("android"):
		Input.vibrate_handheld(45)
	if player_hp <= 0.0:
		_finish_run(false)

func _try_dodge() -> void:
	if dodge_charges <= 0 or dodge_active_timer > 0.0:
		return
	dodge_charges -= 1
	dodge_dir = player_facing.normalized()
	dodge_active_timer = DODGE_DURATION
	invuln_timer = max(invuln_timer, DODGE_DURATION + 0.12)
	_spawn_burst(player_pos, GameData.COL_WHITE, 5)
	_show_callout("DODGE")

func _try_stop() -> void:
	if stop_cooldown > 0.0 or stop_active_timer > 0.0:
		return
	stop_active_timer = STOP_DURATION
	stop_cooldown = STOP_COOLDOWN_MAX
	paradox = min(100.0, paradox + 16.0)
	_show_callout("TIME STOP")
	if OS.has_feature("android"):
		Input.vibrate_handheld(25)

func _try_rewind() -> void:
	if rewind_cooldown > 0.0 or state_history.is_empty():
		return
	var snap: Dictionary = state_history[0]
	var safe_pos: Vector2 = snap["pos"]
	safe_pos.x = clamp(safe_pos.x, -ARENA_HALF_W + player_radius, ARENA_HALF_W - player_radius)
	safe_pos.y = clamp(safe_pos.y, -ARENA_HALF_H + player_radius, ARENA_HALF_H - player_radius)
	# Push away slightly if overlapping an enemy
	for e in enemies:
		var d: float = safe_pos.distance_to(e["pos"])
		if d < e["r"] + player_radius + 12.0:
			safe_pos += (safe_pos - e["pos"]).normalized() * 34.0
	player_pos = safe_pos
	player_hp = max(player_hp, float(snap["hp"]))
	invuln_timer = max(invuln_timer, 0.5)
	rewind_cooldown = REWIND_COOLDOWN_MAX
	rewind_banner_timer = 0.65
	paradox = min(100.0, paradox + 20.0)
	_spawn_burst(player_pos, GameData.COL_COBALT, 8)
	_show_callout("REWIND 3S")

func _try_ultimate() -> void:
	if ult_cooldown > 0.0:
		return
	ult_active_timer = 2.2
	ult_cooldown = ULT_COOLDOWN_MAX
	paradox = min(100.0, paradox + 28.0)
	_show_callout("ABSOLUTE ISOLATION")
	# Pull & damage nearby enemies in pocket dimension
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if e["pos"].distance_to(player_pos) <= 280.0:
			e["hp"] -= 999.0
			_kill_enemy(i)
	if GameData.shake_enabled:
		shake_timer = 0.25
		shake_mag = 12.0

func _open_calculation() -> void:
	calc_active = true
	calc_remaining = CALC_DURATION_MAX
	radial_hover_idx = -1
	_show_callout("CALCULATION")

func _close_calculation(trigger_selected: bool) -> void:
	if not calc_active:
		return
	var chosen := radial_hover_idx
	calc_active = false
	calc_cooldown = CALC_COOLDOWN_MAX
	Engine.time_scale = 1.0
	if trigger_selected:
		match chosen:
			0: _try_ultimate()
			1: _show_callout("SKILL 1 (STAGE 2)")
			2: _show_callout("SKILL 2 (STAGE 2)")
			3: _show_callout("PASSIVE (STAGE 2)")
			4: _try_rewind()
			5: _try_stop()

func _show_callout(txt: String) -> void:
	callout_text = txt
	callout_timer = 0.65

func _spawn_burst(pos: Vector2, col: Color, count: int) -> void:
	if particles.size() > 60:
		return
	for i in range(count):
		var a := randf() * TAU
		var s := 60.0 + randf() * 140.0
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * s, "life": 0.22, "col": col})

func _spawn_dmg_number(pos: Vector2, val: int) -> void:
	if not GameData.damage_numbers_enabled or dmg_numbers.size() > 24:
		return
	dmg_numbers.append({"pos": pos + Vector2(randf_range(-10, 10), -18), "txt": str(val), "life": 0.45})

func _debug_jump_minute(mins: int) -> void:
	run_time = float(mins * 60)
	if mins == 13:
		boss_alert_text = "BOSS 1 MARKER  //  13:00"
		boss_alert_timer = 2.0
	elif mins == 26:
		boss_alert_text = "BOSS 2 MARKER  //  26:00"
		boss_alert_timer = 2.0
	elif mins == 40:
		boss_alert_text = "DOPPELGANGER MARKER  //  40:00"
		boss_alert_timer = 2.0
	_set_paused(false)

func _finish_run(won: bool) -> void:
	Engine.time_scale = 1.0
	GameData.record_run(won, score, run_time, kills)
	get_tree().change_scene_to_file("res://scenes/Results.tscn")

# ---------------- TOUCH & MOUSE INPUT ----------------
func _input(event: InputEvent) -> void:
	var vp := hud_draw.size
	if vp.x <= 0:
		vp = get_viewport_rect().size

	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if paused_run:
				_handle_pause_tap(pos)
				return
			# Check HUD buttons first
			if _check_hud_button_tap(pos, event.index):
				return
			# Tap Yuna center -> open Calculation radial menu
			var yuna_screen := _world_to_screen(player_pos, vp)
			if pos.distance_to(yuna_screen) < 52.0 and calc_cooldown <= 0.0:
				radial_touch_id = event.index
				_open_calculation()
				return
			# Otherwise bottom-left half spawns floating joystick
			if pos.x < vp.x * 0.48 and joy_touch_id == -1:
				joy_touch_id = event.index
				joy_origin = pos
				joy_current = pos
				joy_vec = Vector2.ZERO
		else:
			if event.index == joy_touch_id:
				joy_touch_id = -1
				joy_vec = Vector2.ZERO
			if event.index == radial_touch_id:
				radial_touch_id = -1
				_close_calculation(radial_hover_idx >= 0)

	elif event is InputEventScreenDrag:
		if event.index == joy_touch_id:
			joy_current = event.position
			var diff := joy_current - joy_origin
			if diff.length() > JOY_MAX_RADIUS:
				diff = diff.normalized() * JOY_MAX_RADIUS
			joy_vec = diff / JOY_MAX_RADIUS
		elif event.index == radial_touch_id and calc_active:
			var center := _world_to_screen(player_pos, vp)
			var rel := event.position - center
			if rel.length() < 38.0:
				radial_hover_idx = -1
			else:
				var ang := fposmod(rel.angle() + PI / 2.0 + PI / 6.0, TAU)
				radial_hover_idx = int(ang / (TAU / 6.0)) % 6

func _check_hud_button_tap(pos: Vector2, idx: int) -> bool:
	for k in btn_rects.keys():
		var r: Rect2 = btn_rects[k]
		if r.has_point(pos):
			match k:
				"pause": _set_paused(true)
				"dodge": _try_dodge()
				"time1": _try_stop()
				"time2": _try_rewind()
				"skill1": _show_callout("SKILL 1 (STAGE 2)")
				"skill2": _show_callout("SKILL 2 (STAGE 2)")
				"ult": _try_ultimate()
			return true
	return false

func _handle_pause_tap(pos: Vector2) -> void:
	for k in pause_btn_rects.keys():
		var r: Rect2 = pause_btn_rects[k]
		if r.has_point(pos):
			match k:
				"resume": _set_paused(false)
				"j13": _debug_jump_minute(13)
				"j26": _debug_jump_minute(26)
				"j40": _debug_jump_minute(40)
				"quit":
					Engine.time_scale = 1.0
					get_tree().change_scene_to_file("res://scenes/Title.tscn")
			return

func _world_to_screen(wp: Vector2, vp: Vector2) -> Vector2:
	return (wp - cam_pos) + vp * 0.5

# ---------------- WORLD DRAW ----------------
func _draw() -> void:
	var vp := get_viewport_rect().size
	var shake_off := Vector2.ZERO
	if shake_timer > 0.0:
		shake_off = Vector2(randf_range(-shake_mag, shake_mag), randf_range(-shake_mag, shake_mag))
	var offset := vp * 0.5 - cam_pos + shake_off

	# Background arena
	var bg_col := GameData.COL_BLACK
	draw_rect(Rect2(0, 0, vp.x, vp.y), bg_col)

	# Flat geometric grid lines for spatial readability
	var grid_col := GameData.COL_NAVY if (stop_active_timer <= 0.0 and not calc_active) else Color(0.18, 0.18, 0.18, 1.0)
	var step := 80.0
	var start_x := floor((cam_pos.x - vp.x * 0.6) / step) * step
	var start_y := floor((cam_pos.y - vp.y * 0.6) / step) * step
	var x := start_x
	while x < cam_pos.x + vp.x * 0.6:
		draw_line(Vector2(x, -ARENA_HALF_H) + offset, Vector2(x, ARENA_HALF_H) + offset, grid_col, 1.0)
		x += step
	var y := start_y
	while y < cam_pos.y + vp.y * 0.6:
		draw_line(Vector2(-ARENA_HALF_W, y) + offset, Vector2(ARENA_HALF_W, y) + offset, grid_col, 1.0)
		y += step

	# Arena border slab
	var border_rect := Rect2(-ARENA_HALF_W + offset.x, -ARENA_HALF_H + offset.y, ARENA_HALF_W * 2.0, ARENA_HALF_H * 2.0)
	draw_rect(border_rect, GameData.COL_WHITE, false, 4.0)

	# XP Gems (Cobalt Diamonds)
	for g in xp_gems:
		var gp: Vector2 = g["pos"] + offset
		draw_colored_polygon(PackedVector2Array([
			gp + Vector2(0, -8), gp + Vector2(7, 0), gp + Vector2(0, 8), gp + Vector2(-7, 0)
		]), GameData.COL_COBALT)

	# Calculation predicted enemy path lines (PRD p.9)
	if calc_active:
		for e in enemies:
			var ep: Vector2 = e["pos"] + offset
			var pred_dir: Vector2 = (player_pos - e["pos"]).normalized()
			draw_line(ep, ep + pred_dir * 125.0, GameData.COL_COBALT, 2.0)

	# Enemies (Void Shard Stalkers)
	for e in enemies:
		var ep: Vector2 = e["pos"] + offset
		var ec: Color = GameData.COL_WHITE if float(e["flash"]) > 0.0 else (Color("#777777") if stop_active_timer > 0.0 else GameData.COL_RED)
		draw_colored_polygon(PackedVector2Array([
			ep + Vector2(0, -e["r"]),
			ep + Vector2(e["r"], 0),
			ep + Vector2(0, e["r"]),
			ep + Vector2(-e["r"], 0)
		]), ec)

	# Bullets (Cobalt Shards)
	for b in bullets:
		var bp: Vector2 = b["pos"] + offset
		draw_rect(Rect2(bp - Vector2(5, 5), Vector2(10, 10)), GameData.COL_WHITE)
		draw_rect(Rect2(bp - Vector2(3, 3), Vector2(6, 6)), GameData.COL_COBALT)

	# Yuna Yumegawa (Center diamond shard + Calculation ring)
	var yp := player_pos + offset
	if calc_cooldown <= 0.0 and not calc_active:
		draw_arc(yp + Vector2(0, 14), 28.0, 0.0, TAU, 24, GameData.COL_COBALT, 2.5)
	if ult_active_timer > 0.0:
		draw_rect(Rect2(yp - Vector2(72, 72), Vector2(144, 144)), GameData.COL_WHITE, false, 3.0)

	var ycol := GameData.COL_RED if hit_flash_timer > 0.0 else GameData.COL_WHITE
	draw_colored_polygon(PackedVector2Array([
		yp + Vector2(0, -24),
		yp + Vector2(16, 4),
		yp + Vector2(0, 18),
		yp + Vector2(-16, 4)
	]), ycol)
	draw_colored_polygon(PackedVector2Array([
		yp + Vector2(0, -14),
		yp + Vector2(8, 2),
		yp + Vector2(0, 10),
		yp + Vector2(-8, 2)
	]), GameData.COL_COBALT)

	# Mini HP arc under Yuna's feet (shown only after damage)
	if damaged_show_timer > 0.0:
		var pct := player_hp / player_max_hp
		draw_arc(yp + Vector2(0, 26), 22.0, PI * 0.15, PI * 0.85, 16, GameData.COL_NAVY, 4.0)
		draw_arc(yp + Vector2(0, 26), 22.0, PI * 0.15, PI * 0.15 + (PI * 0.70) * pct, 16, GameData.COL_RED, 4.0)

	# Dodge pips (small shards beside Yuna)
	for i in range(dodge_max_charges):
		var px := yp.x - 28.0
		var py := yp.y - 8.0 + i * 14.0
		var pcol := GameData.COL_WHITE if i < dodge_charges else GameData.COL_NAVY
		draw_rect(Rect2(px - 4, py - 4, 8, 8), pcol)

	# Particles
	for p in particles:
		draw_rect(Rect2(p["pos"] + offset - Vector2(3, 3), Vector2(6, 6)), p["col"])

	# Damage numbers
	var font := ThemeDB.fallback_font
	for d in dmg_numbers:
		draw_string(font, d["pos"] + offset, d["txt"], HORIZONTAL_ALIGNMENT_CENTER, -1, 18, GameData.COL_WHITE)

	# Callout slashing beside Yuna
	if callout_timer > 0.0:
		draw_set_transform(yp + Vector2(28, -28), deg_to_rad(-8.0), Vector2.ONE)
		draw_rect(Rect2(-4, -20, 180, 26), GameData.COL_WHITE)
		draw_string(font, Vector2(6, -1), callout_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GameData.COL_BLACK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------------- HUD DRAW (Matches PRD p.8 Wireframe) ----------------
func _draw_hud() -> void:
	var vp := hud_draw.size
	var font := ThemeDB.fallback_font
	var m := 28.0 # safe margin

	# Top edge full-width XP bar
	var xp_pct := clamp(xp / max(xp_to_next, 1.0), 0.0, 1.0)
	hud_draw.draw_rect(Rect2(0, 0, vp.x, 8), GameData.COL_NAVY)
	hud_draw.draw_rect(Rect2(0, 0, vp.x * xp_pct, 8), GameData.COL_WHITE if level_flash_timer > 0.0 else GameData.COL_COBALT)

	# STOP / REWIND monochrome & scan-line overlays
	if stop_active_timer > 0.0:
		hud_draw.draw_rect(Rect2(0, 0, vp.x, vp.y), Color(1, 1, 1, 0.08))
	if rewind_banner_timer > 0.0:
		for sy in range(0, int(vp.y), 18):
			hud_draw.draw_line(Vector2(0, sy), Vector2(vp.x, sy), Color(0.07, 0.27, 1.0, 0.25), 2.0)

	# Top-left: Portrait slab + HP + LV + Paradox
	hud_draw.draw_rect(Rect2(m, 20, 56, 56), GameData.COL_COBALT)
	if player_hp / player_max_hp < 0.3:
		hud_draw.draw_line(Vector2(m + 8, 22), Vector2(m + 46, 74), GameData.COL_RED, 3.0)
	hud_draw.draw_string(font, Vector2(m + 8, 54), "YUNA", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GameData.COL_WHITE)

	var hp_pct := clamp(player_hp / player_max_hp, 0.0, 1.0)
	hud_draw.draw_rect(Rect2(m + 66, 20, 210, 18), GameData.COL_WHITE)
	hud_draw.draw_rect(Rect2(m + 66, 20, 210 * hp_pct, 18), GameData.COL_RED)
	hud_draw.draw_string(font, Vector2(m + 66, 56), "HP %d/%d  |  LV %d" % [int(player_hp), int(player_max_hp), level], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GameData.COL_WHITE)

	hud_draw.draw_rect(Rect2(m + 66, 64, 170, 10), GameData.COL_NAVY)
	hud_draw.draw_rect(Rect2(m + 66, 64, 170 * (paradox / 100.0), 10), GameData.COL_COBALT if paradox < 80.0 else GameData.COL_RED)
	hud_draw.draw_string(font, Vector2(m + 66, 90), "PARADOX %d%%" % int(paradox), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, GameData.COL_WHITE)

	# Top-center: Run Timer slab
	var tw := 190.0
	var tx := (vp.x - tw) * 0.5
	hud_draw.draw_colored_polygon(PackedVector2Array([
		Vector2(tx + 8, 16), Vector2(tx + tw, 16), Vector2(tx + tw - 8, 56), Vector2(tx, 56)
	]), GameData.COL_WHITE)
	hud_draw.draw_string(font, Vector2(tx + 54, 46), GameData.format_time(run_time), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, GameData.COL_BLACK)
	var next_boss := 13 * 60
	if run_time >= 13 * 60 and run_time < 26 * 60:
		next_boss = 26 * 60
	elif run_time >= 26 * 60:
		next_boss = 40 * 60
	var boss_left := max(0.0, float(next_boss) - run_time)
	hud_draw.draw_string(font, Vector2(tx + 18, 76), "NEXT EVENT IN " + GameData.format_time(boss_left), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GameData.COL_WHITE)

	# Top-right: Score / Target + Pause button
	var pause_rect := Rect2(vp.x - m - 48, 20, 48, 48)
	btn_rects["pause"] = pause_rect
	hud_draw.draw_rect(pause_rect, GameData.COL_WHITE)
	hud_draw.draw_string(font, Vector2(pause_rect.position.x + 17, pause_rect.position.y + 32), "II", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GameData.COL_BLACK)

	var score_rect := Rect2(pause_rect.position.x - 208, 20, 198, 40)
	hud_draw.draw_rect(score_rect, GameData.COL_COBALT)
	hud_draw.draw_string(font, Vector2(score_rect.position.x + 14, score_rect.position.y + 26), "%d / %d" % [score, GameData.TARGET_SCORE], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GameData.COL_WHITE)

	# Bottom-center: Weapon & passive slot placeholders (60% opacity)
	var slot_x := vp.x * 0.5 - 120.0
	for i in range(3):
		var col := GameData.COL_COBALT if i == 0 else Color(0.03, 0.1, 0.4, 0.6)
		hud_draw.draw_rect(Rect2(slot_x + i * 38, vp.y - 52, 30, 30), col)
	for i in range(4):
		hud_draw.draw_rect(Rect2(slot_x + 130 + i * 26, vp.y - 46, 20, 20), Color(0.96, 0.95, 0.93, 0.35), false, 1.5)

	# Bottom-left: Floating Joystick visual
	if joy_touch_id != -1:
		hud_draw.draw_arc(joy_origin, JOY_MAX_RADIUS, 0, TAU, 28, GameData.COL_WHITE, 2.5)
		hud_draw.draw_circle(joy_origin + joy_vec * JOY_MAX_RADIUS, 24.0, GameData.COL_WHITE)
	else:
		var idle_joy := Vector2(126, vp.y - 126)
		hud_draw.draw_arc(idle_joy, 54.0, 0, TAU, 28, Color(0.96, 0.95, 0.93, 0.35), 2.0)
		hud_draw.draw_string(font, idle_joy + Vector2(-24, 6), "MOVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.96, 0.95, 0.93, 0.65))

	# Bottom-right Action buttons (PRD p.8 layout)
	btn_rects["dodge"] = Rect2(vp.x - m - 118, vp.y - m - 98, 118, 98)
	btn_rects["time1"] = Rect2(vp.x - m - 220, vp.y - m - 64, 88, 64)
	btn_rects["time2"] = Rect2(vp.x - m - 236, vp.y - m - 140, 88, 64)
	btn_rects["skill1"] = Rect2(vp.x - m - 148, vp.y - m - 196, 70, 70)
	btn_rects["skill2"] = Rect2(vp.x - m - 70, vp.y - m - 210, 70, 70)
	btn_rects["ult"] = Rect2(vp.x - m - 90, vp.y - m - 300, 90, 76)

	_draw_action_btn("dodge", "DODGE", 0.0, DODGE_RECHARGE_SEC, GameData.COL_WHITE, GameData.COL_BLACK)
	_draw_action_btn("time1", "STOP", stop_cooldown, STOP_COOLDOWN_MAX, GameData.COL_COBALT, GameData.COL_WHITE)
	_draw_action_btn("time2", "REWIND", rewind_cooldown, REWIND_COOLDOWN_MAX, GameData.COL_COBALT, GameData.COL_WHITE)
	_draw_action_btn("skill1", "SK 1", 0.0, 1.0, GameData.COL_NAVY, GameData.COL_WHITE)
	_draw_action_btn("skill2", "SK 2", 0.0, 1.0, GameData.COL_NAVY, GameData.COL_WHITE)
	_draw_action_btn("ult", "ULT", ult_cooldown, ULT_COOLDOWN_MAX, GameData.COL_COBALT, GameData.COL_WHITE)

	# Calculation radial wheel
	if calc_active:
		var center := _world_to_screen(player_pos, vp)
		center.x = clamp(center.x, 160.0, vp.x - 160.0)
		center.y = clamp(center.y, 160.0, vp.y - 160.0)
		var labels: Array[String] = ["ULT", "SK 1", "SK 2", "PASSIVE", "REWIND", "STOP"]
		for i in range(6):
			var a := -PI / 2.0 + i * (TAU / 6.0)
			var bpos := center + Vector2(cos(a), sin(a)) * 108.0
			var sel := (i == radial_hover_idx)
			var rc := Rect2(bpos - Vector2(46, 22), Vector2(92, 44))
			hud_draw.draw_rect(rc, GameData.COL_WHITE if sel else GameData.COL_COBALT)
			hud_draw.draw_string(font, bpos + Vector2(-28, 6), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GameData.COL_BLACK if sel else GameData.COL_WHITE)
		hud_draw.draw_arc(center, 46.0, 0.0, TAU * (calc_remaining / CALC_DURATION_MAX), 24, GameData.COL_WHITE, 4.0)

	# Boss debug alert banner
	if boss_alert_timer > 0.0:
		hud_draw.draw_rect(Rect2(0, vp.y * 0.36, vp.x, 68), GameData.COL_RED)
		hud_draw.draw_string(font, Vector2(vp.x * 0.5 - 170, vp.y * 0.36 + 44), boss_alert_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, GameData.COL_WHITE)

	# Pause Overlay (includes PRD Debug Jump Minute!)
	if paused_run:
		hud_draw.draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.03, 0.03, 0.04, 0.88))
		hud_draw.draw_string(font, Vector2(84, 140), "PAUSED", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, GameData.COL_WHITE)
		hud_draw.draw_string(font, Vector2(84, 178), "DEBUG JUMP TO MINUTE:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GameData.COL_COBALT)
		pause_btn_rects["resume"] = Rect2(84, 210, 260, 56)
		pause_btn_rects["j13"] = Rect2(84, 282, 124, 48)
		pause_btn_rects["j26"] = Rect2(220, 282, 124, 48)
		pause_btn_rects["j40"] = Rect2(356, 282, 124, 48)
		pause_btn_rects["quit"] = Rect2(84, 352, 260, 52)
		_draw_pause_btn("resume", "RESUME", GameData.COL_WHITE, GameData.COL_BLACK)
		_draw_pause_btn("j13", "13:00 (B1)", GameData.COL_COBALT, GameData.COL_WHITE)
		_draw_pause_btn("j26", "26:00 (B2)", GameData.COL_COBALT, GameData.COL_WHITE)
		_draw_pause_btn("j40", "40:00 (DOP)", GameData.COL_RED, GameData.COL_WHITE)
		_draw_pause_btn("quit", "RETURN TO TITLE", GameData.COL_NAVY, GameData.COL_WHITE)

func _draw_action_btn(key: String, label: String, cd: float, cd_max: float, bg: Color, fg: Color) -> void:
	var r: Rect2 = btn_rects[key]
	var font := ThemeDB.fallback_font
	var on_cd := cd > 0.01
	hud_draw.draw_rect(r, GameData.COL_NAVY if on_cd else bg)
	hud_draw.draw_rect(r, GameData.COL_WHITE, false, 2.0)
	if on_cd:
		var pct := clamp(cd / max(cd_max, 0.01), 0.0, 1.0)
		hud_draw.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * (1.0 - pct), r.size.x, r.size.y * pct), Color(0.03, 0.03, 0.04, 0.55))
		hud_draw.draw_string(font, r.position + Vector2(r.size.x * 0.35, r.size.y * 0.58), "%.1f" % cd, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GameData.COL_WHITE)
	else:
		hud_draw.draw_string(font, r.position + Vector2(12, r.size.y * 0.56), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, fg)

func _draw_pause_btn(key: String, label: String, bg: Color, fg: Color) -> void:
	var r: Rect2 = pause_btn_rects[key]
	hud_draw.draw_rect(r, bg)
	hud_draw.draw_string(ThemeDB.fallback_font, r.position + Vector2(18, r.size.y * 0.62), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, fg)
