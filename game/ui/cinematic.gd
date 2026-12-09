extends RefCounted
# Independent artwork and controls. The assets contain no specimen values.
const Face=preload("res://assets/title.ttf")
const GOLD=Color("#ffdc92")
const WHITE=Color("#fff4e0")
const OUTFIT=["ration","water","pole","hook","mallet","lantern","coat","candle","bait","charcoal","cask","chest"]
static var emphasis:FontVariation
static func display()->FontVariation:
	if not emphasis:
		emphasis=FontVariation.new()
		emphasis.base_font=Face;emphasis.variation_embolden=.48
	return emphasis

static var plates:={}
static var cuts:={}
static var frames:={}

static func load_plate(key:String)->Texture2D:
	if not plates.has(key):
		var im=Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://ui/plates/"+key+".webp"))!=OK:return null
		im.generate_mipmaps()
		plates[key]=ImageTexture.create_from_image(im)
	return plates[key]

static func sprite(key:String,outfit:=false)->Texture2D:
	var id:=("item/" if outfit else "ui/")+key
	if plates.has(id):return plates[id]
	if cuts.is_empty():cuts=JSON.parse_string(FileAccess.get_file_as_string("res://ui/plates/sprites.json"))
	if not outfit and not cuts.has(key):return null
	var tex:=AtlasTexture.new()
	tex.atlas=load_plate("outfit" if outfit else "engraving")
	tex.filter_clip=true
	if outfit:
		var index:=OUTFIT.find(key)
		var bounds:=[0,362,724,1086,1448]
		if index>=8:bounds=[0,372,730,1060,1448]
		tex.region=Rect2(bounds[index%4],floori(index/4.)*362,bounds[index%4+1]-bounds[index%4],362)
	else:
		var r:Array=cuts[key];tex.region=Rect2(r[0],r[1],r[2],r[3])
	plates[id]=tex
	return tex

static func frame(kind:="panel",h:=12.,v:=8.)->StyleBoxTexture:
	var id=[kind,h,v]
	if frames.has(id):return frames[id]
	var active:=kind in ["selected","trade","current"]
	var glass:=kind in ["rail","row","tile","dim"]
	var rgb:Dictionary={
		"panel":["#142435","#06111b","#040b12"],"rail":["#0c1826","#030c16","#060c10"],
		"row":["#152636","#061320","#081119"],"tile":["#101b25","#030911","#081723"],
		"dim":["#192029","#0d1722","#131a25"],"selected":["#75501c","#241d13","#614118"],
		"trade":["#579030","#163f19","#113215"]}
	var shades:Array=rgb.get(kind,rgb["rail"])
	var edge:="#ffcf6c" if active else "#77909e" if glass else "#c69a57"
	var svg="""<svg width="160" height="128" viewBox="0 0 160 128" xmlns="http://www.w3.org/2000/svg"><defs>
	<linearGradient id="wash" x2="0" y2="1"><stop stop-color="%s"/><stop offset=".2" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>
	<linearGradient id="bronze" x2="1" y2=".18"><stop stop-color="%s"/><stop offset=".23" stop-color="#fff4d0"/><stop offset=".48" stop-color="#99713b"/><stop offset=".81" stop-color="#fff2c7"/><stop offset="1" stop-color="%s"/></linearGradient>
	<radialGradient id="shine"><stop stop-color="#fff9c1"/><stop offset=".22" stop-color="#ffc542" stop-opacity=".77"/><stop offset="1" stop-color="#eb8309" stop-opacity="0"/></radialGradient></defs>
	<path id="rim" d="M14 4H146Q148 11 156 14V114Q148 117 146 124H14Q11 117 4 114V14Q11 11 14 4Z" fill="url(#wash)" fill-opacity=".94" stroke="#040607" stroke-width="4"/>
	<path d="M14 4H146Q148 11 156 14V114Q148 117 146 124H14Q11 117 4 114V14Q11 11 14 4Z" fill="none" stroke="url(#bronze)" stroke-width="%s" stroke-opacity="%s"/>
	<path d="M16 7H144Q147 14 153 16V112Q147 114 144 121H16Q14 115 7 112V16Q14 13 16 7Z" stroke="%s" stroke-opacity=".38" fill="none" stroke-width="1"/>
	"""%[shades[0],shades[1],shades[2],edge,edge,"2.2" if active else "1.1","1" if active else ".41" if glass else ".86",edge]
	if active:
		svg+='''<path d="M15 5H145L155 15V113L145 123H15L5 113V15Z" fill="none" stroke="#ffb12c" stroke-width="6" stroke-opacity=".36"/>
		<ellipse cx="55" cy="5" rx="47" ry="11" fill="url(#shine)"/><ellipse cx="98" cy="123" rx="52" ry="11" fill="url(#shine)"/>'''
	if kind in ["tab","current"]:
		var lit:=kind=="current"
		svg="""<svg width="160" height="128" xmlns="http://www.w3.org/2000/svg"><defs>
		<linearGradient id="night" x2="0" y2="1"><stop stop-color="#1a2a3b" stop-opacity=".86"/><stop offset=".55" stop-color="#06111c" stop-opacity=".96"/><stop offset="1" stop-color="%s"/></linearGradient>
		<radialGradient id="glow"><stop stop-color="#fff7ba"/><stop offset=".2" stop-color="#ffca56" stop-opacity=".84"/><stop offset="1" stop-color="#ffa21b" stop-opacity="0"/></radialGradient>
		</defs><path d="M7 2H153L159 124H1Z" fill="url(#night)" stroke="%s" stroke-opacity=".65" stroke-width="1"/>"""%["#69401e" if lit else "#04101c","#f0cc7d" if lit else "#52616f"]
		if lit:svg+='<ellipse cx="80" cy="123" rx="85" ry="20" fill="url(#glow)"/><path d="M1 124H159" stroke="#ffdb88" stroke-width="3"/>'
	if kind=="rail" and h>=22.:
		svg="""<svg width="160" height="128" xmlns="http://www.w3.org/2000/svg"><defs>
		<linearGradient id="bg"><stop stop-color="#020813" stop-opacity=".74"/><stop offset=".54" stop-color="#040e17" stop-opacity=".92"/><stop offset="1" stop-color="#030914" stop-opacity=".72"/></linearGradient>
		<linearGradient id="rule"><stop stop-color="#9b7f51" stop-opacity="0"/><stop offset=".48" stop-color="#c4ab80"/><stop offset="1" stop-color="#908264" stop-opacity="0"/></linearGradient>
		</defs><rect width="160" height="128" fill="url(#bg)"/><path d="M5 125H155" stroke="url(#rule)" stroke-width="1.1"/>"""
	var im:=Image.new()
	im.load_svg_from_string(svg+"</svg>")
	# Grain is baked once per skin. Never run a material on individual text glyphs.
	var rng:=RandomNumberGenerator.new();rng.seed=1691
	for y in 128:
		for x in 160:
			var c:=im.get_pixel(x,y)
			var dust:=rng.randf_range(-.012,.012)
			im.set_pixel(x,y,Color(c.r+dust,c.g+dust,c.b+dust,c.a))
	var box:=StyleBoxTexture.new();box.texture=ImageTexture.create_from_image(im)
	for side in 4:
		box.set_texture_margin(side,16)
		box.set_expand_margin(side,2)
		box.set_content_margin(side,h if side<3 and side!=1 else v)
	frames[id]=box;return box

static func art(parent:Control,tex:Texture2D,w:float,h:float)->TextureRect:
	var s:=TextureRect.new();parent.add_child(s);s.texture=tex
	s.custom_minimum_size=Vector2(w,h);s.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s.mouse_filter=Control.MOUSE_FILTER_IGNORE
	s.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return s

static func backdrop(parent:Control,key:="harbor",tint:=Color.WHITE)->TextureRect:
	var s:=art(parent,load_plate(key),0,0)
	s.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;s.modulate=tint
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.move_child(s,0)
	return s

static func card(parent:Control,width:=0.,kind:="panel",padding:=14.,vertical:=11.)->VBoxContainer:
	var p:=PanelContainer.new();parent.add_child(p)
	p.add_theme_stylebox_override("panel",frame(kind,padding,vertical))
	p.custom_minimum_size.x=width
	if width==0.:p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var col:=VBoxContainer.new();p.add_child(col);col.add_theme_constant_override("separation",6)
	return col

static func rule(parent:Control):
	var bar:=Control.new();parent.add_child(bar)
	bar.custom_minimum_size.y=9;bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func():
		var c:=Vector2(bar.size.x*.5,4.)
		for d in [-1,1]:
			bar.draw_line(c+Vector2(9*d,0),c+Vector2(c.x*.94*d,0),Color("#ae8d57aa"),1.,true)
			bar.draw_circle(c+Vector2(8*d,0),1.35,GOLD)
		bar.draw_polyline(PackedVector2Array([c-Vector2(4,0),c-Vector2(0,3),c+Vector2(4,0),c+Vector2(0,3),c-Vector2(4,0)]),GOLD,1.1,true)
	)

static func stamp(parent:Control,g)->HBoxContainer:
	var p:=PanelContainer.new();parent.add_child(p);p.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel",frame("panel",14,9))
	var row:=HBoxContainer.new();p.add_child(row);row.add_theme_constant_override("separation",8)
	art(row,sprite("pin"),19,21)
	var location:Label=g.ui.label(row,"",16)
	location.custom_minimum_size.x=110;location.clip_text=true;location.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(VSeparator.new());art(row,sprite("coins"),28,22)
	var money:Label=g.ui.label(row,"",16)
	var refresh:=func():
		if not is_instance_valid(g) or not is_instance_valid(g.econ) or g.atlas.ports.is_empty():return
		location.text=g.atlas.ports[g.last_port].name if g.tied or g.ashore else "Under way"
		location.tooltip_text=location.text
		money.text=preload("res://provisions.gd").silver(roundi(g.econ.money*2.))+" silver"
	p.visibility_changed.connect(refresh);refresh.call()
	return row

static func header(parent:Control,g,section:String)->HBoxContainer:
	var row:=HBoxContainer.new();parent.add_child(row)
	row.add_theme_constant_override("separation",0)
	var logo:=PanelContainer.new();row.add_child(logo);logo.add_theme_stylebox_override("panel",frame("tab",10,0))
	art(logo,sprite("brand"),216,67)
	var spacer:=Control.new();row.add_child(spacer);spacer.custom_minimum_size.x=5
	var pages:=[["Inventory","bag","inventory"],["Cargo","crate","manifest"],["Fishing","fish","fishing_guide"],["Map","chart","chart"],["Reputation","flag","reputation"],["Career","career","statistics"],["Settings","settings","settings"]]
	if section in ["shop","clerk","catalog","yard"]:pages=[[{"catalog":"Catalogue","shop":"Provisions","clerk":"Freight Office","yard":"Shipyard"}[section],"ship" if section in ["catalog","yard"] else "chest",section]]+pages.slice(0,2)+pages.slice(4,6)
	for rec in pages:
		var b:=Button.new();row.add_child(b);b.text=rec[0];b.icon=sprite(rec[1])
		b.custom_minimum_size=Vector2(83,62);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("icon_disabled_color",Color.WHITE)
		if section in ["catalog","yard","clerk","shop"]:
			b.vertical_icon_alignment=VERTICAL_ALIGNMENT_CENTER;b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("h_separation",6);b.custom_minimum_size.y=44;b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		else:
			b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width",29);b.add_theme_font_size_override("font_size",16)
		b.add_theme_constant_override("v_separation",1)
		b.add_theme_font_override("font",display())
		b.add_theme_stylebox_override("normal",frame("tab",7,3))
		b.disabled=section==rec[2] or not g.active
		if section!=rec[2]:b.visibility_changed.connect(func():
			if is_instance_valid(g):b.disabled=not g.active
		)
		if section==rec[2]:
			b.add_theme_stylebox_override("disabled",frame("current",7,3));b.add_theme_color_override("font_disabled_color",GOLD)
		b.pressed.connect(navigate.bind(g,rec[2]))
	var badge:=stamp(row,g)
	var wallet:Control=badge.get_parent()
	wallet.visible=g.active;row.visibility_changed.connect(func():
		if is_instance_valid(g):wallet.visible=g.active
	)
	return row

static func navigate(g,action:String):
	if not g.active:return
	g.resume()
	match action:
		"inventory":g.open_inventory()
		"manifest":g.open_desk("manifest")
		"chart":g.chart()
		_:g.menu(action)

static func screen(node:PanelContainer):
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box:=StyleBoxEmpty.new();box.set_content_margin_all(20);box.content_margin_top=10;node.add_theme_stylebox_override("panel",box)
