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

var street_bins:Dictionary={}
var approaches:Array=[]
var building_bins:Dictionary={}

func index_lane(a:Vector2,b:Vector2,r:float):
	var box:=Rect2(a,Vector2.ZERO).expand(b).grow(r+16.)
	var lo:=Vector2i((box.position/24.).floor())
	var hi:=Vector2i((box.end/24.).floor())
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,y)
			if not street_bins.has(key):street_bins[key]=[]
			street_bins[key].append([a,b,r])

func paved(p:Vector2,margin:float)->bool:
	for seg in street_bins.get(Vector2i((p/24.).floor()),[]):
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,seg[0],seg[1]))<float(seg[2])+margin:return true
	return false

func clear_of_frontages(p:Vector2,radius:float)->bool:
	if paved(p,radius):return false
	for row in building_bins.get(Vector2i((p/24.).floor()),[]):
		var delta:=(p-Vector2(row[10],row[11])).rotated(-float(row[3])).abs()
		var outside:=(delta-Vector2(row[8],row[9])*.5).max(Vector2.ZERO)
		if outside.length()<radius+.55:return false
	return true

func clear_approach(a:Vector2,b:Vector2,owner:Array)->bool:
	var steps:=maxi(1,ceili(a.distance_to(b)/.7))
	for i in steps+1:
		var p:=a.lerp(b,float(i)/steps)
		for row in building_bins.get(Vector2i((p/24.).floor()),[]):
			if row==owner:continue
			var offset:=(p-Vector2(row[10],row[11])).rotated(-float(row[3])).abs()
			if offset.x<float(row[8])*.5+.55 and offset.y<float(row[9])*.5+.55:return false
	return true

func streets(plan:Dictionary):
	for row in plan.buildings:
		var center:=Vector2(row[10],row[11])
		var reach:=Vector2.ONE*(Vector2(row[8],row[9]).length()*.5+16.)
		var lo:=Vector2i(((center-reach)/24.).floor());var hi:=Vector2i(((center+reach)/24.).floor())
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key:=Vector2i(x,y)
				if not building_bins.has(key):building_bins[key]=[]
				building_bins[key].append(row)

	for road in plan.roads:
		var points:Array=road[3]
		for i in range(1,points.size()):
			var a:=Vector2(points[i-1][0],points[i-1][1])
			var b:=Vector2(points[i][0],points[i][1])
			if a.distance_squared_to(b)>.01:index_lane(a,b,float(road[1])*.5)
	# Connect doorways to the closest street facing the entrance. Avoid routing
	# across the house behind the door or spanning blocks lacking a street.
	for row in plan.buildings:
		var door:=Vector2(row[1],row[2])
		var outward:=Vector2.DOWN.rotated(float(row[3]))
		var origin:=door+outward*.20
		var best:=origin
		var distance:=13.
		var cell:=Vector2i((origin/24.).floor())
		for y in range(-1,2):
			for x in range(-1,2):
				for seg in street_bins.get(cell+Vector2i(x,y),[]):
					var closest:=Geometry2D.get_closest_point_to_segment(origin,seg[0],seg[1])
					var delta:=closest-origin
					if delta.dot(outward)<-.20:continue
					var gap:=delta.length()-float(seg[2])+.30
					if gap<distance:
						best=origin+delta.normalized()*maxf(0.,gap)
						distance=gap
		if distance>.65 and distance<13. and clear_approach(origin,best,row):approaches.append([origin,best])
	for segment in approaches:index_lane(segment[0],segment[1],.74)
	var quay_x:float=-float(plan.L)-7.07
	index_lane(Vector2(quay_x,-53.),Vector2(quay_x,53.),4.65)
	index_lane(Vector2(quay_x,0),Vector2(-3.1,0),2.3)
	index_lane(Vector2(-4.,-12.2),Vector2(-4.,12.2),1.8)
	for pier in plan.piers:index_lane(Vector2(pier[0],pier[2]),Vector2(pier[1],pier[2]),float(pier[3])*.5)

func build(plan: Dictionary):
	streets(plan)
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
