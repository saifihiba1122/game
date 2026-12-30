class_name UI
extends RefCounted

## Saare menus/HUD ek hi look rakhein, is liye styles yahan se aate hain.

const BG := Color("#141824")
const PANEL := Color("#1e2434")
const PANEL_SOFT := Color("#272f44")
const ACCENT := Color("#f1c40f")
const GOOD := Color("#2ecc71")
const BAD := Color("#e74c3c")
const INFO := Color("#3498db")
const TEXT := Color("#e8ecf5")
const MUTED := Color("#8a93a8")


static func flat(color: Color, radius: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box


static func panel(color: Color = PANEL, radius: int = 16, margin: int = 20) -> StyleBoxFlat:
	var box := flat(color, radius)
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = margin
	box.content_margin_bottom = margin
	return box


static func label(text: String, size: int, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	node.add_theme_constant_override("shadow_offset_x", 2)
	node.add_theme_constant_override("shadow_offset_y", 2)
	node.horizontal_alignment = align
	return node


static func button(text: String, color: Color, min_size: Vector2 = Vector2(260, 54), font_size: int = 22) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", flat(color))
	btn.add_theme_stylebox_override("hover", flat(color.lightened(0.18)))
	btn.add_theme_stylebox_override("pressed", flat(color.darkened(0.25)))
	btn.add_theme_stylebox_override("disabled", flat(color.darkened(0.45)))

	var focus := flat(color.lightened(0.1))
	focus.set_border_width_all(3)
	focus.border_color = ACCENT
	btn.add_theme_stylebox_override("focus", focus)

	btn.mouse_entered.connect(func() -> void: Sfx.play("click", 1.4, -12.0))
	btn.pressed.connect(func() -> void: Sfx.play("select"))
	return btn


static func spacer(height: float) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(0, height)
	return node


static func bar(value: float, color: Color, width: float = 150.0) -> ProgressBar:
	## 0..1 ke beech ki value dikhane wali choti bar (stats ke liye).
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = clampf(value, 0.0, 1.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(width, 10)
	pb.add_theme_stylebox_override("background", flat(Color(0, 0, 0, 0.45), 5))
	pb.add_theme_stylebox_override("fill", flat(color, 5))
	return pb


static func stat_row(name_text: String, value: float, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var key := label(name_text, 14, MUTED)
	key.custom_minimum_size = Vector2(72, 0)
	row.add_child(key)
	row.add_child(bar(value, color))
	return row
