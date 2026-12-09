extends RefCounted
const Gear=preload("res://fishing/gear.gd")
const HULL=["sloop","shallop","ketch","merchant","fluyt","galleon","escort"]
static var profiles:Dictionary

# Fit to the continuous cap between the modeler's measured stations, on either rail.
static func fit(hull:int,side:float,z:float)->Dictionary:
	if profiles.is_empty():profiles=JSON.parse_string(FileAccess.get_file_as_string("res://MarineGear/FleetSlots.json"))
	var samples:Array=profiles[HULL[hull]].filter(func(a):return a.side=="starboard")
	samples.sort_custom(func(a,b):return a.z_m<b.z_m)
	for i in range(1,samples.size()):
		var a:Dictionary=samples[i-1]
		var b:Dictionary=samples[i]
		if z<a.z_m or z>b.z_m:continue
		var k:=inverse_lerp(a.z_m,b.z_m,z)
		var loc:=Vector3(side*lerpf(a.x_m,b.x_m,k),lerpf(a.y_m,b.y_m,k),z)
		return {"at":loc,"angle":deg_to_rad(side*lerpf(a.yaw_deg,b.yaw_deg,k)),"width":lerpf(a.pad_gap_m,b.pad_gap_m,k),"hull":hull}
	return {}

static func nearby(g,bag:Dictionary)->Dictionary:
	if g.ashore or g.below or g.helm or g.in_aft_cabin() or g.station!="" or g.econ.carry_id!="" or g.passage.route!=g.passage.FREE:return {}
	var eye:Vector3=g.vessel.to_local(g.eye.global_position)
	var ray:Vector3=g.vessel.global_basis.inverse()*-g.eye.global_basis.z
	var best:=.31
	var match_id:=-1
	for i in bag.mounts.size():
		var m:Dictionary=bag.mounts[i]
		if m.hull!=g.econ.hull:continue
		var delta:Vector3=m.at+Vector3.UP*.15-eye
		var dist:float=delta.cross(ray).length()
		if dist<best and delta.length()<2.3 and delta.dot(ray)>0.:best=dist;match_id=i
	if match_id>=0:return {"index":match_id}
	if absf(ray.x)<.2:return {}
	var side:=signf(ray.x)
	var d:float=(side*g.stow.half_width(eye.z)-eye.x)/ray.x
	var point:=fit(g.econ.hull,side,eye.z+ray.z*d)
	if point.is_empty():return {}
	d=(point.at.x-eye.x)/ray.x
	point=fit(g.econ.hull,side,eye.z+ray.z*d)
	if point.is_empty() or eye.distance_to(point.at)>2.25 or d<0. or (eye+ray*d).distance_to(point.at)>.48:return {}
	for m in bag.mounts:
		if m.hull==g.econ.hull and m.at.distance_to(point.at)<.39:return {}
	return {"point":point}

static func occupant(bag:Dictionary,index:int)->int:
	return bag.rods.find_custom(func(s):return s.holder==index)
