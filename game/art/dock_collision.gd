extends RefCounted

const OUTLINES = preload("res://data/hull_outlines.json")
const FENDER:= 0.28
var hull:= PackedVector2Array()
var reach:= 0.0
var port_side:= 0.0
var starboard_side:= 0.0

func select_hull(kind: int):
	hull.clear()
	reach = 0.0
	port_side = 0.0
	starboard_side = 0.0
	for point in OUTLINES.data[kind]:
		var v:= Vector2(point[0], point[1])
		if kind==2:v.x=preload("res://art/ketch/beam.gd").outward(v.x)
		hull.append(v)
		reach = maxf(reach, v.length())
		port_side = maxf(port_side, - v.x)
		starboard_side = maxf(starboard_side, v.x)

static func obstacle(center: Vector2, size: Vector2, axis_angle:= 0.0) -> Dictionary:
	var half:= size * 0.5 + Vector2.ONE * FENDER
	var corners:= PackedVector2Array()
	var bounds:= Rect2(center, Vector2.ZERO)
	for sign_v in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var v: Vector2 = center + (half * sign_v).rotated(axis_angle)
		corners.append(v)
		bounds = bounds.expand(v)
	return {"points": corners, "bounds": bounds, "axis": Vector2.from_angle(axis_angle)}

func hull_at(center: Vector2, angle: float) -> PackedVector2Array:
	return Transform2D(angle, center) * hull

func sweep(harbor, from: Vector2, from_angle: float, to: Vector2, to_angle: float) -> Dictionary:
	var end_area:= Rect2(from, Vector2.ZERO).expand(to).grow(reach + 1.0)
	if not end_area.intersects(harbor.dock_bounds): return {}
	var candidates: Array[Dictionary] = []
	for shape in harbor.dock_shapes:
		if end_area.intersects(shape.bounds): candidates.append(shape)
	if candidates.is_empty(): return {}
	var yaw:= angle_difference(from_angle, to_angle)


	var steps:= maxi(1, ceili(absf(yaw) / deg_to_rad(5.0)))
	var margin:= reach * (1.0 - cos(yaw / (2.0 * steps)))
	var start:= hull_at(from, from_angle)
	for i in range(1, steps + 1):
		var f:= float(i) / steps
		var finish:= hull_at(from.lerp(to, f), from_angle + yaw * f)
		var joined:= start + finish
		var swept:= Geometry2D.convex_hull(joined)
		var area:= Rect2(swept[0], Vector2.ZERO)
		for point in swept: area = area.expand(point)
		area = area.grow(margin)
		for shape in candidates:
			if area.intersects(shape.bounds, true) and overlaps(swept, shape.points, margin): return shape
		start = finish
	return {}

static func overlaps(a: PackedVector2Array, b: PackedVector2Array, margin: float) -> bool:
	for polygon in [b, a]:
		for i in polygon.size():
			var edge: Vector2 = polygon[(i + 1) % polygon.size()] - polygon[i]
			if edge.length_squared() < 1e-06: continue
			var axis:= edge.orthogonal().normalized()
			var amin:= INF
			var amax:= - INF
			var bmin:= INF
			var bmax:= - INF
			for pt in a:
				var projection:= pt.dot(axis)
				amin = minf(amin, projection)
				amax = maxf(amax, projection)
			for pt in b:
				var projection:= pt.dot(axis)
				bmin = minf(bmin, projection)
				bmax = maxf(bmax, projection)
			if amax + margin < bmin or bmax + margin < amin: return false
	return true
