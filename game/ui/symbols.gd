extends RefCounted
const SHAPES = {
	"mallet": '<path fill="#9a7455" d="m5 21-2-2L15 6l2 2z"/><path fill="#8a8072" d="m11 4 4-3 8 8-4 4z"/>',
	"coat": '<path fill="#8096a2" d="m8 3 4 2 4-2 5 4 2 10-3 1-3-6v10H7V12l-3 6-3-1L4 7z"/><path stroke="#d0c5a2" d="M12 6v15"/>',
	"salt": '<path fill="#b29a79" d="M8 3h8l-2 5q8 7 6 12-8 4-16 0-2-5 6-12z"/><path stroke="#655445" d="M8 8h8"/><path fill="#eee7d7" d="m10 15 2-2 3 3-2 2z"/>',
	"health": '<path d="M12 21S1.5 14.6 1.5 7.9C1.5 2.4 8 .3 12 5.6 16 .3 22.5 2.4 22.5 7.9 22.5 14.6 12 21 12 21Z"/>',
	"hunger": '<path d="M1.8 15.2C2.8 10.9 11.1 4.4 16.8 3.9c5.4-.5 6.5 3.8 4.1 7.5-3.2 4.8-10.5 9.1-15.3 8.5-2.5-.1-4.4-2-3.8-4.7Z"/><path fill="none" stroke="#70502f" stroke-width="1.5" d="m8 10 3 2.5m1-5 2.5 2.4m1.2-4.6L18 7"/>',
	"thirst": '<path d="M12 1C10 5 4.3 11.6 4.3 15.4a7.7 7.7 0 1 0 15.4 0C19.7 11.6 14 4.4 12 1Z"/><path fill="none" stroke="#28556c" stroke-width="1.5" d="M8 15q.4 3 3 4"/>',
	"fish": '<path d="M1 12q6-8 14-4l3 2 5-4-1 6 1 6-5-4q-9 8-17-2Z"/><circle fill="#303d38" cx="6" cy="11" r="1"/>',
	"chest": '<g stroke="#51382a" stroke-width="1.1" stroke-linejoin="round"><path fill="#ad7743" d="m2 8 13-3 7 4-13 4z"/><path fill="#96603a" d="m2 8 7 5v8l-7-5z"/><path fill="#704c36" d="m9 13 13-4v9L9 22z"/><path fill="none" stroke="#b29461" stroke-width="1.8" d="m5 7 7 5v8m0-14 7 5v8"/><path fill="#e4ba65" d="m14 12 3-1v4l-3 1z"/></g>',
	"charcoal": '<g stroke="#858780" stroke-width=".7" stroke-linejoin="round"><path fill="#333631" d="m1 15 5-6 6 2 3 6-4 4-8-2z"/><path fill="#555950" d="m1 15 5-6 6 2-5 5z"/><path fill="#262a27" d="m11 8 4-5 6 2 2 5-5 5-6-2z"/><path fill="#666960" d="m11 8 4-5 6 2-5 4z"/><path fill="#454840" d="m13 18 3-5 5 1 2 4-4 3z"/></g>',
	"cask": '<g stroke="#664327" stroke-linejoin="round"><path fill="#a57549" d="M5 5q7-4 14 0 3 8 0 15-7 4-14 0Q2 12 5 5Z"/><ellipse cx="12" cy="5" rx="7" ry="2.5" fill="#c49866"/><path fill="none" stroke="#69492f" d="M8 8q-1 7 0 13m5-13v14m4-14q1 6 0 12"/><path fill="none" stroke="#514d44" stroke-width="2" d="M4 9q8 4 16 0M4 17q8 4 16 0"/></g>',
	"gear": '<path fill="none" stroke="white" stroke-width="2" d="M3 21 17 3q4-2 4 2v9q-3 5-5 0"/>',
	"candle": '<path d="M8 10h8v11H8zM12 2q7 7 0 7-4-2 0-7Z"/>',
	"lantern": '<g stroke="#44372d" stroke-width="1.4" stroke-linejoin="round"><path fill="none" d="M9 6V4a3 3 0 0 1 6 0v2"/><path fill="#8c7152" d="M5 9l3-4h8l3 4-2 1 1 10-2 2H8l-2-2 1-10Z"/><path fill="#dbc38a" d="M8 10h8v9H8Z"/><path stroke="#795f43" d="M12 10v9M7 20h10"/></g>',
	"bait": '<path fill="none" stroke="white" stroke-width="3" d="M3 16q0-7 5-5t6 1q5-2 4-7"/>'
}
static var cache := {}
static func get_icon(key:String) -> Texture2D:
	if not cache.has(key):
		var image:=Image.new()
		var svg:String='<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24" fill="white">'+SHAPES.get(key,SHAPES.gear)+'</svg>'
		if image.load_svg_from_string(svg)==OK:cache[key]=ImageTexture.create_from_image(image)
	return cache.get(key)
