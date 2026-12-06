extends RefCounted
# Each named yard builds a regional selection of the established hull patterns.
const HOME={"Port Royal":["jm",0,2],"Boston":["us",1,2],"London":["gb",3,2],"Cádiz":["es",5,3],"Amsterdam":["nl",4,2],"Salvador":["br",3,0],"Elmina":["gh",2,0],"Zanzibar":["tz",3,2],"Muscat":["om",2,3],"Kochi":["in",3,4],"Guangzhou":["cn",4,3],"Nagasaki":["jp",2,4],"Honolulu":["us",1,0]}
const CLASSIC=["Port Royal","Boston","Boston","London","Amsterdam","Cádiz","London"]
const GENERIC=["Coastal sloop","Shallop","Trading ketch","Merchantman","Fluyt","Fleet galleon","Escort"]
static var textures={}
static func sells(town:String)->bool:return HOME.has(town)
static func stock(town:String)->Array:
	if HOME.has(town):return HOME[town].slice(1)
	return []
static func made(town:String,hull:int)->String:
	if HOME.has(town) and hull in stock(town):return town
	return CLASSIC[hull]
static func stamp(model,home:String):
	if not HOME.has(home):return
	var code:String=HOME[home][0]
	if not textures.has(code):
		var image=Image.new()
		var svg=FileAccess.get_file_as_string("res://globe/"+code+".flag")
		if code=="us":svg=american()
		if image.load_svg_from_string(svg,1. if code=="us" else .26)==OK:
			image.generate_mipmaps()
			textures[code]=ImageTexture.create_from_image(image)
	var hull:int=model.kind
	var size:float=clampf(float(model.BEAM[hull])*.17,.52,1.3)
	var height:float=float(model.deck_height())+float([.63,.62,1.36,4.32,4.54,5.89,4.61][hull])
	var mount=Vector3(.20*float(model.BEAM[hull]),height,float(model.LENGTH[hull])*.405)
	var staff=MeshInstance3D.new()
	var rod=CylinderMesh.new();rod.top_radius=.021;rod.bottom_radius=.034;rod.height=1.74*size+1.3;rod.radial_segments=8
	staff.mesh=rod;model.add_child(staff);staff.position=mount+Vector3.UP*(.87*size-.58)
	var wood=StandardMaterial3D.new();wood.albedo_color=Color("#4b3021");staff.material_override=wood
	if textures.has(code):
		var flag=MeshInstance3D.new()
		var mesh=PlaneMesh.new();mesh.orientation=PlaneMesh.FACE_Z;mesh.size=Vector2(size,size/(1.90 if code=="us" else 1.5));mesh.subdivide_width=20;mesh.subdivide_depth=5
		mesh.center_offset=Vector3(size*.5,0.,0.)
		flag.name="YardEnsign";flag.mesh=mesh;model.add_child(flag);flag.position=mount+Vector3(0,size*1.32,0)
		flag.extra_cull_margin=size
		var cloth=ShaderMaterial.new();cloth.shader=preload("res://world/ensign.gdshader")
		cloth.set_shader_parameter("flag",textures[code]);cloth.set_shader_parameter("span",size);flag.material_override=cloth
		for m in model.find_children("*","MeshInstance3D",true,false):
			if m.get_script()==preload("res://art/atlantic_fleet/ensign.gd"):
				# Keep the masthead hoist. Match the stern
				# colors and response, including falling slack in a calm.
				m.mesh=mesh;m.material_override=cloth
				m.set_meta("flag_ref",weakref(flag))
	paint(model,home)
static func american()->String:
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="570" height="300" viewBox="0 0 741 390">'
	for k in 13:svg+='<rect x="0" y="%d" width="741" height="30" fill="%s"/>'%[k*30,"#b22234" if k%2==0 else "#ffffff"]
	svg+='<rect x="0" y="0" width="296.4" height="210" fill="#3c3b6e"/>'
	for row in 9:
		for j in 6-row%2:
			var x:float=(1+row%2+2*j)*24.7
			svg+='<polygon fill="white" points="'
			for i in 10:
				var a:=TAU*i/10.
				var r:=12. if i%2==0 else 4.58
				svg+='%.2f,%.2f '%[x+r*sin(a),21.*(row+1)-r*cos(a)]
			svg+='"/>'
	return svg+'</svg>'
static func fly(model,angle:float,ms:float,dt:float):
	var flag:=model.get_node_or_null("YardEnsign") as MeshInstance3D
	if not flag:return
	var force:float=lerpf(float(flag.get_meta("wind",ms)),ms,1.-exp(-dt*4.))
	if ms>.12:
		var goal:float=-PI*.5-angle
		flag.rotation.y=lerp_angle(flag.rotation.y,goal,1.-exp(-dt*4.)) if flag.has_meta("wind") else goal
	flag.set_meta("wind",force)
	var phase:float=fposmod(float(flag.get_meta("phase",0.))+dt*minf(19.,2.3*force),TAU*2.)
	flag.set_meta("phase",phase)
	flag.material_override.set_shader_parameter("phase",phase)
	flag.material_override.set_shader_parameter("lift",1.-exp(-force*.49))

static var lettering={}
static var masks={}
static func paint(model,home:String):
	if masks.is_empty():masks=JSON.parse_string(FileAccess.get_file_as_string("res://world/letters.json"))
	if not lettering.has(home):
		var im:=Image.new()
		im.load_png_from_buffer(Marshalls.base64_to_raw(masks[home]));im.generate_mipmaps()
		lettering[home]=ImageTexture.create_from_image(im)
	var i:int=model.kind
	var height:float=[1.39,.90,2.07,2.66,3.74,4.83,3.16][i]
	var width:float=[.98,.62,.86,1.95,2.15,2.40,2.10][i]
	for m in model.find_children("*","MeshInstance3D",true,false):
		var id:=str(m.name)
		if id not in ["Stem keel and counter","Carvel shell and garboards","ClinkerShell","RabbetedStemsAndKeel","CarvelHull","Stern_lights_and_carving","Keel_stem_and_counter","Spanish_stern_gallery","Mesh","Sailing_hull"]:continue
		var tr:Transform3D=model.global_transform.affine_inverse()*m.global_transform
		if (tr*m.get_aabb()).end.z<float(model.LENGTH[i])*.43:continue
		var ink:=ShaderMaterial.new()
		ink.shader=preload("res://world/stern_paint.gdshader")
		ink.set_shader_parameter("letters",lettering[home])
		ink.set_shader_parameter("frame",tr)
		var offset:=0.
		var breadth:=width
		if id!="Mesh":
			if i==0:offset=.53;breadth=.68
			if i==1:offset=.26;breadth=.31
			if i==2:offset=.67
		ink.set_shader_parameter("side",offset)
		var h:float=1.23 if i==2 and id=="Mesh" else height
		if i==3:h=2.26
		if i==5:h=4.07
		ink.set_shader_parameter("panel",Vector4(breadth,minf(breadth*.23,breadth/lettering[home].get_width()*lettering[home].get_height()),h,model.LENGTH[i]*.39))
		m.material_overlay=ink
