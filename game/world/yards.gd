extends RefCounted
# Each named yard builds a regional selection of the established hull patterns.
const HOME={"Port Royal":["jm",0,2],"Boston":["us",1,2],"London":["gb",3,2],"Cádiz":["es",5,3],"Amsterdam":["nl",4,2],"Salvador":["br",3,0],"Elmina":["gh",2,0],"Zanzibar":["tz",3,2],"Muscat":["om",2,3],"Kochi":["in",3,4],"Guangzhou":["cn",4,3],"Nagasaki":["jp",2,4],"Honolulu":["us",1,0]}
const CLASSIC=["Port Royal","Boston","Boston","London","Amsterdam","Cádiz","London"]
const GENERIC=["Coastal sloop","Shallop","Trading ketch","Merchantman","Fluyt","Fleet galleon","Escort"]
static var textures={}
static func stock(town:String)->Array:
	if HOME.has(town):return HOME[town].slice(1)
	return [0,1,2]
static func made(town:String,hull:int)->String:
	if HOME.has(town) and hull in stock(town):return town
	return CLASSIC[hull]
static func stamp(model,home:String):
	if not HOME.has(home):return
	var code:String=HOME[home][0]
	if not textures.has(code):
		var image=Image.new()
		var svg=FileAccess.get_file_as_string("res://globe/"+code+".flag")
		if image.load_svg_from_string(svg,.26)==OK:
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
		var mesh=PlaneMesh.new();mesh.orientation=PlaneMesh.FACE_Z;mesh.size=Vector2(size,size*.75);mesh.subdivide_width=9;mesh.subdivide_depth=2
		flag.mesh=mesh;model.add_child(flag);flag.position=mount+Vector3(size*.5,size*1.32,0)
		var cloth=ShaderMaterial.new();cloth.shader=preload("res://world/ensign.gdshader")
		cloth.set_shader_parameter("flag",textures[code]);flag.material_override=cloth
	# A small home port board fixed to the aft face of the staff.
	var plate=MeshInstance3D.new()
	var board=BoxMesh.new();board.size=Vector3(size*.98,size*.22,.065)
	plate.mesh=board;plate.material_override=wood;model.add_child(plate);plate.position=mount+Vector3(0,.55*size,0)
	var nameplate=Label3D.new()
	nameplate.text=home.to_upper();nameplate.font_size=40;nameplate.pixel_size=size*.0037
	nameplate.outline_size=0;nameplate.double_sided=false;plate.add_child(nameplate);nameplate.position.z=.036
