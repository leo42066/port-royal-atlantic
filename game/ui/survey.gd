extends RefCounted
# Read-only buffers for the pilot's chart. Never retarget the active ocean's
# clipmap when the player pans to a distant port.
const MIN_ZOOM:=.18
const LIMIT:=12
const RADIUS:=769.
const GRID:=512
var material:=ShaderMaterial.new()
var coast:ImageTexture
var coast_bounds:=Rect2i()
var ports:ImageTexture
var grades:ImageTexture
var builds:=0
var sheets:=0
var latest_ports:=[]
var world_shade:=ShaderMaterial.new()

func _init():
	var ink:=Shader.new()
	ink.code=FileAccess.get_file_as_string("res://ui/depth.gdshader")
	material.shader=ink
	world_shade.shader=ink
	world_shade.set_shader_parameter("distant",true)

func overview(a,focus:Vector2,paper:Vector2,z:float):
	var t=a.terrain_source
	world_shade.set_shader_parameter("world",Vector4(a.world.ORIGIN.x,a.world.ORIGIN.y,a.world.SIZE.x,a.world.SIZE.y))
	world_shade.set_shader_parameter("atlas_rect",Vector4(t.origin.x,t.origin.y,(t.dimensions.x-1)*t.spacing,(t.dimensions.y-1)*t.spacing))
	world_shade.set_shader_parameter("globe",t.earth_texture)
	world_shade.set_shader_parameter("horizon",t.world_texture)
	world_shade.set_shader_parameter("cover",t.cover_texture)
	world_shade.set_shader_parameter("center",focus)
	world_shade.set_shader_parameter("span",paper/z)
	world_shade.set_shader_parameter("paper",paper)

static func depth(a,at:Vector2)->float:
	return -a.height_at(a.world.wrap(at))

static func texture(data:PackedByteArray,w:int,h:int)->ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w,h,false,Image.FORMAT_RH,data))

func coast_patch(t,where:Rect2):
	var extent:=Rect2i(Vector2i.ZERO,t.dimensions)
	var start:=Vector2i(((where.position-t.origin)/t.spacing).floor())
	var span:=Vector2i((where.size/t.spacing).ceil())+Vector2i(3,3)
	var needed:=extent.intersection(Rect2i(start,span))
	if not needed.has_area() or (coast and coast_bounds.encloses(needed)):return
	coast_bounds=extent.intersection(needed.grow(48))
	var img:=Image.create_empty(coast_bounds.size.x,coast_bounds.size.y,false,Image.FORMAT_RH)
	var lo:=coast_bounds.position/GRID
	var hi:=(coast_bounds.end-Vector2i.ONE)/GRID
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var cell:=Vector2i(x,y)
			var src:=Image.create_from_data(GRID+1,GRID+1,false,Image.FORMAT_RH,t.load_tile(cell))
			var cut:=Rect2i(cell*GRID,Vector2i(GRID+1,GRID+1)).intersection(coast_bounds)
			img.blit_rect(src,Rect2i(cut.position-cell*GRID,cut.size),cut.position-coast_bounds.position)
	coast=ImageTexture.create_from_image(img)
	material.set_shader_parameter("coast",coast)
	material.set_shader_parameter("patch_origin",t.origin+Vector2(coast_bounds.position)*t.spacing)
	builds+=1

func prepare(a,focus:Vector2,paper:Vector2,z:float):
	var t=a.terrain_source
	var rect:=Rect2(focus-paper/(2.*z),paper/z)
	if not grades:
		var rows:=PackedByteArray()
		for data in t.grades:rows.append_array(data)
		grades=texture(rows,129,241*t.grades.size())
		material.set_shader_parameter("grades",grades)
		material.set_shader_parameter("globe",t.earth_texture)
		material.set_shader_parameter("cover",t.cover_texture)
		material.set_shader_parameter("passage",t.passage_texture)
		material.set_shader_parameter("atlas_rect",Vector4(t.origin.x,t.origin.y,(t.dimensions.x-1)*t.spacing,(t.dimensions.y-1)*t.spacing))
		material.set_shader_parameter("world",Vector4(a.world.ORIGIN.x,a.world.ORIGIN.y,a.world.SIZE.x,a.world.SIZE.y))
	coast_patch(t,rect)
	var patches:=PackedVector4Array();var ids:=[]
	var districts:=PackedVector4Array();var params:=PackedVector4Array()
	for i in t.harbor_centers.size():
		var p:Vector2=a.world.near_to(t.harbor_centers[i],focus)
		if rect.grow(RADIUS).has_point(p) and ids.size()<LIMIT:
			patches.append(Vector4(p.x,p.y,ids.size()*129.,0.));ids.append(i)
	for town in a.ports:
		if not town.city.has("district"):continue
		var p:Vector2=a.world.near_to(town.p,focus)
		if not rect.grow(float(town.city.L)+400.).has_point(p) or districts.size()>=LIMIT:continue
		districts.append(Vector4(p.x,p.y,cos(town.angle),sin(town.angle)))
		params.append(Vector4(town.city.L,town.city.district.grade*241.,0.,0.))
	if not ids.is_empty() and ids!=latest_ports:
		var pixels:=PackedByteArray()
		for i in ids:pixels.append_array(t.harbor_fields[i])
		ports=texture(pixels,129,129*ids.size());latest_ports=ids
		material.set_shader_parameter("ports",ports)
	material.set_shader_parameter("port_count",ids.size())
	material.set_shader_parameter("district_count",districts.size())
	patches.resize(LIMIT);districts.resize(LIMIT);params.resize(LIMIT)
	material.set_shader_parameter("harbors",patches)
	material.set_shader_parameter("district",districts)
	material.set_shader_parameter("grade_info",params)
	material.set_shader_parameter("center",focus)
	material.set_shader_parameter("span",rect.size)
	material.set_shader_parameter("paper",paper)
	sheets+=1

# Distant ports do not have live 3D nodes. Only draw surveyed, permanent
# structures here. Once streamed, use the complete collision list instead.
static func fixed_docks(city:Dictionary,id:int)->Array:
	const Dock=preload("res://art/dock_collision.gd")
	var length:=float(city.L)
	var shapes:=[Dock.obstacle(Vector2(-length-6.78,0.),Vector2(9.86,106.),0.)]
	var piers:=[[-length-8.,-3.1,0.,4.6],[-5.75,-2.25,0.,24.4]]
	piers.append_array(city.piers)
	var extra=preload("res://data/merchant_piers.json").data.get(str(id))
	if extra:piers.append(extra)
	for r in piers:
		shapes.append(Dock.obstacle(Vector2((r[0]+r[1])*.5,r[2]),Vector2(r[1]-r[0]+.23,r[3]),0.))
	return shapes
