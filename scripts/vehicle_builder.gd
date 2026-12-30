class_name VehicleBuilder
extends RefCounted

## ============================================================================
##  Poori gaari assemble karta hai: body mesh (CarMesh se) + pahiye +
##  headlights + taillights + sheeshay + spoiler.
##
##  Model ka origin zameen par hota hai (y = 0), aagay -Z ki taraf.
## ============================================================================

const TYRE_COLOR := Color("#141619")
const RIM_COLOR := Color("#c3cad6")
const CHROME := Color("#9aa6b8")


# ------------------------------------------------------------- materials
static func paint_material(color: Color, metallic: float = 0.65) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.28
	mat.rim_enabled = true
	mat.rim = 0.4
	return mat


static func glass_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.17, 0.23, 1.0)
	mat.metallic = 0.75
	mat.roughness = 0.12
	mat.rim_enabled = true
	mat.rim = 0.7
	return mat


static func plain_material(color: Color, roughness: float = 0.6, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func glow_material(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.3
	return mat


# ------------------------------------------------------------------ parts
static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.material_override = mat
	return node


static func _wheel(radius: float, width: float, detailed: bool) -> Node3D:
	## Pivot (steering) -> Spin (ghoomna) -> tyre + rim.
	var pivot := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	pivot.add_child(spin)

	var tyre := MeshInstance3D.new()
	var tyre_mesh := CylinderMesh.new()
	tyre_mesh.top_radius = radius
	tyre_mesh.bottom_radius = radius
	tyre_mesh.height = width
	tyre_mesh.radial_segments = 20 if detailed else 12
	tyre_mesh.rings = 1
	tyre.mesh = tyre_mesh
	tyre.rotation_degrees = Vector3(0, 0, 90)
	tyre.material_override = plain_material(TYRE_COLOR, 0.95, 0.0)
	spin.add_child(tyre)

	# Rim: dono taraf halki si chamakti hui plate
	var rim_mat := plain_material(RIM_COLOR, 0.25, 0.85)
	for side in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		var rim_mesh := CylinderMesh.new()
		rim_mesh.top_radius = radius * 0.68
		rim_mesh.bottom_radius = radius * 0.68
		rim_mesh.height = width * 0.12
		rim_mesh.radial_segments = 16 if detailed else 10
		rim_mesh.rings = 1
		rim.mesh = rim_mesh
		rim.rotation_degrees = Vector3(0, 0, 90)
		rim.position = Vector3(side * width * 0.5, 0, 0)
		rim.material_override = rim_mat
		spin.add_child(rim)

	if detailed:
		# 5 spokes -- ghoomte waqt saaf nazar aate hain
		for i in 5:
			var spoke := MeshInstance3D.new()
			var spoke_mesh := BoxMesh.new()
			spoke_mesh.size = Vector3(width * 1.02, radius * 1.3, radius * 0.17)
			spoke.mesh = spoke_mesh
			spoke.rotation.x = TAU * float(i) / 5.0
			spoke.material_override = rim_mat
			spin.add_child(spoke)

	return pivot


# =============================================================== main build
## spec keys: profile, size (Vector3), color, accent, spoiler (bool)
static func build(spec: Dictionary, detailed: bool = true) -> Node3D:
	var root := Node3D.new()
	root.name = "CarModel"

	var profile_name := str(spec.get("profile", "sedan"))
	var size: Vector3 = spec.get("size", Vector3(1.9, 1.45, 4.4))
	var color := Color(str(spec.get("color", "#d94f3d")))

	# ---------------------------------------------------------- body
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = CarMesh.build_body(profile_name, size, paint_material(color), glass_material())
	root.add_child(body)

	var wheels_spec := CarMesh.wheel_spec(profile_name, size)
	var radius: float = wheels_spec["radius"]
	var half_x: float = wheels_spec["x"]
	var front_z: float = wheels_spec["front_z"]
	var rear_z: float = wheels_spec["rear_z"]

	# ---------------------------------------------------------- pahiye
	var wheels := Node3D.new()
	wheels.name = "Wheels"
	root.add_child(wheels)

	var spots := {
		"FL": Vector3(-half_x, radius, front_z),
		"FR": Vector3(half_x, radius, front_z),
		"RL": Vector3(-half_x, radius, rear_z),
		"RR": Vector3(half_x, radius, rear_z),
	}
	for key in spots:
		var wheel := _wheel(radius, float(wheels_spec["width"]), detailed)
		wheel.name = key
		wheel.position = spots[key]
		wheels.add_child(wheel)

	# -------------------------------------------------- lights & details
	var nose_z := -size.z * 0.5
	var tail_z := size.z * 0.5
	var light_y := size.y * 0.42
	var light_x := size.x * 0.33

	var head_mat := glow_material(Color("#fff6d8"), 2.6)
	var tail_mat := glow_material(Color("#ff3a26"), 2.2)

	for side in [-1.0, 1.0]:
		var head := _box(
			Vector3(size.x * 0.24, size.y * 0.09, 0.08),
			Vector3(light_x * side, light_y, nose_z + 0.04),
			head_mat
		)
		head.name = "Head%s" % ("L" if side < 0 else "R")
		root.add_child(head)

		var tail := _box(
			Vector3(size.x * 0.22, size.y * 0.075, 0.08),
			Vector3(light_x * side, light_y + size.y * 0.04, tail_z - 0.04),
			tail_mat
		)
		tail.name = "Tail%s" % ("L" if side < 0 else "R")
		root.add_child(tail)

	# Grille + bumpers
	var dark := plain_material(Color("#1b1f26"), 0.7, 0.2)
	root.add_child(_box(Vector3(size.x * 0.46, size.y * 0.10, 0.06), Vector3(0, light_y * 0.92, nose_z + 0.03), dark))
	root.add_child(_box(Vector3(size.x * 0.92, size.y * 0.09, 0.14), Vector3(0, size.y * 0.21, nose_z + 0.06), dark))
	root.add_child(_box(Vector3(size.x * 0.92, size.y * 0.09, 0.14), Vector3(0, size.y * 0.21, tail_z - 0.06), dark))

	if detailed:
		# Side mirrors -- chhote, body se bas thora bahar
		var mirror_z := lerpf(nose_z, tail_z, 0.36)
		var mirror_y := CarMesh.height_at(profile_name, size, 0.36) * 0.86
		var mirror_mat := plain_material(color.darkened(0.3), 0.3, 0.6)
		for side in [-1.0, 1.0]:
			root.add_child(_box(
				Vector3(size.x * 0.055, size.y * 0.045, 0.1),
				Vector3(side * size.x * 0.515, mirror_y, mirror_z),
				mirror_mat
			))

		# Exhaust
		for side in [-1.0, 1.0]:
			root.add_child(_box(
				Vector3(0.08, 0.08, 0.16),
				Vector3(side * size.x * 0.26, size.y * 0.15, tail_z - 0.02),
				plain_material(CHROME, 0.2, 0.9)
			))

		if bool(spec.get("spoiler", false)):
			# Spoiler dum ke deck par baithta hai -- hawa mein nahi.
			var deck_y := CarMesh.height_at(profile_name, size, 0.90)
			var sp_z := tail_z - size.z * 0.07
			var sp_mat := plain_material(color.darkened(0.35), 0.3, 0.6)
			root.add_child(_box(Vector3(size.x * 0.66, 0.05, 0.26), Vector3(0, deck_y + 0.18, sp_z), sp_mat))
			for side in [-1.0, 1.0]:
				root.add_child(_box(Vector3(0.05, 0.20, 0.12), Vector3(side * size.x * 0.26, deck_y + 0.08, sp_z), dark))

	return root


# ===================================================== traffic ki gaari
## Traffic mein darjanon gaariyan hoti hain -- is liye unhein EK hi mesh
## mein merge kar dete hain (pahiye ghoomte nahi, magar draw calls bohat
## kam ho jate hain). Intel jaise halke GPU par ye farq bara hai.
static func build_merged(spec: Dictionary) -> MeshInstance3D:
	var profile_name := str(spec.get("profile", "sedan"))
	var size: Vector3 = spec.get("size", Vector3(1.86, 1.45, 4.6))
	var color := Color(str(spec.get("color", "#d7dde6")))

	# surface 0 = paint, surface 1 = glass
	var mesh := CarMesh.build_body(profile_name, size, paint_material(color, 0.45), glass_material())

	var w := CarMesh.wheel_spec(profile_name, size)
	var radius: float = w["radius"]
	var width: float = w["width"]
	var half_x: float = w["x"]

	# ---- pahiye + bumper (ek hi gehra material)
	var tyre := CylinderMesh.new()
	tyre.top_radius = radius
	tyre.bottom_radius = radius
	tyre.height = width
	tyre.radial_segments = 10
	tyre.rings = 1

	var lay_down := Basis(Vector3(0, 0, 1), deg_to_rad(90.0))
	var dark_tool := SurfaceTool.new()
	dark_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in [float(w["front_z"]), float(w["rear_z"])]:
		for side in [-1.0, 1.0]:
			dark_tool.append_from(tyre, 0, Transform3D(lay_down, Vector3(side * half_x, radius, z)))

	var bumper := BoxMesh.new()
	bumper.size = Vector3(size.x * 0.9, size.y * 0.09, 0.14)
	dark_tool.append_from(bumper, 0, Transform3D(Basis(), Vector3(0, size.y * 0.21, -size.z * 0.5 + 0.06)))
	dark_tool.append_from(bumper, 0, Transform3D(Basis(), Vector3(0, size.y * 0.21, size.z * 0.5 - 0.06)))
	dark_tool.generate_normals()
	dark_tool.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, plain_material(TYRE_COLOR, 0.9, 0.05))

	# ---- lights
	var light_y := size.y * 0.42
	var light_x := size.x * 0.33

	var head_box := BoxMesh.new()
	head_box.size = Vector3(size.x * 0.24, size.y * 0.09, 0.08)
	var head_tool := SurfaceTool.new()
	head_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		head_tool.append_from(head_box, 0, Transform3D(Basis(), Vector3(light_x * side, light_y, -size.z * 0.5 + 0.04)))
	head_tool.generate_normals()
	head_tool.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, glow_material(Color("#fff6d8"), 2.2))

	var tail_box := BoxMesh.new()
	tail_box.size = Vector3(size.x * 0.22, size.y * 0.075, 0.08)
	var tail_tool := SurfaceTool.new()
	tail_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		tail_tool.append_from(tail_box, 0, Transform3D(Basis(), Vector3(light_x * side, light_y + size.y * 0.04, size.z * 0.5 - 0.04)))
	tail_tool.generate_normals()
	tail_tool.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, glow_material(Color("#ff3a26"), 2.0))

	var node := MeshInstance3D.new()
	node.mesh = mesh
	return node


# ------------------------------------------------------------- helpers
static func wheel_spin(model: Node3D, key: String) -> Node3D:
	var path := "Wheels/%s/Spin" % key
	if model != null and model.has_node(path):
		return model.get_node(path) as Node3D
	return null


static func wheel_pivot(model: Node3D, key: String) -> Node3D:
	var path := "Wheels/%s" % key
	if model != null and model.has_node(path):
		return model.get_node(path) as Node3D
	return null


static func set_body_color(model: Node3D, color: Color) -> void:
	## Traffic cars recycle hoti hain -- rang badalne ke liye.
	if model == null or not model.has_node("Body"):
		return
	var body := model.get_node("Body") as MeshInstance3D
	var mesh := body.mesh as ArrayMesh
	if mesh == null:
		return
	var mat := mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		var fresh := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		fresh.albedo_color = color
		mesh.surface_set_material(0, fresh)
