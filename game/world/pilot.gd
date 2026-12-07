extends RefCounted
const ORIGIN:=Vector2(-207684,-270540)
const SIZE:=Vector2(720000,504000)
const WIDTH:=720000.
const W:=7500
const H:=5250
const PREFIX:="res://globe/"
var mesh:Dictionary
var cells:PackedByteArray
var vertices:PackedVector2Array
var links:PackedInt32Array
var offsets:PackedInt32Array
var distances:PackedFloat32Array
var archive=ZIPReader.new()
var count:=0
var guide:PackedByteArray
var port:=-1
var original=preload("res://pilot.gd").new()
static func raw(file:String,n:int)->PackedByteArray:
	return FileAccess.get_file_as_bytes(PREFIX+file).decompress(n,FileAccess.COMPRESSION_DEFLATE)
static func wrap(p:Vector2)->Vector2:
	if p.x<ORIGIN.x or p.x>=ORIGIN.x+WIDTH:p.x=ORIGIN.x+fposmod(p.x-ORIGIN.x,WIDTH)
	return p
static func near_to(p:Vector2,here:Vector2)->Vector2:
	p.x+=roundf((here.x-p.x)/WIDTH)*WIDTH
	return p
func setup(n:int):
	count=n
	mesh=JSON.parse_string(FileAccess.get_file_as_string(PREFIX+"graph.json"))
	cells=raw("cells.bin",W*H*4)
	var coord:=raw("vertices.bin",int(mesh.n)*8).to_float32_array()
	vertices.resize(int(mesh.n))
	for i in vertices.size():vertices[i]=Vector2(coord[i*2],coord[i*2+1])
	offsets=raw("offsets.bin",(vertices.size()+1)*4).to_int32_array()
	links=raw("links.bin",int(mesh.links)*4).to_int32_array()
	distances=raw("distances.bin",count*count*4).to_float32_array()
	archive.open(PREFIX+"pilots.zip")
func tile(p:Vector2)->int:
	var y:=floori((p.y-ORIGIN.y)/96.)
	if y<0 or y>=H:return -1
	var x:=posmod(floori((p.x-ORIGIN.x)/96.),W)
	return cells.decode_s32((y*W+x)*4)
# Visit every intersected 96 m cell, even a short clip across its corner.
func clear(a:Vector2,b:Vector2)->bool:
	var delta:=(b-a)/96.
	var start:=(a-ORIGIN)/96.
	var cell:=Vector2i(start.floor())
	var step:=Vector2i(signf(delta.x),signf(delta.y))
	var end:=Vector2i(((b-ORIGIN)/96.).floor())
	var stride:=Vector2(INF if delta.x==0. else 1./absf(delta.x),INF if delta.y==0. else 1./absf(delta.y))
	var fx:=start.x-floorf(start.x)
	var fy:=start.y-floorf(start.y)
	var tx:=INF if step.x==0 else (1.-fx if step.x>0 else fx)*stride.x
	var ty:=INF if step.y==0 else (1.-fy if step.y>0 else fy)*stride.y
	while true:
		if cell.y<0 or cell.y>=H or cells.decode_s32((cell.y*W+posmod(cell.x,W))*4)<0:return false
		if cell==end:return true
		if cell.x==end.x or (cell.y!=end.y and ty<tx):
			cell.y+=step.y;ty+=stride.y
		else:
			cell.x+=step.x;tx+=stride.x
	return true
func small_clear(a:Vector2,b:Vector2,atlas)->bool:
	var n:=maxi(1,ceili(a.distance_to(b)/9.))
	for j in range(1,n+1):
		if atlas.height_at(a.lerp(b,float(j)/n))>=-.64:return false
	return true
func distance_between(a:int,b:int)->float:return distances[a*count+b]
func node_path(node:int,dest:int,start:Vector2)->PackedVector2Array:
	if dest!=port:
		guide=archive.read_file(str(dest)).decompress(vertices.size(),FileAccess.COMPRESSION_DEFLATE)
		port=dest
	var points:=PackedVector2Array([start])
	var target:=int(mesh.base)+dest
	var safe:=PackedByteArray([int(tile(start)>=0)])
	for limit in 20000:
		var q:=near_to(vertices[node],points[-1])
		if q.distance_to(points[-1])>.12:
			points.append(q);safe.append(int(node<int(mesh.base)))
		if node==target:break
		if guide[node]==255:return PackedVector2Array([start])
		node=links[offsets[node]+guide[node]]
	var out:=PackedVector2Array([start])
	var i:=0
	while i<points.size()-1:
		var low:=i+1
		var high:=low
		if safe[i] and safe[low]:
			while high<points.size()-1:
				high=mini(points.size()-1,i+2*(low-i))
				if not safe[high] or not clear(points[i],points[high]):break
				low=high
			while high-low>1:
				var middle:=(high+low)/2
				if safe[middle] and clear(points[i],points[middle]):low=middle
				else:high=middle
		out.append(points[low]);i=low
	return preload("res://career/coastal_turns.gd").surveyed(out)
func route(a:int,b:int)->PackedVector2Array:
	return node_path(int(mesh.base)+a,b,vertices[int(mesh.base)+a])
func from_ship(here:Vector2,dest:int,atlas)->PackedVector2Array:
	var local:int=atlas.nearest(here)
	var goal:Vector2=atlas.ports[local].p
	if here.distance_to(goal)<400. and small_clear(here,goal,atlas):
		if local==dest:return PackedVector2Array([here,goal])
		var line:=route(local,dest)
		if line.size()>1 and small_clear(here,line[1],atlas):
			line[0]=here;return line
	var n:=tile(here)
	if n>=0:return node_path(n,dest,here)
	# Find a clear connection from a coastal indentation to the survey.
	for r in [64.,128.,220.,350.,525.,720.]:
		for i in 24:
			var v:=here+Vector2.from_angle(TAU*i/24.)*float(r)
			n=tile(v)
			if n>=0 and small_clear(here,v,atlas):
				var line:=PackedVector2Array([here])
				line.append_array(node_path(n,dest,v));return line
	if local<49 and Rect2(atlas.origins,atlas.extent).has_point(here):
		original.select(local,atlas.origins,true)
		var leg:PackedVector2Array=original.route(here,goal,atlas)
		if leg.size()>1:
			leg.append_array(route(local,dest).slice(1));return leg
	return PackedVector2Array([here])
