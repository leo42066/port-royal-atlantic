extends RefCounted
const C=preload('res://ui/cinematic.gd')
# A single set of resources is shared by menus, the CanvasLayer desks and HUD.
const BRASS=Color("#efc686")
const IVORY=Color("#fff2d9")
const MUTED=Color("#bbcbd5")
const NAVY=Color("#081423f6")
const RULE=Color("#a7824fbf")
const TYPE=preload("res://assets/title.ttf")
static var common:Theme
static var icons:Dictionary={}

static func box(fill:Color,edge:Color,px:int=1,h:float=10,v:float=5)->StyleBoxFlat:
	var b:=StyleBoxFlat.new()
	b.bg_color=fill;b.border_color=edge;b.set_border_width_all(px)
	b.set_corner_radius_all(3)
	b.content_margin_left=h;b.content_margin_right=h
	b.content_margin_top=v;b.content_margin_bottom=v
	return b

static func panel(_alpha:float=.96)->StyleBoxTexture:
	return C.frame("panel",19,13)

static func build()->Theme:
	if common:return common
	var t:=Theme.new()
	t.default_font_size=16;t.default_font=TYPE
	t.set_color('font_shadow_color','Label',Color('#00030ad9'));t.set_constant('shadow_offset_y','Label',1)
	t.set_color("font_color","Label",IVORY)
	var base:=C.frame("row",10,5)
	var hot:=C.frame("selected",10,5)
	var on:=C.frame("selected",10,5)
	var ring:=C.frame("selected",10,5)
	var off:=C.frame("dim",10,5)
	for k in ["Button","OptionButton","MenuButton"]:
		for p in [["normal",base],["hover",hot],["pressed",on],["hover_pressed",on],["focus",ring],["disabled",off]]:
			t.set_stylebox(p[0],k,p[1])
		for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color","font_disabled_color"]:
			t.set_color(state,k,IVORY if state=="font_color" else Color("#8699aa") if state=="font_disabled_color" else Color("#ffdb98"))
		t.set_constant("h_separation",k,9)
	t.set_stylebox("normal","LineEdit",box(Color("#050f1d"),Color("#6b7f90"),1,8,4))
	t.set_stylebox("focus","LineEdit",ring)
	t.set_color("font_color","LineEdit",IVORY)
	t.set_color("caret_color","LineEdit",BRASS)
	t.set_color("selection_color","LineEdit",Color("#495673"))
	t.set_stylebox("panel","PopupMenu",panel(1.))
	t.set_stylebox("hover","PopupMenu",hot)
	t.set_color("font_color","PopupMenu",IVORY)
	t.set_color("font_hover_color","PopupMenu",BRASS)
	t.set_stylebox("panel","TooltipPanel",box(Color("#071423"),RULE,1,10,7))
	t.set_color("font_color","TooltipLabel",IVORY)
	for k in ["VScrollBar","HScrollBar"]:
		var track:=box(Color("#050f1c"),Color.TRANSPARENT,0,4,4)
		t.set_stylebox("scroll",k,track);t.set_stylebox("scroll_focus",k,track)
		for state in ["grabber","grabber_highlight","grabber_pressed"]:
			t.set_stylebox(state,k,box(Color("#aa8954") if state=="grabber" else BRASS,Color.TRANSPARENT,0,4,4))
	for k in ["HSeparator","VSeparator"]:
		t.set_stylebox("separator",k,box(Color("#a487556e"),Color.TRANSPARENT,0,0,0))
		t.set_constant("separation",k,1)
	t.set_stylebox("background","ProgressBar",box(Color("#283441"),Color.TRANSPARENT,0,0,0))
	t.set_stylebox("fill","ProgressBar",box(BRASS,Color.TRANSPARENT,0,0,0))
	t.set_stylebox("slider","HSlider",box(Color("#344652"),Color.TRANSPARENT,0,1,2))
	for state in ["grabber_area","grabber_area_highlight"]:
		t.set_stylebox(state,"HSlider",box(BRASS,Color.TRANSPARENT,0,1,2))
	common=t
	return t

# Original monoline navigation symbols. Rasterize once at high density.
const PATHS={
	"wheel":"<circle cx='12' cy='12' r='7.3'/><circle cx='12' cy='12' r='2'/><path d='M12 1v9m0 4v9M1 12h9m4 0h9M4 4l6.5 6.5m3 3L20 20M4 20l6.5-6.5m3-3L20 4'/>",
	"chart":"<path d='M2 5l7-3 6 3 7-3v17l-7 3-6-3-7 3zM9 2v17m6-14v17M4 13l3-3m10 4l3-4'/>",
	"save":"<path d='M5 3h14v18l-7-5-7 5zM9 8h6M9 11h4'/>",
	"chest":"<path d='M2 9h20v11H2zM2 9V7q0-3 4-3h12q4 0 4 3v2M6 4v16M18 4v16M10 9v4h4V9'/>",
	"book":"<path d='M2 4q6-2 10 2 5-4 10-2v15q-5-2-10 2-4-4-10-2zM12 6v15M5 9l4 1M5 12l4 1M15 10l4-1M15 13l4-1'/>",
	"fish":"<path d='M6 12Q13 2 22 12 13 22 6 12L2 8v8zM16 8q-3 4 0 8M10 8l2-3 3 2'/><circle cx='18.5' cy='11.5' r='.5'/>",
	"flag":"<path d='M5 22V2m0 2c6-5 8 5 16 0l-2 5 2 4c-8 5-10-5-16 0'/>",
	"stats":"<path d='M3 21h19M5 18v-7h3v7m3 0V7h3v11m3 0V3h3v15'/>",
	"back":"<path d='M11 4H4v16h7m-1-8h12m-5-5 5 5-5 5'/>",
	"settings":"<path d='M3 6h4m4 0h10M3 12h11m4 0h3M3 18h6m4 0h8'/><circle cx='9' cy='6' r='2'/><circle cx='16' cy='12' r='2'/><circle cx='11' cy='18' r='2'/>",
	"ship":"<path d='M2 16h20l-4 4H6zM12 2v14M4 14l6-10v10zM14 4q5 3 6 10h-6zM2 22q3-1 6 0t6 0 6 0'/>",
	"anchor":"<circle cx='12' cy='4' r='2'/><path d='M12 6v15M7 9h10M3 14q2 6 9 7 7-1 9-7M2 17l1-4 4 2m10 0 4-2 1 4'/>"
}
static func icon(key:String)->Texture2D:
	var spr:=C.sprite(key)
	if spr:return spr
	if not icons.has(key):
		var img:=Image.new()
		var svg:="<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 24 24' stroke='#e9c182' stroke-width='1.45' fill='none' stroke-linejoin='round' stroke-linecap='round'>"+str(PATHS[key])+"</svg>"
		img.load_svg_from_string(svg);img.generate_mipmaps();icons[key]=ImageTexture.create_from_image(img)
	return icons[key]

static func mark(b:Button,key:String):
	b.icon=C.sprite(key) if C.sprite(key)!=null else icon(key);b.add_theme_constant_override("icon_max_width",24)
	b.add_theme_constant_override("h_separation",12)

static func current(b:Button):
	b.add_theme_stylebox_override("disabled",build().get_stylebox("pressed","Button"))
	b.add_theme_color_override("font_disabled_color",BRASS)

static func inlay(frame:Control):
	frame.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func vignette(parent:Control)->ColorRect:
	var shade:=ColorRect.new()
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color=Color.BLACK
	C.backdrop(shade,"deck")
	shade.hide();return shade
