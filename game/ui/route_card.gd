extends Control
const Survey=preload("res://ui/survey.gd")
var survey:=Survey.new()
var route:=PackedVector2Array()
var bounds:Rect2
var atlas
var map:=ColorRect.new()
func display(a,first:int,last:int):
	atlas=a
	custom_minimum_size.y=146
	add_child(map);map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.material=survey.world_shade
	map.show_behind_parent=true;map.mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	for p in a.route(first,last):
		var q:Vector2=p if route.is_empty() else a.world.near_to(p,route[-1])
		bounds=Rect2(q,Vector2.ZERO) if route.is_empty() else bounds.expand(q)
		route.append(q)
	resized.connect(queue_redraw)

func _draw():
	if route.is_empty() or size.x<2:return
	var zoom:=minf(size.x/maxf(700.,bounds.size.x),size.y/maxf(450.,bounds.size.y))*.77
	var center:=bounds.get_center()
	survey.overview(atlas,center,size,zoom)
	var path:=PackedVector2Array()
	for p in route:path.append(size*.5+(p-center)*zoom)
	if path.size()>1:
		draw_polyline(path,Color("#041522be"),4.5,true)
		draw_polyline(path,Color("#ffd77a"),1.7,true)
	for pt in [path[0],path[-1]]:
		draw_circle(pt,6.,Color("#112333"))
		draw_arc(pt,6.,0,TAU,24,Color("#f7da96"),1.3,true)
		draw_circle(pt,3.5,Color("#ffcd6d") if pt==path[-1] else Color("#9aede9"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#bc9961"),false,1.3)
