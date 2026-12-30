extends Node3D

## ============================================================================
##  HIGHWAY RACER -- game scene
##
##  Sarak kabhi khatam nahi hoti: tukray (chunks) recycle hote rehte hain.
##  Traffic saamne spawn hoti hai, aap overtake karte ho aur score barhta hai.
##  Jitna qareeb se guzro utne zyada points (NEAR MISS) -- magar takkar = khel khatam.
##
##  Controls: W gas · S brake · A/D lane change · SPACE nitro
##            C camera · H horn · R reset · ESC pause
## ============================================================================

enum State { COUNTDOWN, PLAY, OVER }

# ------------------------------------------------------------- duniya
const LANE_W := 4.0
const CHUNK_LEN := 120.0
const CHUNK_COUNT := 9
const SHOULDER := 2.2
const VERGE := 40.0
const VIEW_AHEAD := 520.0

# ------------------------------------------------------------ gameplay
const TRAFFIC_POOL := 26
const SPAWN_AHEAD := Vector2(170.0, 440.0)
const DESPAWN_BEHIND := 110.0
const NEAR_MISS_X := 3.2
const COMBO_MAX := 5
const COMBO_TIME := 4.0
const NITRO_DRAIN := 0.40
const GRAVITY := 22.0

# -------------------------------------------------------------- data
var _car: Dictionary
var _mode: Dictionary
var _time: Dictionary
var _lanes := 5
var _oncoming := 0
var _road_w := 20.0
var _night := false

# ------------------------------------------------------------- nodes
var _world: Node3D
var _player: Node3D
var _player_model: Node3D
var _camera: Camera3D
var _chunks: Array[RoadChunk] = []
var _pool: Array[Dictionary] = []
var _active: Array[Dictionary] = []

# -------------------------------------------------------------- state
var _state: int = State.COUNTDOWN
var _speed := 0.0
var _lateral := 0.0
var _distance := 0.0
var _score := 0
var _score_acc := 0.0
var _combo := 1
var _combo_timer := 0.0
var _nitro := 0.5
var _nitro_on := false
var _overtakes := 0
var _near_misses := 0
var _top_speed := 0.0
var _countdown := 3.2
var _spawn_timer := 1.0
var _shake := 0.0
var _hood_cam := false
var _cam_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()

# ---------------------------------------------------------------- HUD
var _hud: CanvasLayer
var _score_label: Label
var _combo_label: Label
var _dist_label: Label
var _speed_label: Label
var _nitro_bar: ProgressBar
var _center_label: Label
var _popup_box: VBoxContainer
var _hint_label: Label
var _flash: ColorRect
var _vignette: ColorRect
var _pause_layer: Control
var _result_layer: Control


# ============================================================== setup
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	get_tree().paused = false

	_car = Global.car_data(Global.selected_car)
	_mode = Global.mode_data(Global.selected_mode)
	_time = Global.time_data(Global.selected_time)
	_lanes = int(_mode.get("lanes", 5))
	_oncoming = int(_mode.get("oncoming_lanes", 0))
	_road_w = float(_lanes) * LANE_W
	_night = bool(_time.get("night", false))
	_rng.randomize()

	_world = Node3D.new()
	_world.name = "World"
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)

	_build_environment()
	_build_road()
	_build_player()
	_build_traffic_pool()
	_prefill_traffic()
	_build_camera()
	_build_hud()

	_update_camera(0.0, true)
	_refresh_hud()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Sfx.stop_engine()


# ------------------------------------------------------- environment
func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(str(_time["sky_top"]))
	sky_mat.sky_horizon_color = Color(str(_time["sky_horizon"]))
	sky_mat.ground_horizon_color = Color(str(_time["sky_horizon"])).darkened(0.3)
	sky_mat.ground_bottom_color = Color(str(_time["ground"])).darkened(0.4)
	sky_mat.sun_angle_max = 24.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(_time.get("ambient", 0.9))

	# Door ki cheezein dhundh mein ghul jati hain -- sarak ka kinara nahi dikhta.
	env.fog_enabled = true
	env.fog_light_color = Color(str(_time["fog"]))
	env.fog_light_energy = 1.0
	# Dhundh thori ghani -- door ki cheezein chhup jati hain, is liye
	# camera ka far plane qareeb rakha ja sakta hai (GPU par halka).
	env.fog_density = 0.0044
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.3

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = _time.get("sun_angle", Vector3(-48, -40, 0))
	sun.light_color = Color(str(_time["sun_color"]))
	sun.light_energy = float(_time["sun_energy"])
	sun.shadow_enabled = not _night
	# Ek hi split -- halke GPU par tez, aur cascade ki lakeer nahi banti.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-22, 140, 0)
	fill.light_energy = 0.30 if not _night else 0.14
	fill.light_color = Color(str(_time["sky_horizon"]))
	# Warna aasman par is ki bhi ek (kaali) sooraj jaisi tikki ban jati hai.
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)


# -------------------------------------------------------------- road
func _build_assets() -> Dictionary:
	var ground_color := Color(str(_time["ground"]))
	var dim := 1.0 if not _night else 0.55

	var asphalt := Scenery.material(Color("#33363c").darkened(1.0 - dim), 0.95, 0.0)
	asphalt.albedo_texture = Scenery.noise_texture(_rng, Color("#33363c") * dim, 0.05)
	asphalt.uv1_scale = Vector3(1, 1, 1)

	var assets := {
		"road_mesh": Scenery.road_mesh(
			CHUNK_LEN, _road_w, SHOULDER, VERGE,
			asphalt,
			Scenery.material(Color("#4a4d53") * dim, 0.95),
			Scenery.material(ground_color, 1.0)
		),
		"lane_mesh": Scenery.lane_mesh(
			CHUNK_LEN, _lanes, LANE_W,
			[_oncoming] if _oncoming > 0 else [],
			Scenery.material(Color("#e8e4d8") * (1.0 if not _night else 0.8), 0.6),
			Scenery.material(Color("#e8c94a") * (1.0 if not _night else 0.8), 0.6)
		),
		"rail_mesh": Scenery.guardrail_mesh(CHUNK_LEN, Scenery.material(Color("#9aa0ab") * dim, 0.5, 0.55)),
		"tree_mesh": Scenery.tree_mesh(
			_rng,
			Scenery.material(Color("#4a3a2c") * dim, 1.0),
			Scenery.material(Color("#2f5a33") * dim, 1.0)
		),
		"light_mesh": Scenery.streetlight_mesh(
			Scenery.material(Color("#737a85") * dim, 0.5, 0.6),
			Scenery.glow(Color("#ffe9b0"), 3.2 if _night else 0.4)
		),
		"rail_x": _road_w * 0.5 + SHOULDER + 0.4,
		"light_x": _road_w * 0.5 + SHOULDER + 1.8,
		"scenery_x": _road_w * 0.5 + SHOULDER + 9.0,
	}

	# Buildings: alag alag naap ke kai mesh pehle hi bana lo, phir share karo.
	var roof := Scenery.material(Color("#2b2f36") * dim, 0.95)
	var building_meshes: Array = []
	for i in 10:
		var w := _rng.randf_range(9.0, 20.0)
		var d := _rng.randf_range(9.0, 18.0)
		var h := _rng.randf_range(8.0, 46.0)
		building_meshes.append(Scenery.building_mesh(
			Vector3(w, h, d),
			Scenery.window_material(_rng, _night),
			roof
		))
	assets["building_meshes"] = building_meshes

	return assets


func _build_road() -> void:
	var assets := _build_assets()
	for i in CHUNK_COUNT:
		var chunk := RoadChunk.new()
		_world.add_child(chunk)
		chunk.setup(assets, CHUNK_LEN, _rng)
		chunk.position.z = CHUNK_LEN * (1.0 - float(i))
		_chunks.append(chunk)


func _recycle_chunks() -> void:
	var total := CHUNK_LEN * float(CHUNK_COUNT)
	var z := _player.position.z
	for chunk in _chunks:
		if chunk.position.z - z > CHUNK_LEN * 1.6:
			chunk.position.z -= total
			chunk.randomize_scenery(_rng)


# ------------------------------------------------------------ player
func _build_player() -> void:
	_player = Node3D.new()
	_player.name = "Player"
	_world.add_child(_player)

	_player_model = VehicleBuilder.build(_car, true)
	_player.add_child(_player_model)

	_player.position = Vector3(_lane_x(_lanes - 1), 0, 0)
	if _oncoming > 0:
		_player.position.x = _lane_x(_lanes - 1)
	_speed = 14.0


func _lane_x(lane: int) -> float:
	return -_road_w * 0.5 + (float(lane) + 0.5) * LANE_W


func _car_size() -> Vector3:
	return _car.get("size", Vector3(1.86, 1.45, 4.6))


# ----------------------------------------------------------- traffic
func _build_traffic_pool() -> void:
	for i in TRAFFIC_POOL:
		var kind := Global.pick_traffic(_rng)
		var spec := {
			"profile": kind["profile"],
			"size": kind["size"],
			"color": Global.traffic_colors[_rng.randi() % Global.traffic_colors.size()],
		}
		var node := VehicleBuilder.build_merged(spec)
		node.visible = false
		_world.add_child(node)
		_pool.append({
			"node": node,
			"size": kind["size"],
			"speed_range": kind["speed"],
			"lane": 0,
			"speed": 0.0,
			"dir": -1,
			"passed": false,
		})


func _spawn_traffic(near_range: Vector2 = SPAWN_AHEAD) -> bool:
	if _active.size() >= TRAFFIC_POOL:
		return false

	var free: Array[Dictionary] = []
	for car in _pool:
		if not _active.has(car):
			free.append(car)
	if free.is_empty():
		return false

	var car: Dictionary = free[_rng.randi() % free.size()]

	# Khali jagah dhoondo -- kuch baar koshish karo, phir chhor do.
	var lane := 0
	var z := 0.0
	var found := false
	for attempt in 6:
		lane = _rng.randi_range(0, _lanes - 1)
		z = _player.position.z - _rng.randf_range(near_range.x, near_range.y)
		var clear := true
		for other in _active:
			if int(other["lane"]) == lane and absf(float(other["node"].position.z) - z) < 26.0:
				clear = false
				break
		if clear:
			found = true
			break
	if not found:
		return false

	var range_speed: Vector2 = car["speed_range"]
	car["lane"] = lane
	car["speed"] = _rng.randf_range(range_speed.x, range_speed.y)
	car["dir"] = 1 if lane < _oncoming else -1
	car["passed"] = false

	var node: MeshInstance3D = car["node"]
	node.position = Vector3(_lane_x(lane) + _rng.randf_range(-0.45, 0.45), 0, z)
	node.rotation.y = PI if int(car["dir"]) > 0 else 0.0
	node.visible = true
	_active.append(car)
	return true


func _prefill_traffic() -> void:
	## Shuru hi se sarak par gaariyan honi chahiyen -- khali sarak boring hai.
	for i in 14:
		_spawn_traffic(Vector2(45.0, 440.0))


func _release(car: Dictionary) -> void:
	car["node"].visible = false
	_active.erase(car)


func _update_traffic(delta: float) -> void:
	var pz := _player.position.z
	var px := _player.position.x
	var psize := _car_size()

	for car in _active.duplicate():
		var node: MeshInstance3D = car["node"]
		var dir := int(car["dir"])
		node.position.z += float(dir) * float(car["speed"]) * delta

		# ---- peechay reh gayi? wapas pool mein
		if node.position.z > pz + DESPAWN_BEHIND or node.position.z < pz - VIEW_AHEAD - 120.0:
			_release(car)
			continue

		var size: Vector3 = car["size"]
		var dx := node.position.x - px
		var dz := node.position.z - pz

		# ---- takkar
		var hit_x := (psize.x + size.x) * 0.5 - 0.18
		var hit_z := (psize.z + size.z) * 0.5 - 0.25
		if absf(dx) < hit_x and absf(dz) < hit_z:
			_crash(node.position)
			return

		# ---- overtake (humne is gaari ko peechay chhor diya)
		if not bool(car["passed"]) and dz > 0.6:
			car["passed"] = true
			_award_overtake(dir, absf(dx))


func _award_overtake(dir: int, gap: float) -> void:
	_overtakes += 1
	var base := 45 if dir > 0 else 20
	var near := gap < NEAR_MISS_X
	var bonus := 0

	if near:
		_near_misses += 1
		bonus = 40 if dir > 0 else 25
		_combo = mini(_combo + 1, COMBO_MAX)
		_combo_timer = COMBO_TIME
		_nitro = minf(_nitro + 0.14, 1.0)
		_popup("NEAR MISS!  +%d" % ((base + bonus) * _combo), UI.ACCENT)
		Sfx.play("whoosh", _rng.randf_range(0.95, 1.1))
	else:
		_nitro = minf(_nitro + 0.08, 1.0)
		_popup("+%d" % (base * _combo), UI.GOOD)

	_score += (base + bonus) * _combo
	_refresh_hud()


# ----------------------------------------------------------- camera
func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 72.0
	_camera.far = 540.0
	add_child(_camera)
	_cam_pos = Vector3(0, 3.2, 8.0)


func _update_camera(delta: float, instant: bool = false) -> void:
	if _player == null or _camera == null:
		return

	var ratio := clampf(_speed / float(_car["top_speed"]), 0.0, 1.4)
	var target: Vector3
	var look: Vector3

	if _hood_cam:
		var size := _car_size()
		target = Vector3(_player.position.x, size.y * 0.95, _player.position.z - size.z * 0.1)
		look = Vector3(_player.position.x + _lateral * 0.03, size.y * 0.80, _player.position.z - 30.0)
		_cam_pos = target        # bonnet camera bilkul gaari ke sath
	else:
		var height := 2.95 + ratio * 0.45
		var back := 6.5 + ratio * 1.3
		target = Vector3(_player.position.x * 0.88, height, _player.position.z + back)
		look = Vector3(_player.position.x * 0.62, 1.25, _player.position.z - 20.0 - ratio * 6.0)

		if instant:
			_cam_pos = target
		else:
			# Z bilkul gaari ke sath (warna camera peechay reh jata hai),
			# X aur Y narmi se -- lane change khoobsurat lagta hai.
			var weight := 1.0 - pow(0.0015, delta)
			_cam_pos.x = lerpf(_cam_pos.x, target.x, weight)
			_cam_pos.y = lerpf(_cam_pos.y, target.y, weight)
			_cam_pos.z = target.z

	var shake := Vector3.ZERO
	if _shake > 0.0:
		shake = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * _shake * 0.35

	_camera.global_position = _cam_pos + shake
	_camera.look_at(look, Vector3.UP)

	var want_fov := 72.0 + ratio * 15.0 + (9.0 if _nitro_on else 0.0)
	_camera.fov = lerpf(_camera.fov, want_fov, 1.0 - pow(0.02, delta))


# ============================================================== HUD
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)

	# ---------- upar baen: score
	var top_left := VBoxContainer.new()
	top_left.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_left.offset_left = 26
	top_left.offset_top = 18
	top_left.add_theme_constant_override("separation", -4)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(top_left)

	top_left.add_child(UI.label("SCORE", 15, UI.MUTED))
	_score_label = UI.label("0", 46, UI.TEXT)
	top_left.add_child(_score_label)
	_combo_label = UI.label("", 24, UI.ACCENT)
	top_left.add_child(_combo_label)

	# ---------- upar beech: distance
	var top_mid := VBoxContainer.new()
	top_mid.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_mid.offset_left = -110
	top_mid.offset_right = 110
	top_mid.offset_top = 20
	top_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	top_mid.add_theme_constant_override("separation", -2)
	top_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(top_mid)
	_dist_label = UI.label("0 m", 26, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	top_mid.add_child(_dist_label)
	top_mid.add_child(UI.label("BEST  %d" % Global.best_score, 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	# ---------- neechay daen: speed + nitro
	var bottom_right := VBoxContainer.new()
	bottom_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_right.offset_left = -270
	bottom_right.offset_right = -26
	bottom_right.offset_top = -116
	bottom_right.offset_bottom = -22
	bottom_right.alignment = BoxContainer.ALIGNMENT_END
	bottom_right.add_theme_constant_override("separation", 2)
	bottom_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(bottom_right)

	_speed_label = UI.label("0", 54, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	bottom_right.add_child(_speed_label)
	bottom_right.add_child(UI.label("KM/H", 14, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))

	var nitro_row := HBoxContainer.new()
	nitro_row.alignment = BoxContainer.ALIGNMENT_END
	nitro_row.add_theme_constant_override("separation", 8)
	bottom_right.add_child(nitro_row)
	nitro_row.add_child(UI.label("NITRO", 14, UI.MUTED))
	_nitro_bar = UI.bar(_nitro, UI.INFO, 180.0)
	_nitro_bar.custom_minimum_size = Vector2(180, 14)
	nitro_row.add_child(_nitro_bar)

	# ---------- popups (daen taraf beech mein)
	_popup_box = VBoxContainer.new()
	_popup_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_popup_box.offset_left = -300
	_popup_box.offset_right = -40
	_popup_box.offset_top = -90
	_popup_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_popup_box.add_theme_constant_override("separation", 4)
	_popup_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_popup_box)

	# ---------- beech ka bara text
	_center_label = UI.label("", 96, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_center_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_center_label)

	# ---------- controls ki yaad dahani
	_hint_label = UI.label(
		"W accelerate  ·  S brake  ·  A/D change lane  ·  SPACE nitro  ·  C camera  ·  ESC pause",
		15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER
	)
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -34
	_hint_label.offset_bottom = -14
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_hint_label)

	# ---------- effects
	_vignette = ColorRect.new()
	_vignette.color = Color(0, 0, 0, 0)
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_vignette)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.25, 0.15, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_flash)


func _refresh_hud() -> void:
	if _score_label == null:
		return
	_score_label.text = str(_score)
	_dist_label.text = "%d m" % int(_distance)
	_speed_label.text = str(int(_speed * 3.6))
	_nitro_bar.value = _nitro
	_combo_label.text = ("x%d" % _combo) if _combo > 1 else ""


func _popup(text: String, color: Color) -> void:
	var label := UI.label(text, 26, color, HORIZONTAL_ALIGNMENT_RIGHT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_box.add_child(label)
	if _popup_box.get_child_count() > 5:
		_popup_box.get_child(0).queue_free()

	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 0.0, 1.1).set_delay(0.5)
	tween.tween_callback(label.queue_free)


# ============================================================ game loop
func _process(delta: float) -> void:
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.6)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.2)

	match _state:
		State.COUNTDOWN:
			_tick_countdown(delta)
		State.PLAY:
			if not get_tree().paused:
				_tick_play(delta)
			_update_camera(delta)
		State.OVER:
			_update_camera(delta)


func _tick_countdown(delta: float) -> void:
	var before := ceili(_countdown)
	_countdown -= delta
	var after := ceili(_countdown)

	if _countdown <= 0.0:
		_center_label.text = ""
		_state = State.PLAY
		Sfx.play("go")
		Sfx.start_engine()
		var tween := create_tween()
		tween.tween_property(_hint_label, "modulate:a", 0.0, 1.5).set_delay(5.0)
		return

	_center_label.text = str(maxi(after, 1))
	if after != before:
		Sfx.play("beep")
	_update_camera(delta)


func _tick_play(delta: float) -> void:
	_drive(delta)
	_recycle_chunks()
	_update_traffic(delta)

	if _state != State.PLAY:
		return   # takkar ho gayi

	# ---- traffic spawn
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_traffic()
		var gap: Vector2 = _mode.get("spawn_gap", Vector2(1.5, 2.9))
		# Jitna aagay jaao, traffic utni ghani.
		var tighten := clampf(_distance / 9000.0, 0.0, 0.55)
		_spawn_timer = _rng.randf_range(gap.x, gap.y) * (1.0 - tighten)

	# ---- combo ka waqt
	if _combo > 1:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo = 1

	# ---- distance aur score
	var moved := _speed * delta
	_distance += moved
	_score_acc += moved * 0.1 * (1.0 + clampf(_speed / float(_car["top_speed"]), 0.0, 1.0))
	if _score_acc >= 1.0:
		var whole := int(_score_acc)
		_score += whole
		_score_acc -= float(whole)

	_top_speed = maxf(_top_speed, _speed)
	_refresh_hud()

	# ---- raftaar ka ehsaas
	var ratio := clampf(_speed / float(_car["top_speed"]), 0.0, 1.0)
	_vignette.color.a = maxf(0.0, (ratio - 0.62) * 0.75)


# -------------------------------------------------------------- driving
func _drive(delta: float) -> void:
	var top: float = float(_car["top_speed"])
	var accel: float = float(_car["accel"])
	var brake: float = float(_car["brake"])
	var handling: float = float(_car["handling"])

	var gas := Input.get_action_strength("accelerate")
	var slow := Input.get_action_strength("brake_reverse")
	var steer := Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")

	# ---- nitro
	_nitro_on = Input.is_action_pressed("nitro") and _nitro > 0.01 and gas > 0.0
	if _nitro_on:
		_nitro = maxf(0.0, _nitro - NITRO_DRAIN * delta)
	var limit := top * (float(_car.get("nitro", 1.25)) if _nitro_on else 1.0)

	# ---- raftaar
	if slow > 0.01:
		_speed = move_toward(_speed, 0.0, brake * slow * delta)
	elif gas > 0.01:
		var power := accel * (1.9 if _nitro_on else 1.0)
		# Top speed ke qareeb accel kam ho jati hai -- zyada asli lagta hai.
		var head_room := clampf(1.0 - _speed / limit, 0.12, 1.0)
		_speed = move_toward(_speed, limit, power * head_room * 1.6 * delta)
	else:
		_speed = move_toward(_speed, 0.0, 6.0 * delta)
	_speed = clampf(_speed, 0.0, limit)

	# ---- lane change
	var speed_factor := clampf(_speed / 16.0, 0.25, 1.0)
	var want := steer * handling * speed_factor
	_lateral = move_toward(_lateral, want, handling * 4.5 * delta)

	var size := _car_size()
	var edge := _road_w * 0.5 - size.x * 0.5 - 0.15
	var new_x := clampf(_player.position.x + _lateral * delta, -edge, edge)
	if absf(new_x - _player.position.x) < 0.0001 and absf(_lateral) > 0.1:
		_lateral = 0.0        # deewar se lagi hui hai
	_player.position.x = new_x

	# ---- aagay barho (hamesha -Z)
	_player.position.z -= _speed * delta

	# ---- model ka jhukao
	var lean := clampf(-_lateral * 0.035, -0.22, 0.22)
	_player_model.rotation.z = lerpf(_player_model.rotation.z, lean, 1.0 - pow(0.004, delta))
	_player_model.rotation.y = lerpf(_player_model.rotation.y, clampf(-_lateral * 0.022, -0.14, 0.14), 1.0 - pow(0.004, delta))

	# ---- pahiye ghoomein
	var wheel_r: float = float(CarMesh.wheel_spec(str(_car["profile"]), size)["radius"])
	var spin := _speed / maxf(0.1, wheel_r) * delta
	for key in ["FL", "FR", "RL", "RR"]:
		var node := VehicleBuilder.wheel_spin(_player_model, key)
		if node != null:
			node.rotation.x -= spin
	var steer_angle := steer * 0.22
	for key in ["FL", "FR"]:
		var pivot := VehicleBuilder.wheel_pivot(_player_model, key)
		if pivot != null:
			pivot.rotation.y = lerpf(pivot.rotation.y, steer_angle, 1.0 - pow(0.01, delta))

	Sfx.update_engine(_speed / top, gas)

	# ---- camera toggle / horn
	if Input.is_action_just_pressed("camera"):
		_hood_cam = not _hood_cam
		_update_camera(0.0, true)
		Sfx.play("click")
	if Input.is_action_just_pressed("horn"):
		Sfx.play("horn")


# =============================================================== crash
func _crash(_where: Vector3) -> void:
	if _state == State.OVER:
		return
	_state = State.OVER
	_shake = 1.6
	_flash.color.a = 0.34
	_speed *= 0.25
	Sfx.stop_engine()
	Sfx.play("crash")
	Engine.time_scale = 0.35
	_show_result()


func _show_result() -> void:
	var result := {
		"score": _score,
		"distance": _distance,
		"overtakes": _overtakes,
		"near_misses": _near_misses,
		"top_speed": _top_speed,
	}
	var is_record := Global.register_run(result)

	# Slow-motion thori der chale, phir panel.
	await get_tree().create_timer(1.1, true, false, true).timeout
	Engine.time_scale = 1.0
	if not is_inside_tree():
		return
	get_tree().paused = true
	Sfx.play("lose")

	_result_layer = _overlay()
	var box := _overlay_box(_result_layer, "CRASHED!", UI.BAD)

	box.add_child(_stat_line("SCORE", str(_score), 34, UI.ACCENT))
	box.add_child(_stat_line("DISTANCE", "%d m" % int(_distance), 20, UI.TEXT))
	box.add_child(_stat_line("OVERTAKES", str(_overtakes), 20, UI.TEXT))
	box.add_child(_stat_line("NEAR MISSES", str(_near_misses), 20, UI.TEXT))
	box.add_child(_stat_line("TOP SPEED", "%d km/h" % int(_top_speed * 3.6), 20, UI.TEXT))
	box.add_child(_stat_line("BEST", str(Global.best_score), 18, UI.MUTED))
	if is_record:
		box.add_child(UI.label("NEW RECORD!", 24, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UI.spacer(10))

	var retry := UI.button("RETRY", UI.GOOD)
	box.add_child(retry)
	retry.pressed.connect(_restart)

	var menu := UI.button("MAIN MENU", UI.PANEL_SOFT)
	box.add_child(menu)
	menu.pressed.connect(_to_menu)

	retry.grab_focus()


func _stat_line(key: String, value: String, size: int, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var left := UI.label(key, maxi(14, size - 6), UI.MUTED)
	left.custom_minimum_size = Vector2(190, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(UI.label(value, size, color, HORIZONTAL_ALIGNMENT_RIGHT))
	return row


# =============================================================== pause
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _state != State.OVER:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("reset_vehicle") and _state == State.PLAY:
		_player.position.x = _lane_x(_lanes - 1)
		_lateral = 0.0
		_update_camera(0.0, true)


func _toggle_pause() -> void:
	if get_tree().paused:
		_close_pause()
	else:
		_open_pause()


func _open_pause() -> void:
	get_tree().paused = true
	Sfx.stop_engine()

	_pause_layer = _overlay()
	var box := _overlay_box(_pause_layer, "PAUSED")

	var resume := UI.button("RESUME", UI.GOOD)
	box.add_child(resume)
	resume.pressed.connect(_close_pause)

	var restart := UI.button("RESTART", UI.INFO)
	box.add_child(restart)
	restart.pressed.connect(_restart)

	var menu := UI.button("MAIN MENU", UI.PANEL_SOFT)
	box.add_child(menu)
	menu.pressed.connect(_to_menu)

	resume.grab_focus()


func _close_pause() -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
		_pause_layer = null
	get_tree().paused = false
	if _state == State.PLAY:
		Sfx.start_engine()


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Sfx.stop_engine()
	get_tree().reload_current_scene()


func _to_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	Sfx.stop_engine()
	get_tree().change_scene_to_file("res://control.tscn")


# ---------------------------------------------------------- overlay ui
func _overlay() -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_hud.add_child(layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	return layer


func _overlay_box(layer: Control, title: String, title_color: Color = UI.TEXT) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(UI.PANEL, 18, 32))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	box.add_child(UI.label(title, 44, title_color, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UI.spacer(6))
	return box
