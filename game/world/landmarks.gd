extends Node3D
const Registry=preload("res://world/landmarks.json")
const ChartProjection=preload("res://world/chart_projection.gd")
const Fleet=preload("res://fleet.gd")
const RANGE:=2600.
const OBSTRUCTION_LAYER:=1<<18
var available:Array=[]
var loaded:Dictionary={}
var last_scan:=Vector2.INF
var hull_shape:=BoxShape3D.new()
var host

static func chart_point(site:Dictionary)->Vector2:
	# The existing New York waterfront uses a finer local survey than the ocean grid.
	if site.has("harbor_point"):
		return Vector2(site.harbor_point[0],site.harbor_point[1])
	return ChartProjection.point(site.lat,site.lon)

func setup(game):
	host=game
	for row in Registry.data:
		var site:Dictionary=row.duplicate()
		site.point=chart_point(site)
		site.path="res://art/landmarks/%s.tscn"%site.id
		if ResourceLoader.exists(site.path,"PackedScene"):available.append(site)

func stream(at:Vector2):
	if available.is_empty() or at.distance_squared_to(last_scan)<10000.:return
	last_scan=at
	for site in available:
		var distance:float=at.distance_squared_to(site.point)
		if not loaded.has(site.id) and distance<RANGE*RANGE:
			var height:float=host.atlas.height_at(site.point)
			# A bridge uses the underside of its navigable span as its model origin.
			# Shore assets need a land bearing. Do not silently move them along the coast.
			if site.kind=="land" and height<0.:continue
			var model:Node3D=load(site.path).instantiate()
			add_child(model)
			model.position=Vector3(site.point.x,float(site.get("clearance_m",height)),site.point.y)
			model.rotation.y=-deg_to_rad(float(site.bearing))
			if model is StaticBody3D:
				model.collision_layer=OBSTRUCTION_LAYER
			for body in model.find_children("*","StaticBody3D",true,false):
				body.collision_layer=OBSTRUCTION_LAYER
			loaded[site.id]=model
		elif loaded.has(site.id) and distance>(RANGE+200.)*(RANGE+200.):
			loaded[site.id].queue_free()
			loaded.erase(site.id)

func contact(at:Vector2,heading:float)->bool:
	if loaded.is_empty():return false
	var hull:int=host.econ.hull
	var space:=get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=hull_shape
	query.collision_mask=OBSTRUCTION_LAYER
	var origin:=Vector3(at.x,0.,at.y)-Vector3(host.chart_origin)
	var orientation:=Basis(Vector3.UP,-heading)
	# The mast clears horizontal decks while the full beam checks piers near the waterline.
	hull_shape.size=Vector3(Fleet.BEAM[hull],4.,Fleet.LENGTH[hull])
	query.transform=Transform3D(orientation,origin+Vector3.UP)
	if not space.intersect_shape(query,1).is_empty():return true
	var spars:Array=Fleet.MASTS[hull] if hull!=0 else [[-1.28,10.5]]
	for spar in spars:
		var height:float=spar[1]
		var center:=Vector3(0.,height*.5,float(spar[0]))
		hull_shape.size=Vector3(.8,height,.8)
		query.transform=Transform3D(orientation,origin+orientation*center)
		if not space.intersect_shape(query,1).is_empty():return true
	return false
