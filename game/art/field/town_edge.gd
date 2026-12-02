extends RefCounted

# X increases toward the water in every harbor's local coordinate frame.
# Store a landward limit along the frontage. Build from the same survey as
# the streets, doors and piers, so changing a town also updates the limit.
const STEP := 8.0
const CLEARANCE := 6.0
const SIDE_SLOPE := 0.80
static var ports := {}
var first_bin: int
var limits := PackedFloat32Array()
var town_min_z: float
var town_max_z: float

static func for_port(id: int, plan: Dictionary):
	if not ports.has(id):
		var edge = new()
		edge.build(plan)
		ports[id] = edge
	return ports[id]

func build(plan: Dictionary):
	var points: Array[Vector3] = [] # local X, local Z, lateral clearance
	town_min_z = -58.
	town_max_z = 58.
	for road in plan.roads:
		for point in road[3]:
			var margin := float(road[1])*0.5 + CLEARANCE
			points.append(Vector3(point[0]-margin, point[1], margin))
	for b in plan.buildings:
		# Survey dimensions already include building scale.
		var angle := float(b[3])
		for sx in [-0.5, 0.5]:
			for sz in [-0.5, 0.5]:
				var corner := Vector2(b[10], b[11]) + Vector2(b[8]*sx,b[9]*sz).rotated(angle)
				points.append(Vector3(corner.x-CLEARANCE, corner.y, CLEARANCE))
	for m in plan.markers:
		var at := Vector2(m[2], m[3])
		if at.length() >= 1300.: continue
		var radius := maxf(float(m[5]),17.) + CLEARANCE
		points.append(Vector3(at.x-radius, at.y, radius))
	for point in points:
		town_min_z = minf(town_min_z, point.y-point.z)
		town_max_z = maxf(town_max_z, point.y+point.z)
	first_bin = floori(town_min_z/STEP)-5
	var last_bin := ceili(town_max_z/STEP)+5
	limits.resize(last_bin-first_bin+1)
	limits.fill(-float(plan.L)-16.)
	for point in points:
		var start := floori((point.y-point.z)/STEP) - first_bin
		var end := ceili((point.y+point.z)/STEP) - first_bin
		for k in range(start,end+1):
			limits[k] = minf(limits[k],point.x)
	for k in range(1,limits.size()):
		limits[k] = minf(limits[k],limits[k-1]+STEP*SIDE_SLOPE)
	for k in range(limits.size()-2,-1,-1):
		limits[k] = minf(limits[k],limits[k+1]+STEP*SIDE_SLOPE)

func limit_at(z: float) -> float:
	var bin := clampf(z/STEP - first_bin,0.,limits.size()-1.)
	var i := floori(bin)
	return lerpf(limits[i], limits[mini(i+1,limits.size()-1)],bin-i)

func inland(p: Vector2) -> bool:
	return p.x < limit_at(p.y)

func scenery(p: Vector2) -> bool:
	# Separate the inland backdrop from vegetation on other navigable banks.
	return p.y >= town_min_z-32. and p.y <= town_max_z+32. and inland(p)
