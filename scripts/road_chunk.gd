class_name RoadChunk
extends Node3D

## ============================================================================
##  Sarak ka ek tukra (chunk). Game mein aise kai tukray hote hain jo
##  recycle hote rehte hain -- gaari aagay barhti hai, peechay chhoota hua
##  tukra uthaa kar sab se aagay laga diya jata hai. Is tarah sarak
##  kabhi khatam nahi hoti, aur memory bhi thori si lagti hai.
##
##  Assets (mesh/material) sab chunks mein SHARE hote hain -- is liye
##  bananay ka kharch sirf ek dafa.
## ============================================================================

const BUILDINGS_PER_SIDE := 4
const TREES_PER_SIDE := 7
const LIGHTS_PER_SIDE := 3

var length: float = 120.0

var _buildings: Array[MeshInstance3D] = []
var _trees: MultiMeshInstance3D
var _lights: MultiMeshInstance3D
var _assets: Dictionary


func setup(assets: Dictionary, chunk_length: float, rng: RandomNumberGenerator) -> void:
	_assets = assets
	length = chunk_length

	# ---- sarak, lakeerein, railing (har chunk mein ek jaisi -- mesh share)
	var road := MeshInstance3D.new()
	road.mesh = assets["road_mesh"]
	add_child(road)

	var lanes := MeshInstance3D.new()
	lanes.mesh = assets["lane_mesh"]
	add_child(lanes)

	var rail_x: float = assets["rail_x"]
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.mesh = assets["rail_mesh"]
		rail.position = Vector3(side * rail_x, 0, 0)
		add_child(rail)

	# ---- buildings (har side par chand)
	for side in [-1.0, 1.0]:
		for i in BUILDINGS_PER_SIDE:
			var node := MeshInstance3D.new()
			add_child(node)
			_buildings.append(node)

	# ---- darakht aur lights: MultiMesh -- ek hi draw call
	_trees = MultiMeshInstance3D.new()
	var tree_mm := MultiMesh.new()
	tree_mm.transform_format = MultiMesh.TRANSFORM_3D
	tree_mm.mesh = assets["tree_mesh"]
	tree_mm.instance_count = TREES_PER_SIDE * 2
	_trees.multimesh = tree_mm
	add_child(_trees)

	_lights = MultiMeshInstance3D.new()
	var light_mm := MultiMesh.new()
	light_mm.transform_format = MultiMesh.TRANSFORM_3D
	light_mm.mesh = assets["light_mesh"]
	light_mm.instance_count = LIGHTS_PER_SIDE * 2
	_lights.multimesh = light_mm
	add_child(_lights)

	randomize_scenery(rng)


# -------------------------------------------------------------------------
func randomize_scenery(rng: RandomNumberGenerator) -> void:
	## Jab chunk recycle ho to manzar naya kar do -- warna dohraav nazar aata hai.
	var hl := length * 0.5
	var building_meshes: Array = _assets["building_meshes"]
	var near_x: float = _assets["scenery_x"]

	var index := 0
	for side in [-1.0, 1.0]:
		for i in BUILDINGS_PER_SIDE:
			var node := _buildings[index]
			index += 1
			var mesh: ArrayMesh = building_meshes[rng.randi() % building_meshes.size()]
			node.mesh = mesh
			var slot := (float(i) + rng.randf_range(0.15, 0.85)) / float(BUILDINGS_PER_SIDE)
			node.position = Vector3(
				side * (near_x + rng.randf_range(10.0, 30.0)),
				0.0,
				-hl + slot * length
			)
			node.rotation.y = rng.randf_range(-0.12, 0.12) + (0.0 if side > 0.0 else PI)

	# ---- darakht
	var tree_mm := _trees.multimesh
	var t := 0
	for side in [-1.0, 1.0]:
		for i in TREES_PER_SIDE:
			var slot := (float(i) + rng.randf_range(0.1, 0.9)) / float(TREES_PER_SIDE)
			var pos := Vector3(
				side * (near_x - rng.randf_range(1.0, 7.0)),
				0.0,
				-hl + slot * length
			)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
				Vector3.ONE * rng.randf_range(0.75, 1.25)
			)
			tree_mm.set_instance_transform(t, Transform3D(basis, pos))
			t += 1

	# ---- street lights
	var light_mm := _lights.multimesh
	var l := 0
	for side in [-1.0, 1.0]:
		for i in LIGHTS_PER_SIDE:
			var z := -hl + (float(i) + 0.5) * (length / float(LIGHTS_PER_SIDE))
			var pos := Vector3(side * _assets["light_x"], 0.0, z)
			# bazoo hamesha sarak ki taraf mure (mesh ka arm +X ki taraf hai)
			var yaw := PI if side > 0.0 else 0.0
			light_mm.set_instance_transform(l, Transform3D(Basis(Vector3.UP, yaw), pos))
			l += 1
