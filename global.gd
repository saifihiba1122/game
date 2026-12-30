extends Node

## ============================================================================
##  Autoload "Global"
##  Poore game ka data aur state: gaariyan, modes, traffic, waqt (din/raat),
##  settings aur save file.
## ============================================================================

signal settings_changed

const SAVE_PATH := "user://savegame.cfg"

# ---------------------------------------------------------------- project
# Ye teen lines menu (dashboard) par dikhti hain.
# Apna naam aur roll number yahan likh do -- baqi sab khud update ho jayega.
const COLLEGE := "IQRA POST GRADUATE COLLEGE"
const STUDENT := ""          # misal: "Saifullah Qureshi"
const ROLL_NO := ""          # misal: "BSCS-2021-045"

# Agar project.godot ka input map load na ho to ye fallback actions bana deta hai.
const DEFAULT_ACTIONS := {
	"accelerate": [KEY_W, KEY_UP],
	"brake_reverse": [KEY_S, KEY_DOWN],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"nitro": [KEY_SPACE],
	"camera": [KEY_C],
	"horn": [KEY_H],
	"reset_vehicle": [KEY_R],
	"pause": [KEY_ESCAPE],
}

# ---------------------------------------------------------------- selection
var selected_car := "hatch"
var selected_mode := "highway"
var selected_time := "day"

# ----------------------------------------------------------------- progress
var best_score := 0
var best_distance := 0.0
var last_run := {}          # pichli baar ka natija (game over screen ke liye)

# ----------------------------------------------------------------- settings
var master_volume := 0.8
var fullscreen := false


# ============================================================ player cars
## top_speed meters/second mein hai (1 m/s = 3.6 km/h).
var cars := {
	"hatch": {
		"label": "CITY HATCH",
		"profile": "hatch",
		"size": Vector3(1.78, 1.50, 4.05),
		"color": "#f0c53c",
		"top_speed": 46.0,
		"accel": 11.0,
		"brake": 26.0,
		"handling": 15.0,
		"nitro": 1.22,
		"unlock": 0,
		"desc": "Small and easy to handle. The best car to start with.",
	},
	"sedan": {
		"label": "STREET SEDAN",
		"profile": "sedan",
		"size": Vector3(1.86, 1.45, 4.60),
		"color": "#2f86d8",
		"top_speed": 55.0,
		"accel": 13.5,
		"brake": 29.0,
		"handling": 16.0,
		"nitro": 1.26,
		"unlock": 0,
		"desc": "A good balance of speed and control. Suits every mode.",
	},
	"suv": {
		"label": "RALLY SUV",
		"profile": "suv",
		"size": Vector3(1.98, 1.78, 4.80),
		"color": "#2fa86b",
		"top_speed": 51.0,
		"accel": 12.0,
		"brake": 32.0,
		"handling": 13.0,
		"nitro": 1.30,
		"unlock": 1500,
		"desc": "Heavy and solid. Excellent brakes, but slower to turn.",
	},
	"gt": {
		"label": "TRACK GT",
		"profile": "sports",
		"size": Vector3(1.95, 1.22, 4.35),
		"color": "#e8402a",
		"spoiler": true,
		"top_speed": 70.0,
		"accel": 18.0,
		"brake": 34.0,
		"handling": 19.0,
		"nitro": 1.34,
		"unlock": 4000,
		"desc": "The fastest. At this speed the traffic arrives very quickly.",
	},
}


# ================================================================== modes
var modes := {
	"highway": {
		"label": "HIGHWAY",
		"lanes": 5,
		"oncoming_lanes": 0,
		"spawn_gap": Vector2(0.55, 1.25),
		"desc": "All traffic flows the same way. Overtake to build your score.",
	},
	"twoway": {
		"label": "TWO-WAY",
		"lanes": 4,
		"oncoming_lanes": 2,
		"spawn_gap": Vector2(0.5, 1.1),
		"desc": "Half the traffic comes head-on. Dangerous -- but double points.",
	},
}


# ============================================================ din / raat
var times := {
	"day": {
		"label": "DAY",
		"sky_top": "#3f74c4",
		"sky_horizon": "#bcd6ec",
		"ground": "#53603f",
		"sun_color": "#fff6e2",
		"sun_energy": 1.25,
		"sun_angle": Vector3(-48, -40, 0),
		"ambient": 0.95,
		"fog": "#bcd6ec",
		"night": false,
	},
	"sunset": {
		"label": "SUNSET",
		"sky_top": "#243066",
		"sky_horizon": "#e8894a",
		"ground": "#4a4232",
		"sun_color": "#ffb878",
		"sun_energy": 1.05,
		"sun_angle": Vector3(-14, -72, 0),
		"ambient": 0.88,
		"fog": "#d4834c",
		"night": false,
	},
	"night": {
		"label": "NIGHT",
		"sky_top": "#05070f",
		"sky_horizon": "#17203a",
		"ground": "#232a2a",
		"sun_color": "#8ea8d8",
		"sun_energy": 0.22,
		"sun_angle": Vector3(-62, 30, 0),
		"ambient": 0.55,
		"fog": "#101829",
		"night": true,
	},
}


# ================================================================ traffic
## weight = kitni aam hai. speed meters/second.
var traffic_kinds := [
	{"profile": "sedan", "size": Vector3(1.86, 1.45, 4.60), "weight": 28, "speed": Vector2(19.0, 30.0)},
	{"profile": "hatch", "size": Vector3(1.78, 1.50, 4.05), "weight": 24, "speed": Vector2(18.0, 28.0)},
	{"profile": "suv", "size": Vector3(1.98, 1.78, 4.80), "weight": 18, "speed": Vector2(18.0, 27.0)},
	{"profile": "pickup", "size": Vector3(2.00, 1.80, 5.40), "weight": 12, "speed": Vector2(17.0, 25.0)},
	{"profile": "van", "size": Vector3(2.05, 2.25, 5.60), "weight": 11, "speed": Vector2(15.0, 23.0)},
	{"profile": "bus", "size": Vector3(2.50, 3.20, 11.0), "weight": 7, "speed": Vector2(13.0, 20.0)},
]

var traffic_colors := [
	"#d7dde6", "#2b3038", "#b0b7c2", "#9c2f2f", "#2f5aa8", "#3f7a4a",
	"#c9962f", "#6a4a8c", "#2f8a8a", "#d1662f", "#8c3f5a", "#5a6472",
]


# ============================================================== lifecycle
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_actions()
	load_game()
	apply_settings()


# ---------------------------------------------------------------- helpers
func car_data(key: String) -> Dictionary:
	return cars.get(key, cars["hatch"])


func mode_data(key: String) -> Dictionary:
	return modes.get(key, modes["highway"])


func time_data(key: String) -> Dictionary:
	return times.get(key, times["day"])


func car_unlocked(key: String) -> bool:
	return best_score >= int(car_data(key).get("unlock", 0))


func pick_traffic(rng: RandomNumberGenerator) -> Dictionary:
	var total := 0
	for kind in traffic_kinds:
		total += int(kind["weight"])
	var roll := rng.randi_range(0, total - 1)
	for kind in traffic_kinds:
		roll -= int(kind["weight"])
		if roll < 0:
			return kind
	return traffic_kinds[0]


func register_run(result: Dictionary) -> bool:
	## Run ka natija save karta hai; true agar naya record bana.
	last_run = result
	var score := int(result.get("score", 0))
	var distance := float(result.get("distance", 0.0))
	var is_record := score > best_score
	if is_record:
		best_score = score
	if distance > best_distance:
		best_distance = distance
	save_game()
	return is_record


# ----------------------------------------------------------------- settings
func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply_settings()
	save_game()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	apply_settings()
	save_game()


func apply_settings() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		if master_volume <= 0.001:
			AudioServer.set_bus_mute(bus, true)
		else:
			AudioServer.set_bus_mute(bus, false)
			AudioServer.set_bus_volume_db(bus, linear_to_db(master_volume))
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	settings_changed.emit()


# --------------------------------------------------------------- save/load
func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best_score", best_score)
	cfg.set_value("progress", "best_distance", best_distance)
	cfg.set_value("settings", "car", selected_car)
	cfg.set_value("settings", "mode", selected_mode)
	cfg.set_value("settings", "time", selected_time)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Could not save the game: %s" % err)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_score = int(cfg.get_value("progress", "best_score", 0))
	best_distance = float(cfg.get_value("progress", "best_distance", 0.0))

	var saved_car := str(cfg.get_value("settings", "car", "hatch"))
	if cars.has(saved_car):
		selected_car = saved_car
	var saved_mode := str(cfg.get_value("settings", "mode", "highway"))
	if modes.has(saved_mode):
		selected_mode = saved_mode
	var saved_time := str(cfg.get_value("settings", "time", "day"))
	if times.has(saved_time):
		selected_time = saved_time

	master_volume = float(cfg.get_value("settings", "master_volume", 0.8))
	fullscreen = bool(cfg.get_value("settings", "fullscreen", false))

	if not car_unlocked(selected_car):
		selected_car = "hatch"


func reset_progress() -> void:
	best_score = 0
	best_distance = 0.0
	last_run = {}
	selected_car = "hatch"
	save_game()


# ----------------------------------------------------------------- input map
func _ensure_input_actions() -> void:
	for action in DEFAULT_ACTIONS:
		var action_name := StringName(action)
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for key in DEFAULT_ACTIONS[action]:
			var already := false
			for existing in InputMap.action_get_events(action_name):
				if existing is InputEventKey and existing.physical_keycode == key:
					already = true
					break
			if not already:
				var event := InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action_name, event)
