extends RefCounted
var field:=PackedByteArray()
var destination:=-1
var size:=Vector2i.ZERO
var origin:=Vector2.ZERO
var CELL:=24.
var extended:=false
var packet=ZIPReader.new()
var packet_ready:=false
func select(id:int,offset:Vector2,world:=false):
	var big:=world or id>=17
	if id==destination and extended==big:return
	extended=big
	CELL=48. if big else 24.
	if big:
		size=Vector2i(3329,5121);origin=offset
		if not packet_ready:packet_ready=packet.open("res://americas/routes.zip")==OK
		field=packet.read_file(str(id)).decompress(size.x*size.y,FileAccess.COMPRESSION_DEFLATE)
		destination=id
		return
	var dim:Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/pilot/grid.json"))
	size=Vector2i(dim[0],dim[1]);origin=offset
	field=FileAccess.get_file_as_bytes("res://data/pilot/%d.bin"%id).decompress(size.x*size.y,FileAccess.COMPRESSION_DEFLATE)
	destination=id
func direction(cell:Vector2i)->int:
	if cell.x<0 or cell.y<0 or cell.x>=size.x or cell.y>=size.y:return 255
	return field[cell.x+cell.y*size.x]
# Match numpy.rint in the survey, including the Port Royal half-cell.
func nearest(n:float)->int:
	var i:=floori(n)
	return i if n-i<.5 or (n-i==.5 and i%2==0) else i+1
func cell(pos:Vector2)->Vector2i:
	var v:=(pos-origin)/CELL
	return Vector2i(nearest(v.x),nearest(v.y))
func wet(a:Vector2,b:Vector2)->bool:
	var n:=maxi(1,ceili(a.distance_to(b)/(CELL*.48)))
	for j in range(n+1):
		if direction(cell(a.lerp(b,float(j)/n)))==255:return false
	return true
func safe_shortcut(a:Vector2,b:Vector2,atlas)->bool:
	if not wet(a,b):return false
	return atlas.world==null or atlas.world.clear(a,b) or atlas.world.small_clear(a,b,atlas)

func route(at:Vector2,goal:Vector2,atlas)->PackedVector2Array:
	var point:=cell(at)
	if direction(point)==255:
		var best:=INF
		var near:=point
		for y in range(-9,10):
			for x in range(-9,10):
				var test:=point+Vector2i(x,y)
				var pos:=origin+Vector2(test)*CELL
				if direction(test)==255 or pos.distance_to(at)>=best:continue
				var valid:=true
				for n in range(1,ceili(pos.distance_to(at)/6.)+1):
					if atlas.height_at(at.move_toward(pos,n*6.))>=-.6:valid=false;break
				if valid:near=test;best=pos.distance_to(at)
		if best==INF:return PackedVector2Array([at])
		point=near
	var path:=PackedVector2Array()
	for j in 16000:
		path.append(origin+Vector2(point)*CELL)
		var d:=direction(point)
		if d==4:break
		if d==255:return PackedVector2Array([at])
		point+=Vector2i(d%3-1,d/3-1)
	path.append(goal)
	var out:=PackedVector2Array([at])
	if not wet(at,path[0]):out.append(path[0])
	var i:=0
	while i<path.size()-1:
		var low:=i+1
		var high:=mini(path.size()-1,low+1)
		while safe_shortcut(out[-1],path[high],atlas):
			low=high
			if high==path.size()-1:break
			high=mini(path.size()-1,i+(high-i)*2)
		while high-low>1:
			var mid:=(low+high)/2
			if safe_shortcut(out[-1],path[mid],atlas):low=mid
			else:high=mid
		out.append(path[low]);i=low
	return out
