extends Node
## In-game school period clock and brawl state tracker for After Bell Brawl.

signal clock_updated(time_text: String, period_name: String, is_after_bell: bool)
signal period_changed(period_name: String, is_after_bell: bool)
signal score_updated(score: int, combo: int, kos: int)

const PERIODS: Array[Dictionary] = [
	{"start": 480, "end": 510, "name": "Morning Yard", "brawl": false},
	{"start": 510, "end": 600, "name": "Period 1: Math", "brawl": false},
	{"start": 600, "end": 630, "name": "Morning Break", "brawl": true},
	{"start": 630, "end": 720, "name": "Period 2: History", "brawl": false},
	{"start": 720, "end": 780, "name": "Lunch Yard", "brawl": true},
	{"start": 780, "end": 870, "name": "Period 3: Science", "brawl": false},
	{"start": 870, "end": 900, "name": "Hallway Rush", "brawl": false},
	{"start": 900, "end": 1080, "name": "After Bell Brawl!", "brawl": true},
]

var minute_of_day: float = 895.0  # Starts 14:55 so After Bell rings dramatically 5s in!
var paused: bool = true
var score: int = 0
var combo: int = 0
var combo_timer: float = 0.0
var kos: int = 0
var _last_period: String = ""
var _last_min: int = -1


func reset_session() -> void:
	minute_of_day = 894.0  # 14:54 — rings at 15:00!
	score = 0
	combo = 0
	combo_timer = 0.0
	kos = 0
	_last_period = ""
	_last_min = -1
	paused = false
	score_updated.emit(score, combo, kos)


func _process(delta: float) -> void:
	if paused:
		return
	minute_of_day += delta * 1.4
	if minute_of_day >= 1080.0:
		minute_of_day = 480.0

	if combo > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
			score_updated.emit(score, combo, kos)

	var m: int = int(minute_of_day)
	if m != _last_min:
		_last_min = m
		var p: Dictionary = get_current_period()
		var pname: String = str(p["name"])
		var brawl: bool = bool(p["brawl"])
		if pname != _last_period:
			if _last_period != "":
				AudioManager.play_sfx("school_bell", -1.0)
				if brawl:
					AudioManager.play_voice("bell_brawl_announcer")
			_last_period = pname
			period_changed.emit(pname, brawl)
		clock_updated.emit(get_time_text(), pname, brawl)


func get_time_text() -> String:
	var tot: int = int(minute_of_day) % 1440
	return "%02d:%02d" % [int(tot / 60), tot % 60]


func get_current_period() -> Dictionary:
	var cur: int = int(minute_of_day) % 1440
	for p in PERIODS:
		if cur >= int(p["start"]) and cur < int(p["end"]):
			return p
	return PERIODS[PERIODS.size() - 1]


func register_hit(points: int, is_ko: bool = false) -> void:
	combo += 1
	combo_timer = 2.6
	score += points * mini(combo, 5)
	if is_ko:
		kos += 1
		score += 250
	score_updated.emit(score, combo, kos)
