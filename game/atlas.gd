extends RefCounted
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
	terrain_source.setup(origins,raster_size,pixel_size)
	for p in ports:p.p=Vector2(p.p[0],p.p[1])
	for key in data.routes:
		var points:=PackedVector2Array()
		var distance:=0.
		for pos in data.routes[key]:
			var v:=Vector2(pos[0],pos[1])
			if points.size():distance+=points[-1].distance_to(v)
			points.append(v)
		routes[key]=points
		distances[key]=distance
func route(a:int,b:int)->PackedVector2Array:
	if a==b:return PackedVector2Array([ports[a].p])
	var result:PackedVector2Array=routes["%d-%d"%[mini(a,b),maxi(a,b)]].duplicate()
	if a>b:result.reverse()
	return result
func length_between(a:int,b:int)->float:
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
	var cell=key-tile_origin
	return Rect2i(Vector2i.ZERO,tilemask.get_size()).has_point(cell) and tilemask.get_pixelv(cell).r>.4
func service_at(id:int,key:String)->Vector2:
	var v=ports[id].city.services[key];return Vector2(v[0],v[1])
