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
const BUSINESSES=preload("res://world/businesses.json")
const SURFACES=preload("res://world/building_surfaces.json")
static func business(town:String,role:String)->String:
	return str(BUSINESSES.data.get(town,{}).get(role,town))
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
	var name_text:String=harbor.atlas.ports[harbor.id].name
	var shop_title:String={"office":"Shipping Office","receiving":"Warehouse","shop":"Provisions","yard":"Shipyard"}[role]
	var boards:Array=BOARDS.get(room.spec.id,[])
	var frontage:Array=[]
	for board in boards:
		if frontage.is_empty() or board[2]>frontage[2]:frontage=board
	for pos in boards:
		var wide:float=pos[3];var high:float=pos[4]
		var center=Vector3(float(pos[0])+wide*.5,float(pos[1])+high*.5,float(pos[2])+.012)
		var mount:=Node3D.new()
		ob.add_child(mount)
		mount.position=center
		if pos.size()>5:
			mount.position=Vector3(pos[0],pos[1],pos[2])
			mount.rotation.y=pos[5]
		center=Vector3.ZERO
		timber(mount,center,Vector3(wide+.012,high+.012,.019),name_text+role)
		if pos!=frontage:continue
		var store:=business(name_text,role)
		inscribe(mount,store.to_upper(),center+Vector3(0,high*.14,.014),wide,high*.29,harbor.label_font)
		inscribe(mount,(name_text+" · "+shop_title).to_upper(),center+Vector3(0,-high*.21,.014),wide,high*.21,harbor.label_font)
	if not room.has("yaw"):
		var outside=room.spec.service_route[0]
		var q:=at(room,[outside[0],0,0])
		var end_x:float=-float(harbor.plan.L)-11.66
		var edge:float=room.shape.end.x
		if edge<end_x-.04:
			harbor.add_walkway(structure,Vector2(edge-.07,q.y),Vector2(end_x,q.y),2.35,room.floor,1.44)
	harbor.floor_levels[role]=room.floor
	var shape:Rect2=room.shape
	var center:=shape.get_center()
	if not room.has("yaw"):structure.box("stone",Vector3(center.x,room.floor-1.21,center.y),Vector3(shape.size.x-.12,2.22,shape.size.y-.12))
	if role!="receiving":
		var marks:Dictionary=room.spec.markers
		var staff:=at(room,marks.get("Shopkeeper",marks.Ledger))
		var facing:=yaw
		if not marks.has("Shopkeeper"):
			var away:Vector2=(staff-at(room,marks.Service)).normalized()
			if away.length_squared()<.1:away=Vector2(0.,-1.).rotated(-yaw)
			staff+=away*.85
			facing=atan2(-away.x,-away.y)
		var resident=harbor.actor({"shop":"merchantwoman","office":"clerk","yard":"chandler"}[role],{"shop":"counter","office":"ledger","yard":"twine"}[role],Vector3(staff.x,room.floor,staff.y),facing,harbor.id*.19)
		if role=="office":
			resident.book.position.y=float(SURFACES.data[room.spec.id].book[1])+.002
func sky(sun:float):
	var value:=smoothstep(-.08,.17,sun)
	var night:=sun<.045
	if absf(daylight-value)<.025 and night==lit:return
	for ob in exteriors:ob.set_shader_parameter("daylight",0.)
	for ob in models:
		ob.set_daylight(0.)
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
static func timber(parent,site:Vector3,dimensions:Vector3,brand:String):
	var mesh:=BoxMesh.new();mesh.size=dimensions
	var material:=StandardMaterial3D.new()
	material.albedo_texture=preload("res://art/surfaces/brown_planks_03_diff_1k.jpg")
	var paints:=[Color("#205354"),Color("#613c32"),Color("#37485c"),Color("#584831"),Color("#334d3c")]
	material.albedo_color=paints[posmod(brand.hash(),paints.size())]
	material.roughness=.85
	mesh.material=material
	var ob=MeshInstance3D.new();ob.mesh=mesh;ob.position=site
	parent.add_child(ob)

static func inscribe(ob:Node3D,words:String,p:Vector3,width:float,height:float,font:Font):
	var label=Label3D.new()
	label.font=font;label.font_size=56;label.text=words;label.modulate=Color("#f7ddac")
	label.shaded=true;label.outline_size=0;label.double_sided=false
	label.pixel_size=minf(height/45.,width*.90/maxf(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,56).x,1.))
	label.position=p;ob.add_child(label)
const BOARDS={"port_royal/provision_shop":[[2.82,3.16,.526,2.27,.59,0.],[1.29,3.10,-4.15,1.62,.435,PI*.5],[-5.11,2.99,-3.70,1.56,.42,PI*.5]],"boston/provision_shop": [[-2.44, 2.7433, 0.4289, 2.34, 0.5733]],
	"boston/shipping_office": [[-1.87, 3.5407, -9.266, 2.28, 0.5586], [-0.0151, 2.8952, 0.4289, 2.57, 0.6296]],
	"boston/shipyard": [[-1.8903, 2.7482, 0.4289, 2.79, 0.6836], [-1.355, 2.7005, -8.3711, 1.7099, 0.419]],
	"boston/warehouse": [[-2.0809, 3.5482, 0.4289, 2.79, 0.6836], [-0.4102, 3.0819, -8.331, 1.7801, 0.4362]],
	"cadiz/provision_shop": [[-1.8251, 2.7782, 4.139, 1.81, 0.4435], [-1.6951, 2.6741, -8.041, 2.17, 0.5317], [0.3, 2.7433, 0.4289, 2.34, 0.5733]],
	"cadiz/shipping_office": [[-2.7551, 2.8952, 0.4289, 2.57, 0.6296], [-0.4102, 3.5407, -8.276, 2.2801, 0.5586]],
	"cadiz/shipyard": [[-1.355, 2.7005, -7.3811, 1.71, 0.419], [-0.8217, 2.7482, 0.429, 2.79, 0.6836]],
	"cadiz/warehouse": [[-1.37, 3.0819, -7.3411, 1.7799, 0.4362], [-0.6012, 3.5482, 0.429, 2.7899, 0.6836]],
	"elmina/provision_shop": [[-2.81, 2.5133, 2.169, 2.3399, 0.5733], [-0.6051, 2.6742, -6.6511, 2.17, 0.5317]],
	"elmina/shipping_office": [[0.3548, 2.4851, 2.1689, 2.5702, 0.6296]],
	"elmina/shipyard": [[-2.0347, 2.4582, 2.169, 2.7901, 0.6835], [-1.355, 2.7005, -5.991, 1.71, 0.4189]],
	"elmina/warehouse": [[-2.2807, 3.1882, 2.1689, 2.79, 0.6836], [-0.41, 3.0819, -5.9511, 1.78, 0.4361]],
	"guangzhou/provision_shop": [[-2.2601, 2.7433, 0.429, 2.3401, 0.5733]],
	"guangzhou/shipping_office": [[-1.8252, 2.7782, 4.1389, 1.8101, 0.4434], [-0.1951, 2.8952, 0.4289, 2.5699, 0.6296]],
	"guangzhou/shipyard": [[-1.8202, 2.7482, 0.4289, 2.79, 0.6836], [-1.355, 2.7005, -9.3411, 1.7099, 0.419]],
	"guangzhou/warehouse": [[-1.9837, 3.5482, 0.4289, 2.7899, 0.6836], [-0.41, 3.0819, -9.301, 1.7799, 0.4361]],
	"honolulu/provision_shop": [[-0.6051, 2.6742, -6.8011, 2.17, 0.5317], [0.5799, 2.5133, 2.169, 2.34, 0.5733]],
	"honolulu/shipping_office": [[-3.0351, 2.4851, 2.169, 2.5699, 0.6296]],
	"honolulu/shipyard": [[-1.3551, 2.7005, -6.141, 1.7101, 0.4189], [-0.7125, 2.4582, 2.1689, 2.7899, 0.6835]],
	"honolulu/warehouse": [[-1.3701, 3.0819, -6.1011, 1.7799, 0.4361], [-0.4502, 3.1882, 2.1688, 2.7902, 0.6836]],
	"kochi/provision_shop": [[-1.6951, 2.6741, -7.8711, 2.17, 0.5317], [0.2499, 2.5133, 2.1689, 2.34, 0.5733]],
	"kochi/shipping_office": [[-2.7052, 2.4852, 2.1689, 2.57, 0.6296]],
	"kochi/shipyard": [[-1.3551, 2.7005, -7.211, 1.7101, 0.419], [-0.8412, 2.4582, 2.1689, 2.7899, 0.6835]],
	"kochi/warehouse": [[-1.37, 3.0819, -7.1711, 1.7798, 0.4362], [-0.6284, 3.1882, 2.1689, 2.7901, 0.6836]],
	"london/provision_shop": [[-2.13, 2.7433, 0.4289, 2.34, 0.5733]],
	"london/shipping_office": [[-1.87, 3.5407, -10.306, 2.28, 0.5586], [-0.325, 2.8951, 0.429, 2.57, 0.6296]],
	"london/shipyard": [[-1.7694, 2.7482, 0.4289, 2.7899, 0.6836], [-1.355, 2.7005, -9.4111, 1.7099, 0.419]],
	"london/warehouse": [[-1.9136, 3.5482, 0.4289, 2.7901, 0.6835], [-0.4101, 3.0819, -9.3711, 1.7801, 0.4361]],
	"muscat/provision_shop": [[-2.6002, 2.7433, 0.4289, 2.3401, 0.5733], [-0.605, 2.6741, -7.011, 2.17, 0.5317], [0.1949, 2.7782, 4.139, 1.81, 0.4435]],
	"muscat/shipping_office": [[-1.8701, 3.5407, -7.246, 2.2799, 0.5586], [-1.8251, 2.7782, 4.1389, 1.8099, 0.4434], [0.1449, 2.8952, 0.429, 2.5701, 0.6296]],
	"muscat/shipyard": [[-1.9528, 2.7482, 0.4289, 2.79, 0.6836], [-1.355, 2.7005, -6.351, 1.71, 0.419]],
	"muscat/warehouse": [[-2.1674, 3.5482, 0.4288, 2.7902, 0.6836], [-0.4101, 3.0819, -6.3111, 1.7801, 0.4362]],
	"nagasaki/provision_shop": [[-2.64, 2.5133, 1.4189, 2.34, 0.5733]],
	"nagasaki/shipping_office": [[-1.8701, 3.5407, -9.2861, 2.28, 0.5586], [0.185, 2.4852, 1.419, 2.5699, 0.6296]],
	"nagasaki/shipyard": [[-1.9684, 2.4582, 1.419, 2.79, 0.6835], [-1.355, 2.7005, -8.3911, 1.7099, 0.419]],
	"nagasaki/warehouse": [[-2.1889, 3.5482, 0.4289, 2.7901, 0.6836], [-0.4101, 3.0819, -8.3511, 1.78, 0.4361]],
	"port_royal/shipping_office": [[-2.9451, 2.8952, 0.4289, 2.57, 0.6296], [0.1948, 2.7782, 4.1389, 1.8101, 0.4434]],
	"port_royal/shipyard": [[-1.3551, 2.7005, -6.961, 1.71, 0.419], [-0.7477, 2.7482, 0.4289, 2.7901, 0.6836]],
	"port_royal/warehouse": [[-1.3702, 3.0819, -6.9212, 1.7801, 0.4362], [-0.4987, 3.5482, 0.4289, 2.7899, 0.6836]],
	"salvador/provision_shop": [[-1.695, 2.6741, -8.0711, 2.1699, 0.5317], [-1.1701, 2.7433, 0.4289, 2.34, 0.5733]],
	"salvador/shipping_office": [[-1.2852, 2.4852, 2.1689, 2.5701, 0.6296]],
	"salvador/shipyard": [[-1.3951, 2.7482, 0.4289, 2.7901, 0.6836], [-1.355, 2.7005, -7.411, 1.7099, 0.419]],
	"salvador/warehouse": [[-1.395, 3.5482, 0.4289, 2.7899, 0.6836], [-1.37, 3.0819, -7.3711, 1.7799, 0.4362]],
	"zanzibar/provision_shop": [[-2.29, 2.7433, 0.429, 2.34, 0.5733], [0.195, 2.7782, 4.139, 1.81, 0.4435]],
	"zanzibar/shipping_office": [[-0.165, 2.8951, 0.4289, 2.5699, 0.6296]],
	"zanzibar/shipyard": [[-1.8318, 2.7482, 0.4289, 2.79, 0.6836], [-1.355, 2.7005, -8.2811, 1.7099, 0.419]],
	"zanzibar/warehouse": [[-1.9998, 3.5482, 0.4288, 2.7899, 0.6835], [-0.4101, 3.0819, -8.2411, 1.7801, 0.4361]]}
