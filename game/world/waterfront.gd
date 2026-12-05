extends RefCounted
const TYPES={"receiving":"warehouse","office":"shipping_office","shop":"provision_shop","yard":"shipyard"}
static func region(town)->String:
	if town.get("style","") in ["boston","london","cadiz","elmina","zanzibar","muscat","kochi","guangzhou","nagasaki","honolulu","salvador","port_royal"]:return town.style
	if float(town.lat)>=32.:return "boston"
	if float(town.lat)<0.:return "salvador" if float(town.lon)>-60. else "cadiz"
	if float(town.lon)<-84.:return "cadiz"
	return "port_royal"
static func offset(v:Array)->Vector2:return Vector2(v[2],-v[0])
static func arrange(ports):
	var assets:Dictionary={}
	for path in JSON.parse_string(FileAccess.get_file_as_string("res://globe/kit_ids.json")):
		var key=ResourceUID.text_to_id(path[0])
		if key!=-1 and not ResourceUID.has_id(key):ResourceUID.add_id(key,path[1])
	for item in JSON.parse_string(FileAccess.get_file_as_string("res://globe/buildings.json")).entries:assets[item.id]=item
	for town in ports:
		var rooms:Dictionary={}
		var city:Dictionary=town.city
		for row in city.buildings:
			if not TYPES.has(row[0]):continue
			var role:String=row[0]
			var spec:Dictionary=assets[region(town)+"/"+TYPES[role]]
			var xz:=Vector2(row[1],row[2])
			if role=="yard":xz+=Vector2(-2.,3.)
			var low:Array=spec.bounds_open_m.min
			var high:Array=spec.bounds_open_m.max
			xz.x=minf(xz.x,-float(city.L)-9.5-float(high[2]))
			var shape:=Rect2(xz+Vector2(low[2],-high[0]),Vector2(float(high[2])-low[2],float(high[0])-low[0]))
			var desk:=xz+offset(spec.markers.Service)
			city.services[role]=[desk.x,desk.y]
			rooms[role]={"spec":spec,"front":xz,"shape":shape,"floor":maxf(1.45,float(row[7])+.18)}
		city.waterfront=rooms
		var keep=[]
		for row in city.buildings:
			var overlaps:=false
			if str(row[0]).begins_with("house"):
				var bounds:=Rect2(Vector2(row[10],row[11])-Vector2.ONE*maxf(row[8],row[9])*.51,Vector2.ONE*maxf(row[8],row[9])*1.02)
				for room in rooms.values():
					if bounds.intersects(room.shape):overlaps=true
			if not overlaps:keep.append(row)
		city.buildings=keep
	District.register(ports,assets)
const District=preload("res://world/district.gd")
var exteriors:Array=[]
var models:Array=[]
static func at(room:Dictionary,v:Array)->Vector2:
	return District.transform_point(room,v) if room.has("yaw") else room.front+offset(v)
static func inside(room:Dictionary,p:Vector2)->bool:
	if not room.has("yaw"):return (room.shape as Rect2).has_point(p) and p.x<=room.front.x+.18
	var local:Vector2=(p-room.front).rotated(float(room.yaw))
	var a:Array=room.spec.bounds_open_m.min
	var b:Array=room.spec.bounds_open_m.max
	return local.x>=float(a[0]) and local.x<=float(b[0]) and local.y>=float(a[2]) and local.y<=.22
var bays:PackedVector2Array=[]
var daylight:=-1.
var lit:=false
var query:=PhysicsShapeQueryParameters3D.new()
func _init():
	var capsule=CapsuleShape3D.new()
	capsule.radius=.205;capsule.height=1.60
	query.shape=capsule;query.collision_mask=64
func add(harbor,role:String,structure):
	var room:Dictionary=harbor.plan.waterfront[role]
	var ob:Node3D=load(room.spec.scene).instantiate()
	var xz:Vector2=room.front
	if room.has("yaw"):
		room.floor=harbor.ground(xz)+.12
		preload("res://world/district.gd").footing(harbor,room,room.floor-.1,structure)
	var yaw:float=room.get("yaw",PI*.5)
	ob.position=Vector3(xz.x,room.floor,xz.y)
	ob.rotation.y=yaw
	for body in ob.find_children("*","CollisionObject3D",true,false):body.collision_layer=64
	harbor.add_child(ob)
	for pair in room.spec.door_pairs:ob.call("set_doors",pair,true,false)
	models.append(ob)
	var door=offset(room.spec.service_route[0])
	var at_sign=Vector3(-float(harbor.plan.L)-9.0,1.43,room.front.y+door.y-2.55)
	var board=Node3D.new()
	harbor.add_child(board)
	if room.has("yaw"):
		var v:Array=room.spec.markers.StreetEntry
		var q:Vector2=at(room,[float(v[0])+2.1,0,2.3])
		at_sign=Vector3(q.x,harbor.ground(q),q.y)
	board.position=at_sign
	board.rotation.y=yaw-PI*.5
	timber(board,Vector3.UP*1.05,Vector3(.11,2.15,.11))
	timber(board,Vector3(.09,1.89,0),Vector3(.105,.49,2.0))
	var label=Label3D.new()
	label.text={"office":"SHIPPING OFFICE","receiving":"WAREHOUSE","shop":"PROVISIONS","yard":"SHIPYARD"}[role]
	label.font_size=42;label.pixel_size=.0042;label.outline_size=1
	label.modulate=Color("#ffebbf");label.rotation.y=PI*.5;label.double_sided=false
	label.position=Vector3(.163,1.90,0.)
	board.add_child(label);label.visibility_range_end=120.
	harbor.floor_levels[role]=room.floor
	var shape:Rect2=room.shape
	var center:=shape.get_center()
	if not room.has("yaw"):structure.box("stone",Vector3(center.x,room.floor-1.21,center.y),Vector3(shape.size.x-.12,2.22,shape.size.y-.12))
	if role!="receiving":
		var marks:Dictionary=room.spec.markers
		var staff:=at(room,marks.get("Shopkeeper",marks.Ledger))
		if not marks.has("Shopkeeper"):staff+=Vector2(0.,-.75).rotated(-yaw)
		harbor.actor({"shop":"merchantwoman","office":"clerk","yard":"chandler"}[role],{"shop":"counter","office":"ledger","yard":"twine"}[role],Vector3(staff.x,room.floor,staff.y),yaw,harbor.id*.19)
func sky(sun:float):
	var value:=smoothstep(-.08,.17,sun)
	var night:=sun<.045
	if absf(daylight-value)<.025 and night==lit:return
	for ob in exteriors:ob.set_shader_parameter("daylight",value*.65)
	for ob in models:
		ob.set_daylight(value)
		if daylight<0. or night!=lit:ob.set_lamps(night)
	lit=night;daylight=value
func clear(harbor,p:Vector2)->bool:
	for room in harbor.plan.waterfront.values():
		if not (room.shape as Rect2).grow(.32).has_point(p):continue
		query.transform=Transform3D(Basis.IDENTITY,harbor.to_global(Vector3(p.x,float(room.floor)+.94,p.y)))
		return harbor.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
	return true
func staged(harbor,slot:int)->Vector3:
	var room:Dictionary=harbor.plan.waterfront.receiving
	var p:Vector2=at(room,room.spec.markers.CargoPickup)
	if bays.is_empty():
		var prev:Vector2=at(room,room.spec.service_route[-2])
		var goal:Vector2=at(room,room.spec.service_route[-1])
		var candidates:Array[Vector2]=[]
		for i in range(-4,6):
			for j in range(-4,5):
				candidates.append(p+Vector2(i,j)*1.03)
		candidates.sort_custom(func(u,v):return u.distance_squared_to(p)<v.distance_squared_to(p))
		for q:Vector2 in candidates:
			if not (room.shape as Rect2).grow(-.62).has_point(q) or not inside(room,q):continue
			var approach:=Geometry2D.get_closest_point_to_segment(q,prev,goal)
			if q.distance_to(approach)<.78 or q.distance_to(approach)>2.48:continue
			var valid=true
			for d:Vector2 in [Vector2(-.31,-.31),Vector2(.31,.31),Vector2(-.31,.31),Vector2(.31,-.31)]:
				if not clear(harbor,q+d):valid=false;break
			if valid:bays.append(q)
			if bays.size()>=10:break
		if bays.is_empty():bays.append(p)
	p=bays[slot%bays.size()]
	return Vector3(p.x,float(room.floor)+floori(float(slot)/bays.size())*.93,p.y)

# The Royal quay uses a prebuilt masonry batch. Service boards are independent
# so rebuilding the facade doesn't require rebaking the entire quay.
static func timber(parent,site:Vector3,dimensions:Vector3):
	var mesh:=BoxMesh.new();mesh.size=dimensions
	var material:=StandardMaterial3D.new()
	material.albedo_texture=preload("res://art/surfaces/brown_planks_03_diff_1k.jpg")
	material.albedo_color=Color(.35,.28,.20);material.roughness=.85
	mesh.material=material
	var ob=MeshInstance3D.new();ob.mesh=mesh;ob.position=site
	parent.add_child(ob)
