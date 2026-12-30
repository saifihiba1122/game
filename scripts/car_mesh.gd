class_name CarMesh
extends RefCounted

## ============================================================================
##  Gaari ki body ka ASLI 3D mesh -- box nahi.
##
##  Tareeqa (loft): gaari ki lambai ke sath kai "slices" (cross-sections)
##  banate hain, phir un slices ko aapas mein jor kar ek smooth surface
##  bana dete hain. Bilkul usi tarah jaise asli car design hoti hai.
##
##  Har slice: [t, w_body, w_roof, y_bot, y_belt, y_top]
##     t       -> 0.0 = naak (front), 1.0 = dum (rear)
##     w_body  -> belt line par aadhi chaurai (sab se chaura hissa)
##     w_roof  -> chhat par aadhi chaurai (cabin patli hoti hai)
##     y_bot   -> body ka neechla kinara
##     y_belt  -> khirkiyon ke neechay wali lakeer
##     y_top   -> chhat / sab se ooncha point
##
##  "seg" array batata hai ke do slices ke darmiyan wala hissa kya hai:
##     0 = sirf paint
##     1 = side khirkiyan (belt se oopar, baghal wale faces)
##     2 = side khirkiyan + oopar wala sheesha (windshield / rear glass)
## ============================================================================

const RING := 16            # har slice mein points (mirror ke baad)
const SIDE_SEGMENTS := [4, 5, 10, 11]    # baghal ki khirkiyan
const TOP_SEGMENTS := [6, 7, 8, 9]       # windshield / rear glass


static var PROFILES := {
	"sedan": {
		"slices": [
			[0.00, 0.60, 0.50, 0.30, 0.56, 0.64],
			[0.05, 0.80, 0.68, 0.22, 0.58, 0.70],
			[0.14, 0.92, 0.78, 0.19, 0.62, 0.76],
			[0.26, 0.96, 0.84, 0.18, 0.66, 0.82],
			[0.34, 0.97, 0.80, 0.18, 0.68, 0.92],
			[0.42, 0.96, 0.74, 0.18, 0.70, 1.22],
			[0.56, 0.95, 0.73, 0.18, 0.70, 1.26],
			[0.66, 0.95, 0.74, 0.18, 0.70, 1.22],
			[0.76, 0.96, 0.82, 0.18, 0.68, 0.94],
			[0.88, 0.94, 0.84, 0.20, 0.64, 0.88],
			[1.00, 0.72, 0.62, 0.28, 0.58, 0.80],
		],
		"seg": [0, 0, 0, 0, 2, 1, 1, 2, 0, 0],
		"wheels": {"front_t": 0.17, "rear_t": 0.83, "radius": 0.235, "width": 0.13, "track": 0.84},
	},
	"sports": {
		"slices": [
			[0.00, 0.66, 0.56, 0.22, 0.40, 0.46],
			[0.06, 0.88, 0.76, 0.16, 0.42, 0.50],
			[0.16, 0.97, 0.86, 0.14, 0.46, 0.56],
			[0.30, 1.00, 0.88, 0.14, 0.50, 0.62],
			[0.38, 1.00, 0.78, 0.14, 0.52, 0.86],
			[0.50, 0.98, 0.70, 0.14, 0.54, 1.00],
			[0.62, 0.98, 0.72, 0.14, 0.54, 0.98],
			[0.74, 0.99, 0.84, 0.14, 0.52, 0.76],
			[0.88, 1.00, 0.90, 0.16, 0.48, 0.66],
			[1.00, 0.80, 0.70, 0.22, 0.44, 0.60],
		],
		"seg": [0, 0, 0, 2, 1, 1, 2, 0, 0],
		"wheels": {"front_t": 0.18, "rear_t": 0.82, "radius": 0.30, "width": 0.16, "track": 0.90},
	},
	"hatch": {
		"slices": [
			[0.00, 0.60, 0.52, 0.28, 0.58, 0.68],
			[0.05, 0.82, 0.72, 0.21, 0.62, 0.76],
			[0.15, 0.94, 0.82, 0.18, 0.66, 0.84],
			[0.26, 0.98, 0.86, 0.18, 0.70, 0.92],
			[0.33, 0.99, 0.80, 0.18, 0.72, 1.08],
			[0.42, 0.98, 0.76, 0.18, 0.74, 1.34],
			[0.62, 0.97, 0.76, 0.18, 0.74, 1.36],
			[0.80, 0.97, 0.78, 0.18, 0.72, 1.26],
			[0.92, 0.96, 0.84, 0.19, 0.68, 1.06],
			[1.00, 0.76, 0.66, 0.24, 0.62, 0.92],
		],
		"seg": [0, 0, 0, 0, 2, 1, 1, 2, 0],
		"wheels": {"front_t": 0.17, "rear_t": 0.84, "radius": 0.24, "width": 0.13, "track": 0.84},
	},
	"suv": {
		"slices": [
			[0.00, 0.64, 0.56, 0.26, 0.62, 0.78],
			[0.05, 0.86, 0.76, 0.20, 0.66, 0.86],
			[0.14, 0.96, 0.86, 0.18, 0.72, 0.94],
			[0.24, 0.99, 0.90, 0.17, 0.78, 1.00],
			[0.32, 1.00, 0.86, 0.17, 0.82, 1.14],
			[0.40, 0.99, 0.84, 0.17, 0.84, 1.46],
			[0.60, 0.98, 0.84, 0.17, 0.84, 1.50],
			[0.76, 0.98, 0.84, 0.17, 0.84, 1.48],
			[0.88, 0.98, 0.86, 0.18, 0.80, 1.40],
			[0.96, 0.92, 0.82, 0.20, 0.74, 1.24],
			[1.00, 0.76, 0.68, 0.24, 0.70, 1.06],
		],
		"seg": [0, 0, 0, 0, 2, 1, 1, 1, 2, 0],
		"wheels": {"front_t": 0.18, "rear_t": 0.83, "radius": 0.245, "width": 0.14, "track": 0.86},
	},
	"pickup": {
		"slices": [
			[0.00, 0.64, 0.56, 0.26, 0.60, 0.74],
			[0.06, 0.88, 0.78, 0.20, 0.64, 0.82],
			[0.16, 0.98, 0.88, 0.18, 0.70, 0.92],
			[0.26, 1.00, 0.88, 0.18, 0.76, 1.00],
			[0.34, 1.00, 0.84, 0.18, 0.80, 1.20],
			[0.42, 0.99, 0.82, 0.18, 0.82, 1.42],
			[0.56, 0.99, 0.82, 0.18, 0.82, 1.44],
			[0.63, 0.99, 0.86, 0.18, 0.82, 1.28],
			[0.67, 1.00, 0.97, 0.18, 0.90, 0.98],
			[0.95, 1.00, 0.97, 0.18, 0.90, 0.98],
			[1.00, 0.84, 0.80, 0.22, 0.86, 0.94],
		],
		"seg": [0, 0, 0, 0, 2, 1, 2, 0, 0, 0],
		"wheels": {"front_t": 0.19, "rear_t": 0.80, "radius": 0.245, "width": 0.15, "track": 0.88},
	},
	"van": {
		"slices": [
			[0.00, 0.66, 0.58, 0.26, 0.70, 0.86],
			[0.06, 0.88, 0.80, 0.20, 0.76, 1.00],
			[0.14, 0.97, 0.90, 0.18, 0.84, 1.34],
			[0.22, 0.99, 0.92, 0.17, 0.90, 1.66],
			[0.40, 1.00, 0.94, 0.17, 0.92, 1.74],
			[0.70, 1.00, 0.94, 0.17, 0.92, 1.74],
			[0.90, 0.99, 0.92, 0.18, 0.90, 1.70],
			[0.97, 0.95, 0.88, 0.20, 0.86, 1.60],
			[1.00, 0.80, 0.74, 0.24, 0.80, 1.44],
		],
		"seg": [0, 2, 1, 1, 0, 0, 0, 0],
		"wheels": {"front_t": 0.16, "rear_t": 0.82, "radius": 0.21, "width": 0.13, "track": 0.86},
	},
	"bus": {
		"slices": [
			[0.00, 0.70, 0.64, 0.30, 0.90, 1.20],
			[0.04, 0.92, 0.88, 0.24, 1.00, 1.70],
			[0.10, 1.00, 0.96, 0.22, 1.10, 2.10],
			[0.30, 1.00, 0.96, 0.22, 1.12, 2.16],
			[0.70, 1.00, 0.96, 0.22, 1.12, 2.16],
			[0.92, 1.00, 0.96, 0.22, 1.10, 2.12],
			[0.98, 0.94, 0.90, 0.24, 1.04, 2.00],
			[1.00, 0.82, 0.78, 0.28, 0.98, 1.84],
		],
		"seg": [0, 2, 1, 1, 1, 2, 0],
		"wheels": {"front_t": 0.12, "rear_t": 0.80, "radius": 0.155, "width": 0.10, "track": 0.88},
	},
}


static func profile_names() -> Array:
	return PROFILES.keys()


static func profile(name: String) -> Dictionary:
	if PROFILES.has(name):
		return PROFILES[name]
	return PROFILES["sedan"]


## Kisi bhi t par gaari ki oonchai (meters) -- spoiler/detail rakhne ke liye.
static func height_at(profile_name: String, size: Vector3, t: float) -> float:
	var slices: Array = profile(profile_name)["slices"]
	var max_y := 0.0
	for s in slices:
		max_y = maxf(max_y, float(s[5]))
	if max_y <= 0.0:
		max_y = 1.0

	for i in range(slices.size() - 1):
		var t0 := float(slices[i][0])
		var t1 := float(slices[i + 1][0])
		if t >= t0 and t <= t1 and t1 > t0:
			var f := (t - t0) / (t1 - t0)
			var y := lerpf(float(slices[i][5]), float(slices[i + 1][5]), f)
			return y / max_y * size.y
	return float(slices[slices.size() - 1][5]) / max_y * size.y


## Pahiye ki jagah/naap (meters mein), gaari ke size ke hisaab se.
static func wheel_spec(name: String, size: Vector3) -> Dictionary:
	var w: Dictionary = profile(name)["wheels"]
	return {
		"front_z": (float(w["front_t"]) - 0.5) * size.z,
		"rear_z": (float(w["rear_t"]) - 0.5) * size.z,
		"radius": float(w["radius"]) * size.y,
		"width": float(w["width"]) * size.x,
		"x": float(w["track"]) * size.x * 0.5,
	}


# ---------------------------------------------------------------- ek slice
static func _ring_points(w_body: float, w_roof: float, y_bot: float, y_belt: float, y_top: float) -> Array:
	## Bottom-center se shuru, daen taraf oopar, chhat tak -- phir mirror.
	## Index 4 = belt, 6 = khirki ka oopar, 7-8 = chhat.
	var half: Array = [
		Vector2(0.0, y_bot),
		Vector2(w_body * 0.52, y_bot * 0.96),
		Vector2(w_body * 0.88, lerpf(y_bot, y_belt, 0.24)),
		Vector2(w_body * 0.99, lerpf(y_bot, y_belt, 0.64)),
		Vector2(w_body, y_belt),
		Vector2(lerpf(w_body, w_roof, 0.55), lerpf(y_belt, y_top, 0.50)),
		Vector2(w_roof, lerpf(y_belt, y_top, 0.90)),
		Vector2(w_roof * 0.64, y_top),
		Vector2(0.0, y_top),
	]
	var ring: Array = half.duplicate()
	for i in range(half.size() - 2, 0, -1):
		var p: Vector2 = half[i]
		ring.append(Vector2(-p.x, p.y))
	return ring   # 16 points, band (closed) loop


# ------------------------------------------------------------- poora mesh
static func build_body(profile_name: String, size: Vector3, paint: Material, glass: Material) -> ArrayMesh:
	var data: Dictionary = profile(profile_name)
	var slices: Array = data["slices"]
	var seg: Array = data["seg"]

	# Normalize: chaurai aur oonchai 0..1 par, phir size se multiply.
	var max_w := 0.0
	var max_y := 0.0
	for s in slices:
		max_w = maxf(max_w, maxf(float(s[1]), float(s[2])))
		max_y = maxf(max_y, float(s[5]))
	if max_w <= 0.0:
		max_w = 1.0
	if max_y <= 0.0:
		max_y = 1.0

	var half_w := size.x * 0.5
	var rings: Array = []
	var belts: Array = []
	var ts: Array = []

	for s in slices:
		var t := float(s[0])
		var wb := float(s[1]) / max_w * half_w
		var wr := float(s[2]) / max_w * half_w
		var yb := float(s[3]) / max_y * size.y
		var ybelt := float(s[4]) / max_y * size.y
		var yt := float(s[5]) / max_y * size.y
		var z := (t - 0.5) * size.z

		var ring3d: Array = []
		for p in _ring_points(wb, wr, yb, ybelt, yt):
			ring3d.append(Vector3(p.x, p.y, z))
		rings.append(ring3d)
		belts.append(ybelt)
		ts.append(t)

	var paint_tool := SurfaceTool.new()
	paint_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	paint_tool.set_smooth_group(0)

	var glass_tool := SurfaceTool.new()
	glass_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass_tool.set_smooth_group(0)

	var has_glass := false

	# ---- lambai ke sath quads
	for i in range(rings.size() - 1):
		var ring_a: Array = rings[i]
		var ring_b: Array = rings[i + 1]
		var belt := (float(belts[i]) + float(belts[i + 1])) * 0.5
		var kind: int = int(seg[i]) if i < seg.size() else 0
		var v_a := float(ts[i])
		var v_b := float(ts[i + 1])

		for j in RING:
			var k := (j + 1) % RING
			var a: Vector3 = ring_a[j]
			var b: Vector3 = ring_b[j]
			var c: Vector3 = ring_b[k]
			var d: Vector3 = ring_a[k]

			var avg_y := (a.y + b.y + c.y + d.y) * 0.25
			var is_glass := false
			if kind > 0 and avg_y > belt * 1.005:
				if SIDE_SEGMENTS.has(j):
					is_glass = true
				elif kind == 2 and TOP_SEGMENTS.has(j):
					is_glass = true
			if is_glass:
				has_glass = true

			var tool: SurfaceTool = glass_tool if is_glass else paint_tool
			var u0 := float(j) / float(RING)
			var u1 := float(j + 1) / float(RING)

			# Godot clockwise winding -> ye tarteeb bahar ki taraf face deti hai.
			_tri(tool, a, b, c, Vector2(u0, v_a), Vector2(u0, v_b), Vector2(u1, v_b))
			_tri(tool, a, c, d, Vector2(u0, v_a), Vector2(u1, v_b), Vector2(u1, v_a))

	# ---- aagay aur peechay ke dhakkan (caps)
	_cap(paint_tool, rings[0], true)
	_cap(paint_tool, rings[rings.size() - 1], false)

	paint_tool.generate_normals()
	paint_tool.generate_tangents()
	var mesh: ArrayMesh = paint_tool.commit()
	mesh.surface_set_material(0, paint)

	if has_glass:
		glass_tool.generate_normals()
		glass_tool.generate_tangents()
		glass_tool.commit(mesh)
		mesh.surface_set_material(1, glass)

	return mesh


static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	tool.set_uv(ua)
	tool.add_vertex(a)
	tool.set_uv(ub)
	tool.add_vertex(b)
	tool.set_uv(uc)
	tool.add_vertex(c)


static func _cap(tool: SurfaceTool, ring: Array, is_front: bool) -> void:
	var center := Vector3.ZERO
	for p in ring:
		center += p
	center /= float(ring.size())

	for j in RING:
		var k := (j + 1) % RING
		var a: Vector3 = ring[j]
		var b: Vector3 = ring[k]
		if is_front:
			_tri(tool, center, a, b, Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0))
		else:
			_tri(tool, center, b, a, Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0))
