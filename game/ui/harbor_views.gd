extends RefCounted
# Offline captures of this world's waterfronts. Decode just the visible ports.
const PACK="res://ui/plates/ports.dat"
const MAX_VIEWS=16
static var data:FileAccess
static var index:Dictionary={}
static var cache:Dictionary={}
static var lru:Array[String]=[]
static var goods:Dictionary={}

static func at(name:String)->Texture2D:
	if not data:
		data=FileAccess.open(PACK,FileAccess.READ)
		if not data:return null
		var bytes:=data.get_32()
		index=JSON.parse_string(data.get_buffer(bytes).get_string_from_utf8())
	if not index.has(name):return null
	if cache.has(name):lru.erase(name)
	else:
		var rec:Array=index[name];data.seek(int(rec[0]))
		var im:=Image.new()
		if im.load_jpg_from_buffer(data.get_buffer(int(rec[1])))!=OK:return null
		im.generate_mipmaps()
		if lru.size()>=MAX_VIEWS:cache.erase(lru.pop_front())
		cache[name]=ImageTexture.create_from_image(im)
	lru.append(name)
	return cache[name]

static func package(barrel:bool)->Texture2D:
	if not goods.has(barrel):
		var im:=Image.new()
		var path:="res://ui/plates/"+("Barrel" if barrel else "Crate")+".png"
		if im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK:return null
		im.generate_mipmaps();goods[barrel]=ImageTexture.create_from_image(im)
	return goods[barrel]
