extends RefCounted

const PATCH_ORIGIN := Vector2(-4476,-4416)
const PATCH_SIZE := Vector2i(1025,1025)
const PATCH_INTERVAL := 3.0
const PATCH_LENGTH := 3072.0
var pages=ZIPReader.new()
var deep:=PackedByteArray()
var origin: Vector2
var dimensions: Vector2i
var spacing: float
const TILE := 512
var active_tiles := {}
var recent: Array[Vector2i] = []
var focus_tile := Vector2i(-999,-999)
var page_texture: ImageTexture
var tile_origin: Vector2
var consumers: Array[ShaderMaterial] = []
var passage: PackedByteArray
var world_texture: ImageTexture
var passage_texture: ImageTexture

func read_field(path: String, size: Vector2i) -> PackedByteArray:
	var bytes := FileAccess.get_file_as_bytes(path).decompress(size.x*size.y*2,FileAccess.COMPRESSION_DEFLATE)
	assert(bytes.size()==size.x*size.y*2,"Terrain height field size mismatch: "+path)
	return bytes

func setup(at: Vector2,size: Vector2i,interval: float):
	origin=at
	pages.open("res://americas/coasts.zip")
	var empty:=Image.create_empty(513,513,false,Image.FORMAT_RH);empty.fill(Color(-30.,0,0));deep=empty.get_data()
	dimensions=size
	spacing=interval
	var far_size:=Vector2i((size.x-1)/4+1,(size.y-1)/4+1)
	world_texture=texture_from(read_field("res://americas/horizon.bin",far_size),far_size)
	passage=read_field("res://terrain/atlas/passage.bin",PATCH_SIZE)
	passage_texture=texture_from(passage,PATCH_SIZE)
	focus(Vector2.ZERO)

func load_tile(key: Vector2i) -> PackedByteArray:
	var last:=Vector2i((dimensions.x-1)/TILE,(dimensions.y-1)/TILE)
	key=key.clamp(Vector2i.ZERO,last)
	if active_tiles.has(key):return active_tiles[key]
	var name:="h_%d_%d.bin"%[key.x,key.y]
	var field:=deep
	if pages.file_exists(name):
		field=pages.read_file(name).decompress(513*513*2,FileAccess.COMPRESSION_DEFLATE)
	elif FileAccess.file_exists("res://terrain/atlas/"+name):field=read_field("res://terrain/atlas/"+name,Vector2i(513,513))
	active_tiles[key]=field; recent.append(key)
	if recent.size()>24:active_tiles.erase(recent.pop_front())
	return field

func focus(p: Vector2):
	var tile:=Vector2i(((p-origin)/(spacing*TILE)).floor())
	if tile==focus_tile:return
	focus_tile=tile
	var side:=3*TILE+1
	var img:=Image.create_empty(side,side,false,Image.FORMAT_RH)
	var last:=Vector2i((dimensions.x-1)/TILE,(dimensions.y-1)/TILE)
	for j in 3:
		for i in 3:
			var key:=tile+Vector2i(i-1,j-1)
			if key!=key.clamp(Vector2i.ZERO,last):
				# The coarse map supplies the outermost world border.
				continue
			var block:=Image.create_from_data(TILE+1,TILE+1,false,Image.FORMAT_RH,load_tile(key))
			img.blit_rect(block,Rect2i(0,0,TILE+1,TILE+1),Vector2i(i,j)*TILE)
	if page_texture:page_texture.update(img)
	else:page_texture=ImageTexture.create_from_image(img)
	tile_origin=origin+Vector2(tile-Vector2i.ONE)*TILE*spacing
	for mat in consumers:mat.set_shader_parameter("page_origin",tile_origin)

func world_height(p: Vector2)->float:
	var q:=((p-origin)/spacing).clamp(Vector2.ZERO,Vector2(dimensions-Vector2i.ONE))
	var key:=Vector2i(q/TILE)
	return sample_tri(load_tile(key),Vector2i(TILE+1,TILE+1),q-Vector2(key*TILE))

func texture_from(bytes: PackedByteArray,size: Vector2i) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,false,Image.FORMAT_RH,bytes))

func sample_tri(bytes: PackedByteArray, size: Vector2i, point: Vector2) -> float:
	var q:=point.clamp(Vector2.ZERO,Vector2(size-Vector2i.ONE))
	var x:=mini(floori(q.x),size.x-2)
	var z:=mini(floori(q.y),size.y-2)
	var f:=q-Vector2(x,z)
	var idx:=2*(z*size.x+x)
	var b:=bytes.decode_half(idx+2)
	var c:=bytes.decode_half(idx+size.x*2)
	if f.x+f.y<=1.0:
		var a:=bytes.decode_half(idx)
		return a+(b-a)*f.x+(c-a)*f.y
	var d:=bytes.decode_half(idx+size.x*2+2)
	return d+(c-d)*(1.-f.x)+(b-d)*(1.-f.y)

func height_at(p: Vector2) -> float:
	var local:=p-PATCH_ORIGIN
	var edge:=minf(minf(local.x,local.y),PATCH_LENGTH-maxf(local.x,local.y))
	if edge>=96.0:return sample_tri(passage,PATCH_SIZE,local/PATCH_INTERVAL)
	var h:=world_height(p)
	if edge<=0.:return h
	return lerpf(h,sample_tri(passage,PATCH_SIZE,local/PATCH_INTERVAL),smoothstep(0.,96.,edge))

func bind_material(material: ShaderMaterial):
	material.set_shader_parameter("atlantic_field",world_texture)
	material.set_shader_parameter("fort_field",passage_texture)
	material.set_shader_parameter("atlas_origin",origin)
	consumers.append(material)
	material.set_shader_parameter("coast_page",page_texture)
	material.set_shader_parameter("page_origin",tile_origin)
	material.set_shader_parameter("atlas_cells",Vector2(dimensions-Vector2i.ONE))
