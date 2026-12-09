extends RefCounted
# Shared, cached nine-slice brass work for the live instruments. The dark
# centre stretches while the cut corners and fine edge retain their weight.
const FontFace=preload("res://assets/title.ttf")
const Gold=Color("#ffdb93")
const Cream=Color("#fff3d9")
static var borders:Dictionary={}
static var textures:Dictionary={}
const Shapes={
	"rope_hook":'<g transform="rotate(35 12 12)"><path d="M12 6v11a4 4 0 0 1-8 0v-3l2 2M12 7h2" stroke="#593113" stroke-width="3"/><path d="M12 6v11a4 4 0 0 1-8 0v-3l2 2M12 7h2" stroke="url(#m)" stroke-width="1.7"/><circle cx="12" cy="4" r="2.3" stroke="url(#m)"/><path d="M11.5 8v9" stroke-width=".5" stroke="#fff7d0"/></g>',
	"wood_mallet":'<g transform="rotate(40 12 12)" stroke="#422412" stroke-width=".5"><rect x="10" y="5" width="3.5" height="19" rx=".7" fill="#96582e"/><path d="M11 7v16m1-11v6" stroke="#e39f65"/><path d="M5 2h13l2 2v5H5L3 7V4Z" fill="#916243"/><path d="M4 2h14l2 2H6Z" fill="#e4ba89"/><path d="M5 4v5L3 7V3Z" fill="#704321"/><path d="M7 4v5m10-5v5" stroke="#352c26" stroke-width="1.5"/><path d="M9 5h7m-5 2h3" stroke="#bc9464"/></g>',
	"wool_coat":'<g stroke="#493620" stroke-width=".5"><path d="m8 3 4 2 4-2 4 2 3 12-3 1-3-8 1 12H6L7 10l-3 8-3-1L4 5Z" fill="#7c694c"/><path d="M8 3 12 5 16 3 12 13Z" fill="#e3ddc8"/><path d="M7 4 9 2l3 11-5-6 2-1Zm10 0-2-2-3 11 5-6-2-1Z" fill="#ab9472"/><path d="M12 13v9M8 14l-1 6m9-6 1 6M2 15l3 1m14 0 3-1" fill="none"/><path d="M6 17h4m4 0h4" stroke="#b2976c"/><path d="M11 12v7m2-7v7" stroke="#ffcf73" stroke-width=".8" stroke-dasharray="1 2"/></g>',
	"pin":'<path d="M12 22S5 14 5 9a7 7 0 0 1 14 0c0 5-7 13-7 13Z" fill="url(#m)"/><circle cx="12" cy="9" r="3.3" stroke="none" fill="#101a25"/>',
	"cloud":'<path d="M5 18C0 18 0 10 5 10 6 3 16 3 17 9 24 8 25 18 19 18Z" stroke="#ffefdf" fill="url(#w)"/>',
	"rain":'<path d="M5 14C0 14 0 7 5 7 7 1 15 1 17 6 24 6 25 14 19 14Z" fill="url(#w)" stroke="#d5e0f2"/><path d="M7 17l-2 4m7-4-2 4m7-4-2 4" stroke="#9ae1fe"/>',
	"date":'<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M7 2v6m10-6v6M3 10h18M7 14h1m4 0h1m4 0h1M7 18h1m4 0h1m4 0h1"/>',
	"clock":'<circle cx="12" cy="12" r="9.5"/><path d="M12 5v7l5 3"/>',
	"temp":'<path d="M9 14V5a3 3 0 0 1 6 0v9a5 5 0 1 1-6 0Z"/><circle cx="12" cy="18" r="1.7" fill="#ffcb62"/><path d="M12 16V9m5-4h2m-2 4h2"/>',
	"heading":'<circle cx="12" cy="12" r="8.6"/><circle cx="12" cy="12" r="6.5" stroke-width=".55"/><path d="M5 5l14 14M5 19 19 5" stroke-width=".6"/><path d="M12 .7 13.6 10.4 23.3 12 13.6 13.6 12 23.3 10.4 13.6 .7 12 10.4 10.4Z" fill="url(#m)" stroke-width=".55"/><circle cx="12" cy="12" r="1.25" fill="#1d2023"/>',
	"speed":'<path d="M2 19h20l-4 3H5Z" fill="url(#w)" stroke="none"/><path d="M12 1v16M10 5 3 17h7Zm4-1q6 5 7 13h-7Z" fill="url(#w)" stroke="#e8e0cc" stroke-width=".7"/>',
	"wind":'<path d="M2 8h10a3 3 0 1 0-3-3M1 12h18a3.5 3.5 0 1 0-3-5M3 16h11a3 3 0 1 1-3 3"/>',
	"sail":'<path d="M2 20h20l-4 2H4Zm9-17L3 18h8Zm3-1q0 8 7 15l-7 1Z" fill="url(#m)" stroke-width=".65"/>',
	"sheet":'<path d="M2 22l5-5a8.8 8.8 0 1 1 3.5 2M5 6l-1-1m15 2 2-2m-2 12 2 2"/><circle cx="12" cy="11" r="5.5"/><circle cx="12" cy="11" r="3"/>',
	"health":'<path d="M9 2h6v7h7v6h-7v7H9v-7H2V9h7Z" fill="#d6352a" stroke="#ff9172" stroke-width="1.15"/>',
	"hunger":'<path d="M3 2v6l3 3 3-3V2M6 2v20M17 10v12"/><ellipse cx="17" cy="6.7" rx="3.4" ry="5" fill="url(#m)"/>',
	"thirst":'<path d="M12 1C10 6 5 11 5 15a7 7 0 1 0 14 0c0-4-5-9-7-14Z" fill="#008ad8" stroke="#6fdbff"/><path d="M8 15q0 3 3 4" stroke="#f2fffb"/>',
	"hook":'<circle cx="15" cy="3.5" r="2.1"/><path d="M15 6v10a6 6 0 1 1-12 0v-4l3 3M15 9l4-3"/>',
	"reel":'<ellipse cx="8" cy="12" rx="4" ry="8"/><ellipse cx="16" cy="12" rx="4" ry="8"/><path d="M8 4h8M8 20h8M2 12h20M15 8h-5m0 8h5M20 12v6h2"/>',
	"catch":'<path d="M2 6l6 4q8-6 15 2-7 8-15 2l-6 4 2-6Z" fill="url(#m)" stroke-width=".7"/><circle cx="18" cy="11" r="1" fill="#101923" stroke="none"/>'
}
static func plate(active:=false,h:=10.,v:=5.)->StyleBoxTexture:
	var key:=Vector3(h,v,int(active))
	if borders.has(key):return borders[key]
	var svg:String="""<svg width="88" height="72" viewBox="0 0 88 72" xmlns="http://www.w3.org/2000/svg">
	<defs><linearGradient id="plate" x1="0%" y1="0%" x2="0%" y2="100%">
	<stop offset="0%" stop-color="#283648"/><stop offset="17%" stop-color="#0c1b2c"/><stop offset="65%" stop-color="#030d18"/><stop offset="100%" stop-color="#10212b"/></linearGradient>
	<linearGradient id="metal" x1="0%" y1="0%" x2="0%" y2="100%">
	<stop offset="0%" stop-color="#fff2bd"/><stop offset="45%" stop-color="#ad7744"/><stop offset="72%" stop-color="#deae69"/><stop offset="100%" stop-color="#ffdfa0"/></linearGradient></defs>
	<path d="M10 2H78L86 10V62L78 70H10L2 62V10Z" fill="url(#plate)" fill-opacity=".97" stroke="#02060b" stroke-width="4"/>
	<path d="M10 2H78L86 10V62L78 70H10L2 62V10Z" stroke="url(#metal)" stroke-width="1.25" fill="none"/>
	<path d="M11 4H77L84 11V61L77 68H11L4 61V11Z" stroke="#725638" stroke-opacity=".65" stroke-width=".8" fill="none"/></svg>"""
	if active:
		svg=svg.replace("#283648","#ffe487").replace("#0c1b2c","#71451a").replace("#10212b","#cd801f").replace("#725638","#ffb52b").replace('stroke-width="1.25"','stroke-width="3.5"').replace('stroke-width=".8"','stroke-width="3"')
	var img:=Image.new();img.load_svg_from_string(svg)
	var skin:=StyleBoxTexture.new();skin.texture=ImageTexture.create_from_image(img)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		skin.set_texture_margin(side,11.)
		skin.set_content_margin(side,h if side in [SIDE_LEFT,SIDE_RIGHT] else v)
	borders[key]=skin
	return skin

static func symbol(key:String)->Texture2D:
	if not Shapes.has(key):return preload("res://ui/maritime.gd").icon(key)
	if not textures.has(key):
		var svg:String="""<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24" fill="none" stroke="#f3c47b" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"><defs>
		<linearGradient id="m" x1="0%" y1="0%" x2="0%" y2="100%"><stop offset="0%" stop-color="#fff4c9"/><stop offset="60%" stop-color="#f8c867"/><stop offset="100%" stop-color="#af6a22"/></linearGradient>
		<linearGradient id="w" x1="0%" y1="0%" x2="0%" y2="100%"><stop offset="0%" stop-color="#ffffff"/><stop offset="100%" stop-color="#b6b6bb"/></linearGradient></defs>"""+Shapes[key]+"</svg>"
		var im:=Image.new();im.load_svg_from_string(svg);im.generate_mipmaps()
		textures[key]=ImageTexture.create_from_image(im)
	return textures[key]

static func icon(parent:Control,key:String,width:float)->TextureRect:
	var view:=TextureRect.new();view.texture=symbol(key)
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size=Vector2(width,width);view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(view);return view

static func text(parent:Control,value:String,pt:int,tint:=Cream)->Label:
	var l:=Label.new();l.text=value;l.add_theme_font_override("font",preload("res://ui/cinematic.gd").display() if pt>=14 else FontFace)
	l.add_theme_font_size_override("font_size",pt);l.add_theme_color_override("font_color",tint)
	l.add_theme_color_override("font_shadow_color",Color("#000710"));l.add_theme_constant_override("shadow_offset_y",1)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l);return l

static func rail(parent:Control,h:float,v:float)->PanelContainer:
	var panel:=PanelContainer.new();panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",plate(false,h,v))
	parent.add_child(panel);return panel

static func meter(parent:Control,color:Color,height:=10.)->ProgressBar:
	var bar:=ProgressBar.new();bar.show_percentage=false;bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y=height;bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER;bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var trench:=StyleBoxFlat.new();trench.bg_color=Color("#030811");trench.set_corner_radius_all(4)
	trench.border_color=Color("#605745");trench.set_border_width_all(1)
	bar.add_theme_stylebox_override("background",trench)
	var fill:=StyleBoxFlat.new();fill.bg_color=color;fill.set_corner_radius_all(4);fill.border_width_top=2;fill.border_width_bottom=2
	fill.border_color=Color("#ffffff66");fill.border_blend=true
	bar.add_theme_stylebox_override("fill",fill);parent.add_child(bar)
	var shine:=ColorRect.new();shine.color=Color("#ffffff5e");shine.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shine.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE);shine.offset_left=3;shine.offset_top=1;shine.offset_bottom=3;shine.offset_right=-3;bar.add_child(shine)
	return bar
