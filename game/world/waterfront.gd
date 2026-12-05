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
var models:Array=[]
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
	ob.position=Vector3(xz.x,room.floor,xz.y)
	ob.rotation.y=PI*.5
	for body in ob.find_children("*","CollisionObject3D",true,false):body.collision_layer=64
	harbor.add_child(ob)
	for pair in room.spec.door_pairs:ob.call("set_doors",pair,true,false)
	models.append(ob)
	harbor.floor_levels[role]=room.floor
	var shape:Rect2=room.shape
	var center:=shape.get_center()
	structure.box("stone",Vector3(center.x,room.floor-1.21,center.y),Vector3(shape.size.x-.12,2.22,shape.size.y-.12))
	if role!="receiving":
		var marks:Dictionary=room.spec.markers
		var at:Vector2=xz+offset(marks.get("Shopkeeper",marks.Ledger))
		if not marks.has("Shopkeeper"):at+=Vector2(-.75,0.)
		harbor.actor({"shop":"merchantwoman","office":"clerk","yard":"chandler"}[role],{"shop":"counter","office":"ledger","yard":"twine"}[role],Vector3(at.x,room.floor,at.y),PI*.5,harbor.id*.19)
func sky(sun:float):
	var value:=smoothstep(-.08,.17,sun)
	var night:=sun<.045
	if absf(daylight-value)<.025 and night==lit:return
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
	var p:Vector2=room.front+offset(room.spec.markers.CargoPickup)
	return Vector3(p.x+.92*(slot%7),float(room.floor)+floori(slot/7.)*.93,p.y)
