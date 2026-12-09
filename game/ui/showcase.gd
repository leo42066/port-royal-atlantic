extends RefCounted
const Fleet=preload("res://fleet.gd")
const Response=preload("res://sail_response.gd")
const C=preload("res://ui/cinematic.gd")
const Builder=preload("res://world/yards.gd")
const Rig=preload("res://career/ledger.gd")
const Weight=preload("res://ui/weight.gd")
const HEIGHT=[10.27,6.52,14.29,22.26,25.25,33.96,30.85]
static var ship_icons:={}
static var finish:ShaderMaterial

static func icon(id:int)->Texture2D:
	if not ship_icons.has(id):
		var im:=Image.new()
		var path:="res://ui/plates/hull-%d.png"%id
		if not FileAccess.file_exists(path):return C.sprite("ship")
		if im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK:return C.sprite("ship")
		im.generate_mipmaps();ship_icons[id]=ImageTexture.create_from_image(im)
	return ship_icons[id]

static func studio(parent:Node,id:int,home:String,pixels:Vector2i)->SubViewport:
	var vp:=SubViewport.new();vp.name="ShipStudio";vp.own_world_3d=true;vp.size=pixels;vp.transparent_bg=true
	vp.msaa_3d=Viewport.MSAA_4X
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	parent.add_child(vp)
	var model=Fleet.new();model.name="Hull";vp.add_child(model)
	model.build(id);preload("res://art/fleet_detail.gd").inspect(model,pixels.y);model.animate(.02,.41,1.84,1.,0.)
	Builder.fit_ensign(model,home);Builder.fly(model,1.8,5.,0.)
	var h:float=HEIGHT[id]
	var cam:=Camera3D.new();vp.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=h*(1.28 if pixels.x<500 else 1.116)
	var focus:=Vector3.UP*h*(.418 if pixels.x<500 else .465)
	if pixels.x>=500:focus+=Vector3(0.,0.,-.055*h)
	cam.position=focus+Vector3(-74.,8.,-11. if pixels.x>=500 else -17.);cam.look_at_from_position(cam.position,focus,Vector3.UP);cam.current=true
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color.TRANSPARENT
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#ccdef9");env.ambient_light_energy=.43
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC;env.tonemap_exposure=.89;cam.environment=env
	var key:=DirectionalLight3D.new();vp.add_child(key);key.rotation_degrees=Vector3(-32.,-57.,0.)
	key.light_color=Color("#ffdfb4");key.light_energy=.63;key.shadow_enabled=true
	key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance=120.;key.shadow_normal_bias=.55;key.shadow_bias=.045
	var rim:=DirectionalLight3D.new();vp.add_child(rim);rim.rotation_degrees=Vector3(-16.,135.,0.)
	rim.light_color=Color("#ffbe78");rim.light_energy=.38
	return vp

static func glaze()->ShaderMaterial:
	if finish:return finish
	finish=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code="""shader_type canvas_item;
	render_mode unshaded;
	void fragment(){
		float y=.909+.0015*sin(UV.x*235.)+.0007*sin(UV.x*519.);
		vec2 uv=UV;
		if(uv.y>y){
			uv.y=y-(uv.y-y)*1.61;
			uv.x+=.004*sin(UV.y*412.)+.008*sin(UV.y*936.)+.0015*cos(UV.x*72.);
		}
		vec4 c=texture(TEXTURE,uv);
		c.rgb=clamp((c.rgb-.3)*1.13+.263,vec3(0.),vec3(1.));
		if(UV.y>y){
			c.rgb=mix(c.rgb,vec3(.035,.16,.21),.41);
			c.a*=.64*(1.-smoothstep(y,1.,UV.y))*(.8+.2*cos(990.*UV.y));
		}
		COLOR=c;
	}"""
	finish.shader=shader
	return finish

static func text(d,par:Control,label:String,pt:int=16,color:=C.WHITE)->Label:
	var node:Label=d.ui.label(par,label,pt,color)
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return node

static func section(d,parent:Control,key:String,heading:String)->VBoxContainer:
	var card:=C.card(parent,0,"panel",11,9);card.add_theme_constant_override("separation",3)
	var title:=HBoxContainer.new();card.add_child(title)
	C.art(title,C.sprite(key),27,26);text(d,title,heading,20,C.WHITE)
	C.rule(card);return card

static func stat(d,box:Control,label:String,value:String):
	var row:=HBoxContainer.new();box.add_child(row)
	var icon:String={"Length":"chart","Beam":"wheel","Masts":"ship","Full sail":"ship","Turn rate":"wheel","Hold":"crate","Rated":"cask","Hull price":"coins"}.get(label,"ship")
	C.art(row,C.sprite(icon),19,19)
	var name:=text(d,row,label,16);name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var amount:=text(d,row,value,16,C.WHITE);amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

static func present(d,id:int,home:String):
	var host:=Control.new();d.stage.add_child(host);host.size_flags_vertical=Control.SIZE_EXPAND_FILL
	host.custom_minimum_size=Vector2(420,228);host.clip_contents=true
	var vp:=studio(host,id,home,Vector2i(1384,800))
	var pic:=C.art(host,vp.get_texture(),0,0);pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;pic.material=glaze()
	var plaque:=PanelContainer.new();host.add_child(plaque);plaque.position=Vector2(5,5)
	plaque.add_theme_stylebox_override("panel",C.frame("rail",12,5))
	var keyline:=HBoxContainer.new();plaque.add_child(keyline);keyline.add_theme_constant_override("separation",9)
	C.art(keyline,C.sprite("ship"),30,36)
	var nameplate:=VBoxContainer.new();keyline.add_child(nameplate);nameplate.add_theme_constant_override("separation",1)
	for line in [[Fleet.NAMES[id],26,C.WHITE],[Rig.RIG[id],16,C.GOLD]]:
		var t:=text(d,nameplate,line[0],line[1],line[2]);t.add_theme_constant_override("outline_size",4)
		t.add_theme_color_override("font_outline_color",Color("#04101bf0"))
	if d.page=="catalog":
		for dir in [-1,1]:
			var arrow:=Button.new();host.add_child(arrow);arrow.text="‹" if dir<0 else "›"
			arrow.add_theme_font_size_override("font_size",35)
			arrow.set_anchors_preset(Control.PRESET_CENTER_LEFT if dir<0 else Control.PRESET_CENTER_RIGHT)
			arrow.offset_left=2 if dir<0 else -42;arrow.offset_right=42 if dir<0 else -2
			arrow.offset_top=-27;arrow.offset_bottom=27;arrow.tooltip_text="Previous ship" if dir<0 else "Next ship"
			arrow.pressed.connect(func():d.action.emit("catalog_hull",posmod(id+dir,7)))
	var spin:=HSlider.new();host.add_child(spin);spin.max_value=360.
	spin.set_anchors_preset(Control.PRESET_CENTER_BOTTOM);spin.offset_left=-95;spin.offset_right=95;spin.offset_top=-23;spin.offset_bottom=-4
	spin.accessibility_name="Rotate ship preview";spin.tooltip_text="Rotate ship"
	spin.value_changed.connect(func(x):vp.get_node("Hull").rotation.y=deg_to_rad(x);vp.render_target_update_mode=SubViewport.UPDATE_ONCE)
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	var row:=HBoxContainer.new();d.stage.add_child(row);row.add_theme_constant_override("separation",6)
	var dimensions:=section(d,row,"wheel","Specifications")
	stat(d,dimensions,"Length","%.1f m"%Fleet.LENGTH[id]);stat(d,dimensions,"Beam","%.2f m"%Fleet.BEAM[id])
	stat(d,dimensions,"Masts",str(maxi(1,Fleet.MASTS[id].size())))
	var response:=section(d,row,"ship","Performance")
	var pace:float=Response.target(Fleet.LENGTH[id],6.3,1.,1.,1.,0.)*float(Response.spec(id).get("speed",1.))*1.94384
	var yaw:float=rad_to_deg(Response.rudder(id,2.9,0.))
	stat(d,response,"Full sail","%.1f kn"%pace)
	stat(d,response,"Turn rate","%.1f°/s"%yaw)
	text(d,response,"12.2 kn wind  ·  Unladen",14,C.GOLD)
	response.tooltip_text="Target speed at full drive and optimum trim. Turn rate at full rudder with at least 2.9 m/s of way."
	var cargo:=section(d,row,"crate","Capacity")
	stat(d,cargo,"Hold","%d slots"%Fleet.SLOTS[id])
	stat(d,cargo,"Rated",Weight.grams(Fleet.SLOTS[id]*30000.))
	stat(d,cargo,"Hull price","%d silver"%Fleet.PRICES[id] if id!=6 else "Service only")
