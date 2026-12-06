extends Control
signal selected(id:int)
signal edited
var marks:=PackedVector2Array()
var moving_mark:=-1
var has_view:=false
var global_chart:ImageTexture
var expanded:ImageTexture
var shorelines:Dictionary
var atlas
var vessel:=Vector2.ZERO
var heading=0.
var focus_point:=Vector2.ZERO
var zoom=.04
var destination=1
var home=0
var dragged=false
var track:=PackedVector2Array()
const GOLD=Color("#f1c879")
const PAPER=Color("#f1e4c5")
func project(p:Vector2)->Vector2:return size*.5+(p-focus_point)*zoom
func _ready():
	var image=Image.new();image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://americas/chart.map"));image.generate_mipmaps();expanded=ImageTexture.create_from_image(image)
	image=Image.new();image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://globe/chart.map"));image.convert(Image.FORMAT_RGB8);image.generate_mipmaps();global_chart=ImageTexture.create_from_image(image)
	shorelines=JSON.parse_string(FileAccess.get_file_as_string("res://data/chart_shores.json"))
	clip_contents=true;mouse_filter=Control.MOUSE_FILTER_STOP
func _gui_input(e):
	if e is InputEventMouseButton:
		var world:Vector2=focus_point+(e.position-size*.5)/zoom
		var index:=-1
		for j in marks.size():
			if project(marks[j]).distance_to(e.position)<=11.:index=j;break
		if e.pressed and e.button_index==MOUSE_BUTTON_RIGHT and index>=0:
			marks.remove_at(index);edited.emit();queue_redraw();accept_event();return
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed and e.shift_pressed:
				marks.append(world);moving_mark=marks.size()-1;dragged=true;edited.emit();accept_event();return
			if e.pressed and index>=0:
				moving_mark=index;dragged=true;accept_event();return
			if not e.pressed and moving_mark>=0:
				moving_mark=-1;edited.emit();accept_event();return
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor=focus_point+(e.position-size*.5)/zoom
			zoom=clampf(zoom*(1.45 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.45),.0008,1.4)
			focus_point=anchor-(e.position-size*.5)/zoom;queue_redraw()
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:dragged=false
			elif not dragged and atlas!=null:
				var closest=-1;var dist=18.
				for i in atlas.ports.size():
					var d=project(atlas.world.near_to(atlas.ports[i].p,focus_point)).distance_to(e.position)
					if d<dist:closest=i;dist=d
				if closest>=0:selected.emit(closest)
	if e is InputEventMouseMotion and (e.button_mask&MOUSE_BUTTON_MASK_LEFT):
		if moving_mark>=0 and moving_mark<marks.size():
			marks[moving_mark]=focus_point+(e.position-size*.5)/zoom;edited.emit();queue_redraw();return
		if e.relative.length()>.2:dragged=true
		focus_point=atlas.world.wrap(focus_point-e.relative/zoom);queue_redraw()
func show_region():
	if atlas==null:return
	focus_point=atlas.world.ORIGIN+atlas.world.SIZE*.5;zoom=minf(size.x/atlas.world.WIDTH,size.y/405000.)
	queue_redraw()
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#274448"))
	if atlas==null:return
	for dx in [-720000.,0.,720000.]:
		draw_texture_rect(global_chart,Rect2(project(atlas.world.ORIGIN+Vector2(dx,0)),atlas.world.SIZE*zoom),false)
		var inset=Rect2(project(atlas.origins+Vector2(dx,0)),atlas.extent*zoom)
		if zoom>.007 and inset.encloses(Rect2(Vector2.ZERO,size)):draw_texture_rect(expanded,inset,false)
	if zoom>.055:
		var visible_area:=Rect2(focus_point-size/(2.*zoom),size/zoom)
		for tile in shorelines:
			var origin:=Vector2(tile.get_slice(",",0).to_float(),tile.get_slice(",",1).to_float())
			if not visible_area.intersects(Rect2(origin,Vector2.ONE*6144.)):continue
			for line in shorelines[tile]:
				var pixels:=PackedVector2Array()
				for k in range(0,line.size(),2):pixels.append(project(origin+Vector2(line[k],line[k+1])))
				draw_polyline(pixels,Color("#485f56"),1.25,true)
	for j in marks.size():
		var where:=project(marks[j])
		draw_arc(where,5,0,TAU,16,GOLD,2,true)
		draw_string(ThemeDB.fallback_font,where+Vector2(7,-5),str(j+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,PAPER)
	var spacing=1000. if zoom>.08 else (5000. if zoom>.007 else 40000.)
	var start=focus_point-size*.5/zoom
	var grid=Color("#e4dac326")
	for i in range(ceili(size.x/zoom/spacing)+2):
		var x=project(Vector2((floorf(start.x/spacing)+i)*spacing,0)).x;draw_line(Vector2(x,0),Vector2(x,size.y),grid)
	for i in range(ceili(size.y/zoom/spacing)+2):
		var y=project(Vector2(0,(floorf(start.y/spacing)+i)*spacing)).y;draw_line(Vector2(0,y),Vector2(size.x,y),grid)
	for i in range(1,track.size()):
		for shift in [-720000.,0.,720000.]:
			var offset:=Vector2(shift,0.)
			var v:=project(track[i-1]+offset);var u:=project(track[i]+offset)
			if Rect2(Vector2.ZERO,size).intersects(Rect2(v,Vector2.ONE).expand(u)):
				if v.distance_to(u)<5000:draw_dashed_line(v,u,GOLD,2.,5.)
				else:draw_line(v,u,GOLD,2.)
	for z in [15120.,16300.,16840.]:
		var point=project(Vector2(-7284.,z));draw_line(point-Vector2(4,0),point+Vector2(4,0),GOLD,2.)
		if zoom>.07:draw_string(ThemeDB.fallback_font,point+Vector2(9,-4),{15120.:"Gatún",16300.:"Pedro Miguel",16840.:"Miraflores"}[z],HORIZONTAL_ALIGNMENT_LEFT,-1,13,PAPER)
	var placed:Array[Rect2]=[]
	var order=[destination,0,15,16,4,9,7,11,14,13,12,10,8,6,5,3,2,1]
	order.append_array(range(17,atlas.ports.size()))
	var marked={}
	var font=ThemeDB.fallback_font
	for i in order:
		if marked.has(i):continue
		marked[i]=true
		var q=project(atlas.world.near_to(atlas.ports[i].p,focus_point));var active=i==destination
		if not Rect2(Vector2.ZERO,size).grow(12).has_point(q):continue
		if zoom>.012 and preload("res://world/yards.gd").sells(atlas.ports[i].name):
			var pin=q+Vector2(-10,0)
			draw_line(pin+Vector2(0,-4),pin+Vector2(0,3),GOLD,1.4)
			draw_arc(pin,3,0,PI,7,GOLD,1.4)
		draw_circle(q,5 if active else 3.1,GOLD if active else PAPER,true,-1,true)
		if active:draw_arc(q,9.,0,TAU,25,GOLD,1.5,true)
		var name_text:String=atlas.ports[i].name
		if zoom<.0026 and not active and i!=home and not preload("res://world/yards.gd").HOME.has(name_text) and name_text not in ["Cape Town","Suez","Panama City","Sydney","San Francisco","Auckland","Nuuk","Reykjavík","Valparaíso","Buenos Aires","Mumbai","Singapore"]:continue
		var width=font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		for shift in [Vector2(8,-6),Vector2(-width-8,-6),Vector2(8,14),Vector2(-width-8,14),Vector2(12,-23),Vector2(-width-12,-23),Vector2(12,30),Vector2(-width-12,30),Vector2(12,46),Vector2(-width-12,46)]:
			var tx=q+shift;var rect=Rect2(tx-Vector2(2,14),Vector2(width+4,17))
			var clear=Rect2(Vector2.ZERO,size).encloses(rect)
			for other in placed:
				if rect.intersects(other):clear=false;break
			if clear:
				if absf(shift.y)>15.:draw_line(q,tx+Vector2(0 if shift.x>0 else width,-5),Color("#d9d5ba91"),1.,true)
				draw_string_outline(font,tx,name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color("#243c3b"))
				draw_string(font,tx,name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,PAPER);placed.append(rect);break
	var arrow=PackedVector2Array()
	for v in [Vector2(0,-9),Vector2(5,7),Vector2(0,4),Vector2(-5,7)]:arrow.append(project(atlas.world.near_to(vessel,focus_point))+v.rotated(heading))
	draw_colored_polygon(arrow,Color.WHITE)
