extends RefCounted
const SHAPES = {
	"health": '<path d="M12 21S1.5 14.6 1.5 7.9C1.5 2.4 8 .3 12 5.6 16 .3 22.5 2.4 22.5 7.9 22.5 14.6 12 21 12 21Z"/>',
	"hunger": '<path d="M1.8 15.2C2.8 10.9 11.1 4.4 16.8 3.9c5.4-.5 6.5 3.8 4.1 7.5-3.2 4.8-10.5 9.1-15.3 8.5-2.5-.1-4.4-2-3.8-4.7Z"/><path fill="none" stroke="#70502f" stroke-width="1.5" d="m8 10 3 2.5m1-5 2.5 2.4m1.2-4.6L18 7"/>',
	"thirst": '<path d="M12 1C10 5 4.3 11.6 4.3 15.4a7.7 7.7 0 1 0 15.4 0C19.7 11.6 14 4.4 12 1Z"/><path fill="none" stroke="#28556c" stroke-width="1.5" d="M8 15q.4 3 3 4"/>',
	"fish": '<path d="M1 12q6-8 14-4l3 2 5-4-1 6 1 6-5-4q-9 8-17-2Z"/><circle fill="#303d38" cx="6" cy="11" r="1"/>',
	"gear": '<path fill="none" stroke="white" stroke-width="2" d="M3 21 17 3q4-2 4 2v9q-3 5-5 0"/>',
	"candle": '<path d="M8 10h8v11H8zM12 2q7 7 0 7-4-2 0-7Z"/>',
	"lantern": '<g stroke="#44372d" stroke-width="1.4" stroke-linejoin="round"><path fill="none" d="M9 6V4a3 3 0 0 1 6 0v2"/><path fill="#8c7152" d="M5 9l3-4h8l3 4-2 1 1 10-2 2H8l-2-2 1-10Z"/><path fill="#dbc38a" d="M8 10h8v9H8Z"/><path stroke="#795f43" d="M12 10v9M7 20h10"/></g>',
	"bait": '<path fill="none" stroke="white" stroke-width="3" d="M3 16q0-7 5-5t6 1q5-2 4-7"/>'
}
static var cache := {}
static func get_icon(key:String) -> Texture2D:
	if not cache.has(key):
		var image:=Image.new()
		var svg:String='<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24" fill="white">'+SHAPES[key]+'</svg>'
		if image.load_svg_from_string(svg)==OK:cache[key]=ImageTexture.create_from_image(image)
	return cache.get(key)
