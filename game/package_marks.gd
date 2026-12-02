extends Control
var crates:=0
var barrels:=0

func _ready():
	custom_minimum_size=Vector2(117,24)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _draw():
	var x:=2.
	var ink:=Color("#ebce99")
	var font:=ThemeDB.fallback_font
	if crates>0:
		var face:=Rect2(x,5,18,15)
		draw_rect(face,Color("#785538"))
		draw_rect(face,ink,false,1.6)
		draw_line(Vector2(x+1,18),Vector2(x+17,7),ink,2.)
		draw_string(font,Vector2(x+22,19),str(crates),HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
		x+=51.
	if barrels>0:
		var rim:=PackedVector2Array([Vector2(x+3,4),Vector2(x+14,4),Vector2(x+17,9),Vector2(x+17,17),Vector2(x+14,21),Vector2(x+3,21),Vector2(x,17),Vector2(x,9)])
		draw_colored_polygon(rim,Color("#85603c"))
		rim.append(rim[0])
		draw_polyline(rim,ink,1.5)
		for y in [8,17]: draw_line(Vector2(x+1,y),Vector2(x+16,y),ink,1.5)
		draw_string(font,Vector2(x+22,19),str(barrels),HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
