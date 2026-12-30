class_name Scenery
extends RefCounted

## ============================================================================
##  Sarak ke aas paas ki har cheez: buildings, darakht, street lights,
##  guard rail, aur khud sarak ka mesh.
##
##  Sab kuch code se banta hai. Texture bhi code se (koi image file nahi).
##
##  Godot ka front-face clockwise hai -- is liye _quad() apne points ko
##  ulta kar ke bhejta hai taake face bahar ki taraf rahe.
## ============================================================================


# ============================================================ mesh helpers
static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
		u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	## p0..p3 bahar se dekhne par counter-clockwise hone chahiyen.
	st.set_uv(u0); st.add_vertex(p0)
	st.set_uv(u2); st.add_vertex(p2)
	st.set_uv(u1); st.add_vertex(p1)

	st.set_uv(u0); st.add_vertex(p0)
	st.set_uv(u3); st.add_vertex(p3)
	st.set_uv(u2); st.add_vertex(p2)


static func _flat_quad(st: SurfaceTool, center: Vector3, half_x: float, half_z: float, uv_scale: Vector2 = Vector2.ONE) -> void:
	## Zameen ke barabar (upar ki taraf dekhta hua) chokor.
	var a := center + Vector3(-half_x, 0, half_z)
	var b := center + Vector3(half_x, 0, half_z)
	var c := center + Vector3(half_x, 0, -half_z)
	var d := center + Vector3(-half_x, 0, -half_z)
	_quad(st, a, b, c, d,
		Vector2(0, 0), Vector2(uv_scale.x, 0), Vector2(uv_scale.x, uv_scale.y), Vector2(0, uv_scale.y))


static func material(color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func glow(color: Color, energy: float = 2.2) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.4
	return mat


# ============================================================== textures
static func noise_texture(rng: RandomNumberGenerator, base: Color, strength: float = 0.08, size: int = 64) -> ImageTexture:
	## Halka sa daana-daana -- sarak ko sapaat lagne se bachata hai.
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var n := rng.randf_range(-strength, strength)
			img.set_pixel(x, y, Color(
				clampf(base.r + n, 0.0, 1.0),
				clampf(base.g + n, 0.0, 1.0),
				clampf(base.b + n, 0.0, 1.0)
			))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func window_material(rng: RandomNumberGenerator, night: bool) -> StandardMaterial3D:
	## Building ki deewar: khirkiyon ka grid. Raat ko kuch khirkiyan jalti hain.
	const TEX := 128
	const CELL := 16

	# Har building ka apna rang -- warna poora shehr bhoora lagta hai.
	const TINTS := [
		Color(1.00, 0.97, 0.92),   # safed / concrete
		Color(0.92, 0.80, 0.66),   # ret jaisa
		Color(0.78, 0.84, 0.95),   # neela sheesha
		Color(0.86, 0.72, 0.66),   # eent
		Color(0.74, 0.86, 0.80),   # halka sabz
		Color(0.84, 0.82, 0.88),   # saleti
	]
	var tint: Color = TINTS[rng.randi() % TINTS.size()]
	var wall_shade := rng.randf_range(0.22, 0.60)
	var wall := Color(tint.r * wall_shade, tint.g * wall_shade, tint.b * wall_shade)
	var dark_glass := Color(wall.r * 0.40, wall.g * 0.46, wall.b * 0.62)
	var lit_glass := Color(1.0, rng.randf_range(0.80, 0.94), rng.randf_range(0.52, 0.70))

	var albedo := Image.create(TEX, TEX, false, Image.FORMAT_RGB8)
	albedo.fill(wall)
	var emit := Image.create(TEX, TEX, false, Image.FORMAT_RGB8)
	emit.fill(Color.BLACK)

	var lit_chance := 0.38 if night else 0.10
	var cells := TEX / CELL
	for row in cells:
		for col in cells:
			var rect := Rect2i(col * CELL + 3, row * CELL + 4, CELL - 6, CELL - 8)
			if rng.randf() < lit_chance:
				albedo.fill_rect(rect, lit_glass)
				emit.fill_rect(rect, lit_glass)
			else:
				albedo.fill_rect(rect, dark_glass)

	# Mipmaps ke baghair door ki khirkiyan jhilmilati hain.
	albedo.generate_mipmaps()
	emit.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.roughness = 0.85
	mat.metallic = 0.0
	mat.emission_enabled = true
	mat.emission_texture = ImageTexture.create_from_image(emit)
	mat.emission = Color.WHITE
	# ZAROORI: Godot ka default ADD hai -- us se poori deewar chamak uthti hai.
	# MULTIPLY se sirf wahi khirkiyan jalti hain jo texture mein roshan hain.
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_energy_multiplier = 2.6 if night else 1.1
	return mat


# ============================================================== buildings
static func building_mesh(size: Vector3, wall: Material, roof: Material, tile: float = 4.0) -> ArrayMesh:
	## Chaar deewarein (khirkiyon wali) + chhat. Neechay ka face nahi chahiye.
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var h := size.y

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ux := size.x / tile
	var uz := size.z / tile
	var uy := size.y / tile

	# saamne (+Z)
	_quad(st,
		Vector3(-hx, 0, hz), Vector3(hx, 0, hz), Vector3(hx, h, hz), Vector3(-hx, h, hz),
		Vector2(0, uy), Vector2(ux, uy), Vector2(ux, 0), Vector2(0, 0))
	# peechay (-Z)
	_quad(st,
		Vector3(hx, 0, -hz), Vector3(-hx, 0, -hz), Vector3(-hx, h, -hz), Vector3(hx, h, -hz),
		Vector2(0, uy), Vector2(ux, uy), Vector2(ux, 0), Vector2(0, 0))
	# daayen (+X)
	_quad(st,
		Vector3(hx, 0, hz), Vector3(hx, 0, -hz), Vector3(hx, h, -hz), Vector3(hx, h, hz),
		Vector2(0, uy), Vector2(uz, uy), Vector2(uz, 0), Vector2(0, 0))
	# baayen (-X)
	_quad(st,
		Vector3(-hx, 0, -hz), Vector3(-hx, 0, hz), Vector3(-hx, h, hz), Vector3(-hx, h, -hz),
		Vector2(0, uy), Vector2(uz, uy), Vector2(uz, 0), Vector2(0, 0))

	st.generate_normals()
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, wall)

	# chhat
	var roof_tool := SurfaceTool.new()
	roof_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_flat_quad(roof_tool, Vector3(0, h, 0), hx, hz)
	# chhat ki munder (parapet)
	var pt := 0.35
	_quad(roof_tool,
		Vector3(-hx, h, hz), Vector3(hx, h, hz), Vector3(hx, h + pt, hz), Vector3(-hx, h + pt, hz),
		Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	_quad(roof_tool,
		Vector3(hx, h, -hz), Vector3(-hx, h, -hz), Vector3(-hx, h + pt, -hz), Vector3(hx, h + pt, -hz),
		Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	roof_tool.generate_normals()
	roof_tool.commit(mesh)
	mesh.surface_set_material(1, roof)

	return mesh


# ================================================================= trees
static func tree_mesh(rng: RandomNumberGenerator, bark: Material, leaf: Material) -> ArrayMesh:
	var height := rng.randf_range(4.5, 8.5)
	var trunk_h := height * rng.randf_range(0.32, 0.45)
	var trunk_r := height * 0.035

	var trunk_src := CylinderMesh.new()
	trunk_src.top_radius = trunk_r * 0.8
	trunk_src.bottom_radius = trunk_r
	trunk_src.height = trunk_h
	trunk_src.radial_segments = 6
	trunk_src.rings = 1

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(trunk_src, 0, Transform3D(Basis(), Vector3(0, trunk_h * 0.5, 0)))
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, bark)

	# Patton ke 2-3 goley
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := rng.randi_range(2, 3)
	for i in blobs:
		var r := height * rng.randf_range(0.17, 0.26)
		var sphere := SphereMesh.new()
		sphere.radius = r
		sphere.height = r * rng.randf_range(1.9, 2.5)
		sphere.radial_segments = 7
		sphere.rings = 4
		var offset := Vector3(
			rng.randf_range(-0.6, 0.6) * r,
			trunk_h + height * (0.18 + 0.16 * float(i)),
			rng.randf_range(-0.6, 0.6) * r
		)
		leaves.append_from(sphere, 0, Transform3D(Basis(), offset))
	leaves.generate_normals()
	leaves.commit(mesh)
	mesh.surface_set_material(1, leaf)

	return mesh


# ========================================================== street light
static func streetlight_mesh(metal: Material, lamp: Material, height: float = 8.0, arm: float = 2.6) -> ArrayMesh:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.11
	pole.bottom_radius = 0.16
	pole.height = height
	pole.radial_segments = 6
	pole.rings = 1

	var arm_mesh := CylinderMesh.new()
	arm_mesh.top_radius = 0.08
	arm_mesh.bottom_radius = 0.08
	arm_mesh.height = arm
	arm_mesh.radial_segments = 6
	arm_mesh.rings = 1

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(pole, 0, Transform3D(Basis(), Vector3(0, height * 0.5, 0)))
	# bazoo sarak ki taraf (+X)
	var arm_basis := Basis(Vector3(0, 0, 1), deg_to_rad(-90.0))
	st.append_from(arm_mesh, 0, Transform3D(arm_basis, Vector3(arm * 0.5, height - 0.25, 0)))
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, metal)

	var head := BoxMesh.new()
	head.size = Vector3(0.9, 0.2, 0.42)
	var lamp_tool := SurfaceTool.new()
	lamp_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	lamp_tool.append_from(head, 0, Transform3D(Basis(), Vector3(arm - 0.1, height - 0.45, 0)))
	lamp_tool.generate_normals()
	lamp_tool.commit(mesh)
	mesh.surface_set_material(1, lamp)

	return mesh


# ============================================================= guard rail
static func guardrail_mesh(length: float, mat: Material) -> ArrayMesh:
	## Ek chunk ke barabar lamba rail + thore thore faasle par khambay.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var beam := BoxMesh.new()
	beam.size = Vector3(0.12, 0.34, length)
	st.append_from(beam, 0, Transform3D(Basis(), Vector3(0, 0.78, 0)))
	var beam2 := BoxMesh.new()
	beam2.size = Vector3(0.12, 0.22, length)
	st.append_from(beam2, 0, Transform3D(Basis(), Vector3(0, 0.40, 0)))

	var post := BoxMesh.new()
	post.size = Vector3(0.16, 0.95, 0.16)
	var count := int(length / 5.0)
	for i in count:
		var z := -length * 0.5 + (float(i) + 0.5) * (length / float(count))
		st.append_from(post, 0, Transform3D(Basis(), Vector3(0, 0.475, z)))

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


# ================================================================== road
static func road_mesh(length: float, road_w: float, shoulder: float, verge: float,
		asphalt: Material, shoulder_mat: Material, ground_mat: Material) -> ArrayMesh:
	var hl := length * 0.5
	var r := road_w * 0.5

	# ---- asphalt
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_flat_quad(st, Vector3(0, 0.02, 0), r, hl, Vector2(road_w / 6.0, length / 6.0))
	st.generate_normals()
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, asphalt)

	# ---- kinare (shoulder)
	var sh := SurfaceTool.new()
	sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		_flat_quad(sh, Vector3(side * (r + shoulder * 0.5), 0.015, 0), shoulder * 0.5, hl,
			Vector2(shoulder / 4.0, length / 4.0))
	sh.generate_normals()
	sh.commit(mesh)
	mesh.surface_set_material(1, shoulder_mat)

	# ---- aas paas ki zameen
	var gr := SurfaceTool.new()
	gr.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		_flat_quad(gr, Vector3(side * (r + shoulder + verge * 0.5), 0.0, 0), verge * 0.5, hl,
			Vector2(verge / 8.0, length / 8.0))
	gr.generate_normals()
	gr.commit(mesh)
	mesh.surface_set_material(2, ground_mat)

	return mesh


static func lane_mesh(length: float, lanes: int, lane_w: float, divider_at: Array,
		dash_mat: Material, solid_mat: Material) -> ArrayMesh:
	## Beech ki tooti hui lakeerein + kinaron ki thos lakeerein.
	## divider_at: jin lane-borders par thos (solid) lakeer chahiye.
	var hl := length * 0.5
	var road_w := float(lanes) * lane_w
	var dash_len := 3.0
	var gap := 6.0
	var line_w := 0.16

	var dashes := SurfaceTool.new()
	dashes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solids := SurfaceTool.new()
	solids.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_solid := false

	for i in range(lanes + 1):
		var x := -road_w * 0.5 + float(i) * lane_w
		var is_edge := i == 0 or i == lanes
		var is_solid: bool = is_edge or divider_at.has(i)

		if is_solid:
			has_solid = true
			_flat_quad(solids, Vector3(x, 0.035, 0), line_w, hl)
		else:
			var step := dash_len + gap
			var count := int(length / step)
			for d in count:
				var z := -hl + float(d) * step + dash_len * 0.5
				_flat_quad(dashes, Vector3(x, 0.035, z), line_w * 0.85, dash_len * 0.5)

	dashes.generate_normals()
	var mesh: ArrayMesh = dashes.commit()
	mesh.surface_set_material(0, dash_mat)

	if has_solid:
		solids.generate_normals()
		solids.commit(mesh)
		mesh.surface_set_material(1, solid_mat)

	return mesh
