extends Control
# Magnified reading of the actual painted float, relative to its local surface.
const Bridge=preload("res://ui/bridge.gd")
const Gear=preload("res://fishing/gear.gd")
const ANGLES={"CorkButton":.34,"CorkFloat":.60,"CorkSeaFloat":.38,"WoodPencil":.38,"WoodPear":.38}
var tilt:=0.
var dip:=0.
var swell:=0.
var item:=""
var picture:Texture2D

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	offset_left=-99;offset_right=-11;offset_top=-94;offset_bottom=98
	hide()

func track(view,id:String):
	if id!=item:
		picture=Gear.icon(id)
		item=id
	tilt=view.float_tilt;dip=view.float_dip;swell=view.float_wave
	show();queue_redraw()

func _draw():
	if not picture:return
	draw_style_box(Bridge.plate(),Rect2(Vector2.ZERO,size))
	var water:=86.-clampf(swell*16.,-11.,11.)
	for i in 15:
		var y:=water+10.*(i-7)
		draw_line(Vector2(8.,y),Vector2(16. if i%3==1 else 12.,y),Color("#ad9064"),1.)
	var mid:=Vector2(size.x*.54,water+dip*232.-4.)
	draw_set_transform(mid,tilt-ANGLES.get(item,.38))
	var dim:=picture.get_size()*(80./picture.get_height())
	draw_texture_rect(picture,Rect2(-dim*.5,dim),false)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(7.,water,size.x-14.,size.y-10.-water),Color("#12658d8c"))
	draw_line(Vector2(7,water),Vector2(size.x-7.,water),Color("#9ee6f4"),1.6,true)
