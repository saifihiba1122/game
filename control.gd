extends Control

## ============================================================================
##  MAIN MENU
##  Baen taraf gaari (ghoomta hua asli 3D preview + stats),
##  daen taraf mode aur waqt (din/shaam/raat). Neechay START.
## ============================================================================

var _car_buttons := {}
var _mode_buttons := {}
var _time_buttons := {}

var _preview_viewport: SubViewport
var _preview_pivot: Node3D
var _preview_model: Node3D

var _stats_box: VBoxContainer
var _desc_label: Label
var _mode_desc: Label
var _best_label: Label
var _start_button: Button
var _settings_layer: Control


func _ready() -> void:
	if not Global.car_unlocked(Global.selected_car):
		Global.selected_car = "hatch"

	_build_background()
	_build_layout()

	_select_car(Global.selected_car, false)
	_select_mode(Global.selected_mode, false)
	_select_time(Global.selected_time, false)
	_start_button.grab_focus()


func _process(delta: float) -> void:
	if _preview_pivot != null:
		_preview_pivot.rotate_y(delta * 0.5)


# ------------------------------------------------------------- background
func _build_background() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.13, 0.17, 0.30, 1.0))
	gradient.set_color(1, UI.BG)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)


# ----------------------------------------------------------------- layout
func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# ---------------------------------------------------------- header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	root.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)
	title_box.add_child(UI.label(Global.COLLEGE, 19, UI.ACCENT))
	title_box.add_child(UI.label("HIGHWAY RACER", 44, UI.TEXT))
	title_box.add_child(UI.label("Weave through the traffic · the closer you pass, the more points", 15, UI.MUTED))

	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(push)

	var best_box := VBoxContainer.new()
	best_box.alignment = BoxContainer.ALIGNMENT_CENTER
	best_box.add_theme_constant_override("separation", -2)
	header.add_child(best_box)
	_best_label = UI.label("", 24, UI.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	best_box.add_child(_best_label)
	best_box.add_child(UI.label("BEST SCORE", 13, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	_refresh_best()

	# ------------------------------------------------------------ body
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	body.add_child(_build_car_panel())
	body.add_child(_build_right_panel())

	# ---------------------------------------------------------- footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(footer)

	_start_button = UI.button("START RACE", UI.GOOD, Vector2(320, 58), 26)
	footer.add_child(_start_button)
	_start_button.pressed.connect(_on_start)

	var settings_btn := UI.button("SETTINGS", UI.PANEL_SOFT, Vector2(180, 58), 20)
	footer.add_child(settings_btn)
	settings_btn.pressed.connect(_open_settings)

	var quit_btn := UI.button("QUIT", UI.BAD, Vector2(150, 58), 20)
	footer.add_child(quit_btn)
	quit_btn.pressed.connect(_on_quit)

	root.add_child(UI.label(_credit_text(), 13, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _credit_text() -> String:
	## Student Project · <naam> (<roll no>) · <college>
	var parts: Array[String] = ["Student Project"]
	if Global.STUDENT != "":
		var who := Global.STUDENT
		if Global.ROLL_NO != "":
			who += "  (%s)" % Global.ROLL_NO
		parts.append(who)
	parts.append(Global.COLLEGE)
	return "  ·  ".join(parts)


# ------------------------------------------------------------ car panel
func _build_car_panel() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(UI.PANEL, 16, 20))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.45

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	box.add_child(UI.label("SELECT CAR", 17, UI.MUTED))

	# ---- 3D preview
	var container := SubViewportContainer.new()
	container.stretch = true
	# Kam se kam oonchai -- bari screen par khud ba khud barh jati hai.
	container.custom_minimum_size = Vector2(0, 165)
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(container)

	_preview_viewport = SubViewport.new()
	_preview_viewport.own_world_3d = true
	_preview_viewport.transparent_bg = true
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_preview_viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(_preview_viewport)

	_preview_pivot = Node3D.new()
	_preview_viewport.add_child(_preview_pivot)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.25, 5.5)
	cam.rotation_degrees = Vector3(-7, 0, 0)
	cam.fov = 40.0
	_preview_viewport.add_child(cam)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38, -32, 0)
	key_light.light_energy = 1.6
	_preview_viewport.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-16, 152, 0)
	fill_light.light_energy = 0.7
	fill_light.light_color = Color("#9fb6d8")
	_preview_viewport.add_child(fill_light)

	# ---- gaariyon ke buttons
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)

	for key in Global.cars:
		var data: Dictionary = Global.cars[key]
		var unlocked := Global.car_unlocked(key)
		var text := str(data.get("label", key))
		if not unlocked:
			text = "%d pts" % int(data.get("unlock", 0))
		var btn := UI.button(text, UI.PANEL_SOFT, Vector2(0, 44), 15)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = not unlocked
		row.add_child(btn)
		_car_buttons[key] = btn
		btn.pressed.connect(_select_car.bind(key, true))

	# ---- stats
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 5)
	box.add_child(_stats_box)

	_desc_label = UI.label("", 14, UI.MUTED)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.custom_minimum_size = Vector2(0, 32)
	box.add_child(_desc_label)

	return panel


func _select_car(key: String, play_sound: bool) -> void:
	if not Global.car_unlocked(key):
		return
	Global.selected_car = key
	Global.save_game()

	var data: Dictionary = Global.car_data(key)
	var accent := Color(str(data.get("color", "#3498db")))

	for other in _car_buttons:
		var btn: Button = _car_buttons[other]
		if btn.disabled:
			continue
		var color: Color = accent if other == key else UI.PANEL_SOFT
		_paint_button(btn, color, other == key)

	# ---- preview
	if _preview_model != null and is_instance_valid(_preview_model):
		_preview_model.queue_free()
	_preview_model = VehicleBuilder.build(data, true)
	var size: Vector3 = data.get("size", Vector3(1.9, 1.45, 4.5))
	# Gaari ko frame ke beech mein rakho, chahe oonchi ho ya neechi.
	_preview_model.position.y = -size.y * 0.42
	_preview_model.scale = Vector3.ONE * clampf(4.5 / maxf(size.z, 0.1), 0.80, 1.20)
	_preview_pivot.add_child(_preview_model)

	# ---- stats bars
	for child in _stats_box.get_children():
		child.queue_free()
	_stats_box.add_child(UI.stat_row("SPEED", float(data["top_speed"]) / 72.0, UI.INFO))
	_stats_box.add_child(UI.stat_row("ACCEL", float(data["accel"]) / 19.0, UI.GOOD))
	_stats_box.add_child(UI.stat_row("BRAKES", float(data["brake"]) / 35.0, UI.BAD))
	_stats_box.add_child(UI.stat_row("HANDLING", float(data["handling"]) / 20.0, UI.ACCENT))

	_desc_label.text = "%s  ·  Top speed %d km/h" % [
		str(data.get("desc", "")), int(float(data["top_speed"]) * 3.6)
	]

	if play_sound:
		Sfx.play("select", 1.1)


func _paint_button(btn: Button, color: Color, selected: bool) -> void:
	btn.add_theme_stylebox_override("normal", UI.flat(color))
	btn.add_theme_stylebox_override("hover", UI.flat(color.lightened(0.18)))
	btn.add_theme_stylebox_override("pressed", UI.flat(color.darkened(0.25)))
	btn.add_theme_color_override("font_color", UI.BG if selected else UI.TEXT)


# ---------------------------------------------------------- right panel
func _build_right_panel() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(UI.PANEL, 16, 20))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	# ---- mode
	box.add_child(UI.label("MODE", 17, UI.MUTED))
	for key in Global.modes:
		var data: Dictionary = Global.modes[key]
		var btn := UI.button(str(data["label"]), UI.PANEL_SOFT, Vector2(0, 50), 19)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(btn)
		_mode_buttons[key] = btn
		btn.pressed.connect(_select_mode.bind(key, true))

	_mode_desc = UI.label("", 14, UI.MUTED)
	_mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc.custom_minimum_size = Vector2(0, 40)
	box.add_child(_mode_desc)

	box.add_child(UI.spacer(6))

	# ---- time of day
	box.add_child(UI.label("TIME OF DAY", 17, UI.MUTED))
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 6)
	box.add_child(time_row)
	for key in Global.times:
		var data: Dictionary = Global.times[key]
		var btn := UI.button(str(data["label"]), UI.PANEL_SOFT, Vector2(0, 44), 16)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		time_row.add_child(btn)
		_time_buttons[key] = btn
		btn.pressed.connect(_select_time.bind(key, true))

	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(push)

	# ---- how scoring works
	box.add_child(UI.label("POINTS", 15, UI.MUTED))
	box.add_child(UI.label("Overtake  +20        Oncoming car  +45", 13, UI.TEXT))
	box.add_child(UI.label("NEAR MISS bonus + combo (up to x5)", 13, UI.ACCENT))
	box.add_child(UI.label("The faster you drive, the more distance points", 13, UI.TEXT))

	return panel


func _select_mode(key: String, play_sound: bool) -> void:
	Global.selected_mode = key
	Global.save_game()
	for other in _mode_buttons:
		_paint_button(_mode_buttons[other], UI.INFO if other == key else UI.PANEL_SOFT, other == key)
	_mode_desc.text = str(Global.mode_data(key).get("desc", ""))
	if play_sound:
		Sfx.play("click", 1.2)


func _select_time(key: String, play_sound: bool) -> void:
	Global.selected_time = key
	Global.save_game()
	for other in _time_buttons:
		_paint_button(_time_buttons[other], UI.ACCENT if other == key else UI.PANEL_SOFT, other == key)
	if play_sound:
		Sfx.play("click", 1.3)


func _refresh_best() -> void:
	_best_label.text = str(Global.best_score)


# -------------------------------------------------------------- settings
func _open_settings() -> void:
	if _settings_layer != null and is_instance_valid(_settings_layer):
		return

	_settings_layer = Control.new()
	_settings_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_settings_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(UI.PANEL, 18, 28))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	box.add_child(UI.label("SETTINGS", 32, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UI.spacer(6))

	var volume_label := UI.label("Volume:  %d%%" % int(Global.master_volume * 100.0), 18, UI.TEXT)
	box.add_child(volume_label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Global.master_volume
	slider.custom_minimum_size = Vector2(320, 24)
	box.add_child(slider)
	slider.value_changed.connect(func(value: float) -> void:
		Global.set_master_volume(value)
		volume_label.text = "Volume:  %d%%" % int(value * 100.0)
	)

	var full := CheckButton.new()
	full.text = "Fullscreen"
	full.button_pressed = Global.fullscreen
	full.add_theme_font_size_override("font_size", 18)
	full.add_theme_color_override("font_color", UI.TEXT)
	box.add_child(full)
	full.toggled.connect(func(on: bool) -> void:
		Global.set_fullscreen(on)
		Sfx.play("click")
	)

	box.add_child(UI.spacer(8))

	var reset := UI.button("RESET PROGRESS", UI.BAD, Vector2(320, 46), 18)
	box.add_child(reset)
	reset.pressed.connect(func() -> void:
		Global.reset_progress()
		_refresh_best()
		_refresh_car_locks()
		_select_car("hatch", false)
	)

	var close := UI.button("CLOSE", UI.PANEL_SOFT, Vector2(320, 46), 18)
	box.add_child(close)
	close.pressed.connect(func() -> void:
		_settings_layer.queue_free()
		_settings_layer = null
		_start_button.grab_focus()
	)

	close.grab_focus()


func _refresh_car_locks() -> void:
	for key in _car_buttons:
		var btn: Button = _car_buttons[key]
		var data: Dictionary = Global.car_data(key)
		var unlocked := Global.car_unlocked(key)
		btn.disabled = not unlocked
		btn.text = str(data.get("label", key)) if unlocked else "%d pts" % int(data.get("unlock", 0))


# ----------------------------------------------------------------- actions
func _on_start() -> void:
	Global.save_game()
	get_tree().change_scene_to_file("res://node_3d.tscn")


func _on_quit() -> void:
	Global.save_game()
	get_tree().quit()
