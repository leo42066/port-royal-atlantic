extends RefCounted
## A fitted LOD0 sole, in the interior's local X/Z frame. Separate from deck
## navigation and the offset physics world used by movable freight.
const SCALE:=50.
const RADIUS:=.15
var bits:PackedByteArray
var origin:Vector2i
var width:int
var height:int
var cabin:bool
var stairs
var freight

func _init(hull:int,passage,stow):
	stairs=passage
	freight=stow
	cabin=hull==2
	var key:String=["sloop","","ketch","merchant","fluyt","galleon","escort"][hull]
	var row:Array=JSON.parse_string(FileAccess.get_file_as_string("res://art/hold_floor.json"))[key]
	origin=Vector2i(int(row[0]),int(row[1]))
	width=int(row[2]);height=int(row[3])
	bits=Marshalls.base64_to_raw(row[4]).decompress((width*height+7)/8,FileAccess.COMPRESSION_DEFLATE)
	assert(bits.size()==(width*height+7)/8)

func timber_clear(at:Vector2)->bool:
	var cell:=Vector2i((at*SCALE).round())-origin
	if cell.x<0 or cell.y<0 or cell.x>=width or cell.y>=height:return false
	var index:=cell.y*width+cell.x
	return (bits[index>>3] & (1<<(index&7)))!=0

func clear(at:Vector2)->bool:
	return timber_clear(at) and not stairs.under_steps(at) and not freight.occupied_floor(at)

func slide(at:Vector2,delta:Vector2)->Vector2:
	# A shifted barrel can settle into the player while underway.
	if not clear(at):at=restore(at)
	if delta.is_zero_approx():return at
	var count:=maxi(1,ceili(delta.length()/.029))
	var stride:=delta/count
	var x:=Vector2(stride.x,0.)
	var y:=Vector2(0.,stride.y)
	for i in count:
		if clear(at+stride):
			at+=stride
		elif absf(x.x)>absf(y.y) and clear(at+x):at+=x
		elif not is_zero_approx(y.y) and clear(at+y):at+=y
		elif not is_zero_approx(x.x) and clear(at+x):at+=x
		else:break
	return at

func same_side(a:Vector2,b:Vector2)->bool:
	if cabin and (a.y>3.15)!=(b.y>3.15):return false
	# Recover out of an overlap, never through a frame into another bay.
	var n:=ceili(a.distance_to(b)*SCALE)
	var outside:=timber_clear(a)
	for i in range(1,n):
		if timber_clear(a.lerp(b,i/float(n))):outside=true
		elif outside:return false
	return true

func restore(saved:Vector2)->Vector2:
	if clear(saved):return saved
	# Closest free point by Euclidean distance. Stop once no later ring can win.
	var seed:=(saved*SCALE).round().clamp(Vector2(origin),Vector2(origin+Vector2i(width-1,height-1)))
	var best:=saved
	var bound:=INF
	for ring in range(maxi(width,height)):
		if (ring-.5)/SCALE>bound:break
		for side in [-1,1]:
			for k in range(-ring,ring+1):
				for offset in [Vector2(k,side*ring),Vector2(side*ring,k)]:
					var p:Vector2=(seed+offset)/SCALE
					var d:=saved.distance_to(p)
					if d<bound and clear(p) and same_side(saved,p):
						best=p;bound=d
	if is_inf(bound):
		# A corrupt coordinate may be beyond the boundary. Keep the same compartment.
		for z in height:
			for x in width:
				var p:=Vector2(origin+Vector2i(x,z))/SCALE
				if cabin and (saved.y>3.15)!=(p.y>3.15):continue
				var d:=saved.distance_to(p)
				if d<bound and clear(p):best=p;bound=d
	return best
