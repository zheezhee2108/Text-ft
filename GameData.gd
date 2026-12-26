extends Node

# PRD Exact Color Palette (no purple, no gradients, no glows, no blur)
const COL_BLACK: Color = Color("#08080A")
const COL_COBALT: Color = Color("#1246FF")
const COL_WHITE: Color = Color("#F5F3EE")
const COL_NAVY: Color = Color("#081A66")
const COL_RED: Color = Color("#E6192E")

const TARGET_SCORE: int = 10000
const SAVE_PATH: String = "user://butterfly_save.cfg"

# Persistent data
var currency: int = 0
var best_score: int = 0
var total_runs: int = 0

# Last run summary (passed to Results scene)
var last_won: bool = false
var last_score: int = 0
var last_time_sec: float = 0.0
var last_kills: int = 0
var last_currency_earned: int = 0

# Accessibility toggles
var shake_enabled: bool = true
var flash_enabled: bool = true
var glitch_enabled: bool = true
var damage_numbers_enabled: bool = true

func _ready() -> void:
	load_save()

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		currency = int(cfg.get_value("progress", "currency", 0))
		best_score = int(cfg.get_value("progress", "best_score", 0))
		total_runs = int(cfg.get_value("progress", "total_runs", 0))
		shake_enabled = bool(cfg.get_value("access", "shake", true))
		flash_enabled = bool(cfg.get_value("access", "flash", true))
		glitch_enabled = bool(cfg.get_value("access", "glitch", true))
		damage_numbers_enabled = bool(cfg.get_value("access", "damage_numbers", true))

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "currency", currency)
	cfg.set_value("progress", "best_score", best_score)
	cfg.set_value("progress", "total_runs", total_runs)
	cfg.set_value("access", "shake", shake_enabled)
	cfg.set_value("access", "flash", flash_enabled)
	cfg.set_value("access", "glitch", glitch_enabled)
	cfg.set_value("access", "damage_numbers", damage_numbers_enabled)
	cfg.save(SAVE_PATH)

func record_run(won: bool, score: int, time_sec: float, kills: int) -> void:
	last_won = won
	last_score = score
	last_time_sec = time_sec
	last_kills = kills
	last_currency_earned = int(score / 25) + kills * 2 + (200 if won else 0)
	currency += last_currency_earned
	total_runs += 1
	if score > best_score:
		best_score = score
	save_data()

static func format_time(sec: float) -> String:
	var total := int(max(sec, 0.0))
	var m := total / 60
	var s := total % 60
	return "%02d:%02d" % [m, s]
