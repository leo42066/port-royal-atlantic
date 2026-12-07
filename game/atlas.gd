extends RefCounted
var world=preload("res://world/pilot.gd").new()
var ports:Array=[]
var routes:Dictionary={}
var goods:Dictionary={}
var scene_origin:=Vector3.ZERO
var origins:=Vector2(-22000,-29000)
var extent:=Vector2(38016,37440)
var terrain_source := preload("res://terrain/height_field.gd").new()
var raster_size:=Vector2i.ZERO
var pixel_size=12.0
var tile_origin:=Vector2i.ZERO
var tilemask:Image
var tiles:={}
var expansion_peaks:Dictionary
var extended_routes=ZIPReader.new()
var distances:={}
func setup():
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://data/atlas.json"))
	ports=data.ports
	goods=data.items
	origins=Vector2(data.origin[0],data.origin[1]);raster_size=Vector2i(data.size[0],data.size[1])
	pixel_size=data.pixel;extent=Vector2(raster_size)*pixel_size
	tile_origin=Vector2i(data.tile_origin[0],data.tile_origin[1])
	tilemask=preload("res://data/tilemask.png").get_image()
	var city_plans=JSON.parse_string(FileAccess.get_file_as_string("res://data/cities.json"))
	for i in ports.size():ports[i].city=city_plans[i]
	var additions:Array=JSON.parse_string(FileAccess.get_file_as_string("res://americas/ports.json"))
	additions.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://globe/calls.json")))
	for extra in additions:
		var pattern:=int(extra.template)
		var town:Dictionary=ports[pattern].duplicate(true)
		town.merge(extra,true)
		town.market[extra.export_good]=["Export",42,16]
		var blocks:Array=[]
		var radius:float=minf(town.city.front*.5,230.)
		for row in town.city.buildings:
			if str(row[0]).begins_with("house"):
				if absf(row[2])>radius or row[1]<-315.:continue
				row[5]*=.89+.10*fposmod(sin(float(row[1])+float(row[2])*2.+ports.size()),1.)
			blocks.append(row)
		town.city.buildings=blocks
		if ports.size()>=49:town.city.piers=[[-float(town.city.L)-8.,35.,46.,3.8]]
		town.city.markers=[]
		ports.append(town)
	extended_routes.open("res://americas/routes.zip")
	data.routes.merge(JSON.parse_string(extended_routes.read_file("paths").get_string_from_utf8()))
	raster_size=Vector2i(13313,20481)
	extent=Vector2(raster_size)*pixel_size
	expansion_peaks=JSON.parse_string(FileAccess.get_file_as_string("res://americas/peaks.json"))
	terrain_source.setup(origins,raster_size,pixel_size)
	for p in ports:
		p.p=Vector2(p.p[0],p.p[1])
		p.name={"Saigon":"Ho Chi Minh City","Constantinople":"Istanbul","Charles Town":"Charleston"}.get(p.name,p.name)
	preload("res://world/waterfront.gd").arrange(ports)
	world.setup(ports.size())
	terrain_source.setup_globe(ports)
	for key in data.routes:
		var points:=PackedVector2Array()
		var distance:=0.
		for pos in data.routes[key]:
			var v:=Vector2(pos[0],pos[1])
			if points.size():distance+=points[-1].distance_to(v)
			points.append(v)
		points=preload("res://career/coastal_turns.gd").surveyed(points)
		distance=0.
		for i in range(1,points.size()):distance+=points[i-1].distance_to(points[i])
		routes[key]=points
		distances[key]=distance
func route(a:int,b:int)->PackedVector2Array:
	if a==b:return PackedVector2Array([ports[a].p])
	if maxi(a,b)>=49:return world.route(a,b)
	var result:PackedVector2Array=routes["%d-%d"%[mini(a,b),maxi(a,b)]].duplicate()
	if a>b:result.reverse()
	return result
func length_between(a:int,b:int)->float:
	if maxi(a,b)>=49:return world.distance_between(a,b)
	return 0. if a==b else float(distances["%d-%d"%[mini(a,b),maxi(a,b)]])
func nearest(p:Vector2)->int:
	var best=INF;var best_id=0
	for j in ports.size():
		var d=p.distance_squared_to(ports[j].p)
		if d<best:best=d;best_id=j
	return best_id
func local_at(i:int,p:Vector2)->Vector2:
	return (p-Vector2(ports[i].p)).rotated(-float(ports[i].angle))
func at(i:int,p:Vector2)->Vector2:
	return Vector2(ports[i].p)+p.rotated(float(ports[i].angle))
func height_at(p:Vector2)->float:
	return terrain_source.height_at(p)

func mapped_height(p:Vector2)->float:
	return height_at(p)
func has_land(key:Vector2i)->bool:
	if terrain_source.highest(Vector2(key)*384.)>=-.8:return true
	if expansion_peaks.has("%d,%d"%[key.x,key.y]):return true
	var cell=key-tile_origin
	return Rect2i(Vector2i.ZERO,tilemask.get_size()).has_point(cell) and tilemask.get_pixelv(cell).r>.4
func service_at(id:int,key:String)->Vector2:
	var v=ports[id].city.services[key];return Vector2(v[0],v[1])

func at_receiving(id:int,p:Vector2)->bool:
	var room:Dictionary=ports[id].city.waterfront.receiving
	return preload("res://world/waterfront.gd").inside(room,p)
