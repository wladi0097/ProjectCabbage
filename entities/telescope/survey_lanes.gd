class_name SurveyLanes
extends MeshInstance3D
## THE SURVEY's lane ink on a lane tier (GALAXY's `Lanes`): one thin flat ribbon per lane between the
## board bodies beside it (its parent's Planets with an index), drawn once from their authored `lanes`
## as a generated mesh, a little under the discs so they cover the ends. The ink itself is the scene's
## material. The board's lanes are dotted (`dotted`: `strips` under the survey_lane_dots shader, fine dots a
## constant few pixels big at any zoom), so the solid route preview SurveyInput draws with `ribbons`, and the
## standing routes' `arrows`, stand out.

## Ribbon width and its height under the bodies' centres (scene units).
const WIDTH := 0.16
const DROP := -0.3
@export var dotted := true


func _ready() -> void:
	var bodies: Array[Planet] = []
	for node in get_parent().get_children():
		if node is Planet and (node as Planet).index >= 0:
			bodies.append(node as Planet)
	bodies.sort_custom(func(a: Planet, b: Planet) -> bool: return a.index < b.index)
	var points := PackedVector3Array()
	var lanes: Array = []
	for planet in bodies:
		points.append(spot(planet) + Vector3(0.0, DROP, 0.0))
		lanes.append(planet.lanes)
	mesh = strips(points, pairs(lanes)) if dotted else ribbons(points, pairs(lanes), WIDTH)


## Where `planet`'s globe sits in its parent's space, from its authored orbit (no _ready needed).
static func spot(planet: Planet) -> Vector3:
	return planet.position + planet.transform.basis * Vector3(planet.distance, 0.0, 0.0)


## Each lane once (i < j), whether one end lists it or both.
static func pairs(lanes: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in lanes.size():
		for j: int in lanes[i]:
			var pair := Vector2i(mini(i, j), maxi(i, j))
			if i != j and not out.has(pair):
				out.append(pair)
	return out


## One flat ribbon `width` wide per pair, from points[pair.x] to points[pair.y] (null with no pairs).
static func ribbons(points: PackedVector3Array, lanes: Array[Vector2i], width: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	for pair in lanes:
		var a := points[pair.x]
		var b := points[pair.y]
		var side := (b - a).cross(Vector3.UP).normalized() * width / 2.0
		verts.append_array([a - side, b - side, b + side, a - side, b + side, a + side])
	if verts.is_empty():
		return null
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## One zero-width strip per pair for the survey_lane_dots shader to widen and dot on screen: NORMAL is the
## level side, UV.x the distance from points[pair.x] (scene units), UV.y -1 / +1 the edge, UV2.x the lane's
## length (null with none).
static func strips(points: PackedVector3Array, lanes: Array[Vector2i]) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var lengths := PackedVector2Array()
	for pair in lanes:
		var a := points[pair.x]
		var b := points[pair.y]
		var side := (b - a).cross(Vector3.UP).normalized()
		var length := a.distance_to(b)
		verts.append_array([a, b, b, a, b, a])
		uvs.append_array([Vector2(0, -1), Vector2(length, -1), Vector2(length, 1), Vector2(0, -1), Vector2(length, 1), Vector2(0, 1)])
		for k in 6:
			normals.append(side)
			lengths.append(Vector2(length, 0.0))
	if verts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = lengths
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## One flat arrow per pair of points (from, to) in `ends`: a shaft `width` wide up to an arrowhead `tip`
## long and `tip_width` wide whose point rests on `to` (the drag line's shape, laid flat; null with none).
## UV.x runs 0 at `from` to 1 at the point, UV.y is the distance from `from` in shaft widths (the
## survey_route shader's flow); `lights` (one per arrow, optional) goes into UV2 (SurveyInput.route_light).
static func arrows(ends: PackedVector3Array, width: float, tip: float, tip_width: float,
		lights := PackedVector2Array()) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	for k in range(0, ends.size() - 1, 2):
		var a := ends[k]
		var b := ends[k + 1]
		var length := a.distance_to(b)
		if length < 0.001:
			continue
		var along := (b - a) / length
		var side := along.cross(Vector3.UP).normalized()
		var head := minf(tip, length)
		var base := b - along * head
		var u := 1.0 - head / length
		var w := side * width / 2.0
		verts.append_array([a - w, base - w, base + w, a - w, base + w, a + w])
		var t := side * tip_width / 2.0
		verts.append_array([base - t, b, base + t])
		for v in [0.0, u, u, 0.0, u, 0.0, u, 1.0, u]:
			uvs.append(Vector2(v, v * length / width))
		var light := lights[k >> 1] if k >> 1 < lights.size() else Vector2.ZERO
		for n in 9:
			uv2s.append(light)
	if verts.is_empty():
		return null
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
