extends Control
signal selected(id:int)
signal edited
var marks:=PackedVector2Array()
var moving_mark:=-1
var has_view:=false
const C=preload("res://ui/cinematic.gd")
var boxes:Array[Rect2]=[]
var sheet:=SubViewport.new()
var ink:=Node2D.new()
var cached_key:Array=[]
var cached_focus:=Vector2.ZERO
var discovered:Dictionary={}
var port_widths:Dictionary={}
var sea_widths:Dictionary={}
# A shared supersampled atlas keeps port pins crisp at different UI scales.
const PIN_SIZE := 16
const PIN_SCALE := 4
const PIN_RADII := [3.8, 4.6, 5.2]
var port_pins:ImageTexture
const BLEED=32.
const GRAY=Color("#b3bab7")
func refresh_live():queue_redraw()
func recenter():
	focus_point=vessel
	has_view=true
	queue_redraw()
var coast_ink:=Node2D.new()
var base_ink:=Node2D.new()
var stroke:=ShaderMaterial.new()
var geometry:Array[ArrayMesh]=[]
func add_tile(lines:Array,origin:Vector2):
	var pos:=PackedVector2Array()
	var normal:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var box:=Rect2(origin,Vector2.ZERO)
	for line in lines:
		var p:=PackedVector2Array()
		for k in range(0,line.size(),2):
			var v:=origin+Vector2(line[k],line[k+1])
			if p.is_empty() or v!=p[-1]:p.append(v)
		if p.size()<2:continue
		for k in p.size():
			var n:=pos.size()
			var left:=p[maxi(0,k-1)].direction_to(p[k]).orthogonal()
			var right:=p[k].direction_to(p[mini(k+1,p.size()-1)]).orthogonal()
			if k==0:left=right
			if k==p.size()-1:right=left
			var m:=(left+right).normalized()
			if m==Vector2.ZERO:m=left
			m/=maxf(.5,absf(m.dot(left)))
			pos.append(p[k]);pos.append(p[k]);normal.append(m);normal.append(-m)
			colors.append(Color.WHITE);colors.append(Color.BLACK)
			box=box.expand(p[k])
			if k>0:
				indices.append_array(PackedInt32Array([n-2,n-1,n,n,n-1,n+1]))
	if indices.is_empty():return
	var attrs:=[]
	attrs.resize(Mesh.ARRAY_MAX);attrs[Mesh.ARRAY_VERTEX]=pos;attrs[Mesh.ARRAY_TEX_UV]=normal;attrs[Mesh.ARRAY_COLOR]=colors;attrs[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,attrs)
	geometry.append(mesh);boxes.append(box.grow(72.))
func paint_coast():
	if zoom>=Survey.MIN_ZOOM:return
	if zoom<=.055 or cached_key.is_empty():return
	var visible_area:=Rect2(cached_focus-paper_size/(2.*zoom),paper_size/zoom)
	var t:=Transform2D(Vector2(zoom,0),Vector2(0,zoom),on_sheet(Vector2.ZERO))
	stroke.set_shader_parameter("spread",1.25/zoom)
	coast_ink.transform=Transform2D(Vector2(zoom*ink.scale.x,0),Vector2(0,zoom*ink.scale.y),t.origin*ink.scale)
	for j in geometry.size():
		if visible_area.intersects(boxes[j]):coast_ink.draw_mesh(geometry[j],null)

const Survey=preload("res://ui/survey.gd")
var survey:=Survey.new()
var game
var vessel_info:Label
var reading:Label
var legend:Label
var harbor_key_rows:VBoxContainer
var view_buttons:=[]
var cursor_at:=Vector2.INF
var pointer_inside:=false
var atlas
var vessel:=Vector2.ZERO
var heading=0.
var focus_point:=Vector2.ZERO
var zoom=.04
var destination=1
var home=0
var dragged=false
var track:=PackedVector2Array()
var nearby_legs:=PackedVector2Array()
var printed_course:=0

# Exclude text from the plotted course at print time. Only the few legs
# inside the local sheet take part, including the wrapped chart edges.
func index_legs():
	nearby_legs.clear()
	var area:=Rect2(Vector2.ZERO,paper_size).grow(30.)
	for i in range(1,track.size()):
		for dx in [-720000.,0.,720000.]:
			var a:=on_sheet(track[i-1]+Vector2(dx,0))
			var b:=on_sheet(track[i]+Vector2(dx,0))
			if area.intersects(Rect2(a,Vector2.ONE).expand(b),true):
				nearby_legs.append(a);nearby_legs.append(b)

func clear_of_course(q:Vector2)->bool:
	for i in range(0,nearby_legs.size(),2):
		var foot:=Geometry2D.get_closest_point_to_segment(q,nearby_legs[i],nearby_legs[i+1])
		if q.distance_squared_to(foot)<784.:return false
	return true

const GOLD=Color("#f1c879")
const PAPER=Color("#f1e4c5")
func project(p:Vector2)->Vector2:return size*.5+(p-focus_point)*zoom
func project_mark(mark:Vector2)->Vector2:
	return project(atlas.world.near_to(mark,focus_point))

func make_port_pins()->ImageTexture:
	var tile := PIN_SIZE*PIN_SCALE
	var image := Image.create_empty(tile*PIN_RADII.size(), tile*2, false, Image.FORMAT_RGBA8)
	var outline := Color("#172928")
	for row in 2:
		var fill := GOLD if row else Color("#b1b8bc")
		for column in PIN_RADII.size():
			var radius:float=PIN_RADII[column]
			for y in tile:
				for x in tile:
					var distance := ((Vector2(x,y)+Vector2(0.5,0.5))/PIN_SCALE-Vector2.ONE*PIN_SIZE*0.5).length()
					var color := outline.lerp(fill, clampf(radius+0.5-distance,0.,1.))
					color.a=clampf(radius+1.35+0.5-distance,0.,1.)
					image.set_pixel(column*tile+x,row*tile+y,color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _ready():
	port_pins=make_port_pins()
	var shorelines:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/chart_shores.json"))
	shorelines.merge(preload("res://data/chart_panama.json").data,true)
	for tile:String in shorelines:
		var origin:=Vector2(tile.get_slice(",",0).to_float(),tile.get_slice(",",1).to_float())
		add_tile(shorelines[tile],origin)
	var shader=Shader.new()
	shader.code="shader_type canvas_item; render_mode unshaded; uniform float spread; uniform vec4 pigment:source_color; varying float edge; void vertex(){VERTEX+=UV*spread;edge=COLOR.r*2.-1.;} void fragment(){float w=max(fwidth(edge)*.5,.001);COLOR=vec4(pigment.rgb,1.-smoothstep(.5-w,.5+w,abs(edge)));}"
	stroke.shader=shader;stroke.set_shader_parameter("pigment",Color("#485f56"));coast_ink.material=stroke
	sheet.disable_3d=true
	sheet.gui_disable_input=true
	sheet.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(sheet);sheet.add_child(base_ink);sheet.add_child(coast_ink);sheet.add_child(ink)
	base_ink.draw.connect(paint_base);coast_ink.draw.connect(paint_coast)
	ink.draw.connect(paint)
	clip_contents=true;mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():pointer_inside=false;update_reading())

func view_mode()->int:return 0 if zoom>=Survey.MIN_ZOOM else (1 if zoom>.003 else 2)
func view(id:int):
	if id==2:show_region()
	else:
		zoom=2.5 if id==0 else .012
		focus_point=vessel;has_view=true;queue_redraw()
	update_reading()

func zoom_by(factor:float):
	zoom=clampf(zoom*factor,.0008,8.)
	queue_redraw();update_reading()

func update_reading():
	if atlas==null or not reading or not is_visible_in_tree():return
	var mode:=view_mode()
	for i in view_buttons.size():view_buttons[i].set_pressed_no_signal(i==mode)
	var at:Vector2=atlas.world.wrap(focus_point+(cursor_at-size*.5)/zoom) if pointer_inside else vessel
	var d:=Survey.depth(atlas,at)
	var sounding:="Land" if d<=0. else "%.2f m"%d
	if at.y<atlas.world.ORIGIN.y+120. or at.y>atlas.world.ORIGIN.y+atlas.world.SIZE.y-120.:sounding="Chart boundary"
	var sinkage:float=game.stow.draft_change if game else 0.
	var text:="%s   %s     /     Load sinkage   %.3f m     /     Full draft and clearance unavailable"%["Cursor depth" if pointer_inside else "Water at ship",sounding,sinkage]
	if reading.text!=text:reading.text=text
	if vessel_info and game:
		vessel_info.text="%s\nHeading    %03d°\nSpeed       %.1f kn\nMarks       %d"%[game.econ.Fleet.NAMES[game.econ.hull],posmod(roundi(rad_to_deg(heading)),360),absf(game.speed)*1.94384,marks.size()]
	harbor_key_rows.visible=mode==0
	legend.text="Depths in metres\n2, 5, 10, 20 m contours" if mode==0 else "Grey ports are unvisited.\n\nZoom to Local for harbor limits, depth contours and coastal hazards."

func key_row(parent,key:String,caption:String):
	var row:=HBoxContainer.new();parent.add_child(row);row.add_theme_constant_override("separation",9)
	var mark:=Control.new();row.add_child(mark);mark.custom_minimum_size=Vector2(24,22)
	mark.draw.connect(func():
		var mid:=Vector2(12,11)
		if key=="route":mark.draw_dashed_line(Vector2(0,11),Vector2(24,11),GOLD,2.2,5.)
		elif key=="rock":
			for a in [Vector2(5.,5.),Vector2(-5.,5.)]:mark.draw_line(mid-a,mid+a,GOLD,1.5,true)
		else:
			var patch:=Rect2(0,4,24,14)
			mark.draw_rect(patch,{"dock":Color("#976436"),"contour":Color("#125978"),"danger":Color("#b45332"),"shoal":Color("#36afa0")}[key])
			if key in ["danger","shoal"]:
				for x in range(0,20,5):mark.draw_line(Vector2(x,17),Vector2(x+5,5),Color("#ffca60" if key=="danger" else "#e4ebca"),2.,true)
			if key=="contour":mark.draw_polyline(PackedVector2Array([Vector2(0,14),Vector2(9,9),Vector2(15,12),Vector2(24,8)]),Color("#9cddd9"),1.4,true)
			mark.draw_rect(patch,Color("#e3c3879d"),false,1.)
	)
	game.ui.label(row,caption,14,C.WHITE)

func _gui_input(e):
	if e is InputEventMouse:
		pointer_inside=true;cursor_at=e.position
		update_reading()
	if e is InputEventMouseButton:
		var world:Vector2=focus_point+(e.position-size*.5)/zoom
		var index:=-1
		for j in marks.size():
			if project_mark(marks[j]).distance_to(e.position)<=11.:index=j;break
		if e.pressed and e.button_index==MOUSE_BUTTON_RIGHT and index>=0:
			marks.remove_at(index);edited.emit();queue_redraw();accept_event();return
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed and e.shift_pressed:
				marks.append(atlas.world.wrap(world));moving_mark=marks.size()-1;dragged=true;edited.emit();accept_event();return
			if e.pressed and index>=0:
				moving_mark=index;dragged=true;accept_event();return
			if not e.pressed and moving_mark>=0:
				moving_mark=-1;edited.emit();accept_event();return
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor=focus_point+(e.position-size*.5)/zoom
			zoom=clampf(zoom*(1.45 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.45),.0008,8.)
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
			marks[moving_mark]=atlas.world.wrap(focus_point+(e.position-size*.5)/zoom);edited.emit();queue_redraw();return
		if e.relative.length()>.2:dragged=true
		focus_point=atlas.world.wrap(focus_point-e.relative/zoom);queue_redraw()
func show_region():
	if atlas==null:return
	focus_point=atlas.world.ORIGIN+atlas.world.SIZE*.5;zoom=minf(size.x/atlas.world.WIDTH,size.y/405000.)
	queue_redraw()
const WATER=[["Atlantic Ocean",25,-39,0],["Pacific Ocean",8,-145,0],["Indian Ocean",-23,78,0],["Arctic Ocean",75,5,0],["Southern Ocean",-62,10,0],["Mediterranean Sea",35,17,.003],["Caribbean Sea",15,-69,.005],["Gulf of Mexico",25,-90,.004],["Baltic Sea",57,19,.008],["Black Sea",43,34,.007],["Persian Gulf",27,52,.012],["Gulf of Finland",59.85,26,.018],["Tahiti",-17.65,-149.43,.003],["Guam",13.45,144.75,.003],["Fiji",-17.8,178,.003],["Samoa",-13.8,-172,.003],["Tonga",-21.2,-175,.003],["Easter Island",-27.12,-109.35,.003]]
var paper_size:=Vector2.ZERO
func on_sheet(p:Vector2)->Vector2:return paper_size*.5+(p-cached_focus)*zoom
func paint_base():
	if cached_key.is_empty():return
	if zoom>=Survey.MIN_ZOOM:
		survey.prepare(atlas,cached_focus,paper_size,zoom)
		base_ink.material=survey.material
		base_ink.draw_rect(Rect2(Vector2.ZERO,paper_size),Color.WHITE)
		return
	survey.overview(atlas,cached_focus,paper_size,zoom)
	base_ink.material=survey.world_shade
	base_ink.draw_rect(Rect2(Vector2.ZERO,paper_size),Color.WHITE)
# A label only collides with labels that occupy the same horizontal band.
const LABEL_BAND_HEIGHT := 32.

func label_clear(bands:Dictionary, rect:Rect2)->bool:
	for band in range(floori(rect.position.y/LABEL_BAND_HEIGHT), ceili(rect.end.y/LABEL_BAND_HEIGHT)):
		for other:Rect2 in bands.get(band, []):
			if rect.intersects(other):
				return false
	return true

func reserve_label(bands:Dictionary, rect:Rect2):
	for band in range(floori(rect.position.y/LABEL_BAND_HEIGHT), ceili(rect.end.y/LABEL_BAND_HEIGHT)):
		if not bands.has(band):
			bands[band]=[]
		bands[band].append(rect)

func paint():
	if cached_key.is_empty():return
	var label_bands:Dictionary={}
	var structures:Dictionary={}
	if zoom>=Survey.MIN_ZOOM:paint_harbor(structures)
	var spacing=nice_scale(210./zoom)
	var start=cached_focus-paper_size*.5/zoom
	var grid=Color("#e4dac319")
	for i in range(ceili(paper_size.x/zoom/spacing)+2):
		var x=on_sheet(Vector2((floorf(start.x/spacing)+i)*spacing,0)).x;ink.draw_line(Vector2(x,0),Vector2(x,paper_size.y),grid)
	for i in range(ceili(paper_size.y/zoom/spacing)+2):
		var y=on_sheet(Vector2(0,(floorf(start.y/spacing)+i)*spacing)).y;ink.draw_line(Vector2(0,y),Vector2(paper_size.x,y),grid)
	for z in [15120.,16300.,16840.]:
		var point=on_sheet(Vector2(-7284.,z));ink.draw_line(point-Vector2(4,0),point+Vector2(4,0),GOLD,2.)
		if zoom>.07:ink.draw_string(C.Face,point+Vector2(9,-4),{15120.:"Gatún",16300.:"Pedro Miguel",16840.:"Miraflores"}[z],HORIZONTAL_ALIGNMENT_LEFT,-1,13,PAPER)
	var area:=Rect2(Vector2.ZERO,paper_size)
	var pin_area:=area.grow(12.)
	reserve_label(label_bands,Rect2(on_sheet(atlas.world.near_to(vessel,cached_focus))-Vector2.ONE*14.,Vector2.ONE*28.))
	var order=[destination,home,0,15,16,4,9,7,11,14,13,12,10,8,6,5,3,2,1]
	order.append_array(range(17,atlas.ports.size()))
	var marked={}
	var font=C.Face
	for i in order:
		if i<0 or i>=atlas.ports.size() or marked.has(i):continue
		marked[i]=true
		var q=on_sheet(atlas.world.near_to(atlas.ports[i].p,cached_focus));var active=i==destination
		if not pin_area.has_point(q):continue
		if zoom>.003 and preload("res://world/yards.gd").sells(atlas.ports[i].name):
			var pin=q+Vector2(-23,0)
			ink.draw_circle(pin,10.,Color("#0b1b2cec"))
			ink.draw_texture_rect(preload("res://ui/maritime.gd").icon("anchor"),Rect2(pin-Vector2(8,8),Vector2(16,16)),false)
		var column := 2 if active else (0 if zoom<.004 else 1)
		var row := int(discovered.has(i))
		var pin_rect := Rect2(q-Vector2.ONE*PIN_SIZE*.5, Vector2.ONE*PIN_SIZE)
		var source := Rect2(Vector2(column,row)*PIN_SIZE*PIN_SCALE,Vector2.ONE*PIN_SIZE*PIN_SCALE)
		ink.draw_texture_rect_region(port_pins,pin_rect,source)
		if active:ink.draw_arc(q,9.,0,TAU,25,GOLD,1.5,true)
		var name_text:String=atlas.ports[i].name
		if zoom<.0026 and not active and i!=home and not preload("res://world/yards.gd").HOME.has(name_text) and name_text not in ["Cape Town","Suez","Panama City","Sydney","San Francisco","Auckland","Nuuk","Reykjavík","Valparaíso","Buenos Aires","Mumbai","Singapore"]:continue
		if not port_widths.has(name_text):port_widths[name_text]=font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var width:float=port_widths[name_text]
		var featured:bool=active or i==home
		for shift in [Vector2(8,-6),Vector2(-width-8,-6),Vector2(8,14),Vector2(-width-8,14),Vector2(12,-23),Vector2(-width-12,-23),Vector2(12,30),Vector2(-width-12,30),Vector2(12,46),Vector2(-width-12,46)]:
			var tx=q+shift;var rect=Rect2(tx-Vector2(2,14),Vector2(width+4,17))
			if featured:rect=rect.grow(4.)
			if area.encloses(rect) and label_clear(label_bands,rect):
				if absf(shift.y)>15.:ink.draw_line(q,tx+Vector2(0 if shift.x>0 else width,-5),Color("#d9d5ba91"),1.,true)
				if featured:
					ink.draw_rect(rect,Color("#071925ee"))
					ink.draw_rect(rect,GOLD,false,1.,true)
				ink.draw_string_outline(font,tx,name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color("#243c3b"))
				ink.draw_string(font,tx,name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,GOLD if featured else PAPER)
				reserve_label(label_bands,rect)
				break
	if zoom>=Survey.MIN_ZOOM:
		for band in structures:
			if not label_bands.has(band):label_bands[band]=[]
			label_bands[band].append_array(structures[band])
		paint_soundings(label_bands)
	# Water names yield to port labels at every scale.
	for item in WATER:
		if zoom<float(item[3]):continue
		var lat:=float(item[1])
		var y:=34530.-2000.*rad_to_deg(asinh(tan(deg_to_rad(lat)))) if lat>=10. else 14428.+(10.-lat)*2224.
		var center=on_sheet(atlas.world.near_to(Vector2(152270.+2000.*float(item[2]),y),cached_focus))
		if not sea_widths.has(item[0]):sea_widths[item[0]]=font.get_string_size(item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var width:float=sea_widths[item[0]]
		var r=Rect2(center-Vector2(width*.5,10),Vector2(width,20))
		if area.encloses(r) and label_clear(label_bands,r.grow(4)):
			ink.draw_string(font,r.position+Vector2(0,16),item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#a4caca"))
			reserve_label(label_bands,r)
func at_town(id:int,local:Vector2)->Vector2:
	return on_sheet(atlas.world.near_to(atlas.at(id,local),cached_focus))

func draw_town(id:int):
	var plan:Dictionary=atlas.ports[id].city
	var area:=Rect2(Vector2.ZERO,paper_size).grow(40.*zoom)
	for road in plan.get("roads",[]):
		var path:=PackedVector2Array()
		for v in road[3]:path.append(at_town(id,Vector2(v[0],v[1])))
		if path.size()<2:continue
		ink.draw_polyline(path,Color("#46331caa"),maxf(.7,road[1]*zoom+1.),true)
		ink.draw_polyline(path,Color("#debb83"),maxf(.54,road[1]*zoom),true)
	for tree in plan.get("trees",[]):
		var at:=at_town(id,Vector2(tree[0],tree[1]))
		if not area.has_point(at):continue
		var r:float=clampf(float(tree[3])*.31,1.,3.4)*zoom
		ink.draw_circle(at+Vector2(.5,.5)*r,r,Color("#0d160e85"))
		ink.draw_circle(at,r,Color("#203417"))
		for k in 5:
			var leaf:=Vector2.RIGHT.rotated(float(k)*TAU/5.+at.x)*r*.4
			ink.draw_circle(at+leaf,r*.57,Color("#405e26").lerp(Color("#9ca54d"),.44-.34*leaf.normalized().y-.15*leaf.normalized().x))
		ink.draw_circle(at-Vector2(.18,.22)*r,r*.34,Color("#a0ac4d"))
	for b in plan.buildings:
		var q:=at_town(id,Vector2(b[10],b[11]))
		if not area.has_point(q):continue
		var a:float=atlas.ports[id].angle+b[3]
		var u:Vector2=Vector2.RIGHT.rotated(a)*b[8]*zoom*.5
		var v:Vector2=Vector2.DOWN.rotated(a)*b[9]*zoom*.5
		if plan.waterfront.has(b[0]) and not plan.has("district"):
			var rect:Rect2=plan.waterfront[b[0]].shape
			q=at_town(id,rect.get_center())
			u=Vector2.RIGHT.rotated(atlas.ports[id].angle)*rect.size.x*zoom*.5
			v=Vector2.DOWN.rotated(atlas.ports[id].angle)*rect.size.y*zoom*.5
		var t:Vector2=q+Vector2(1.8,2.8)*zoom
		var warmth:float=absf(sin(b[10]*1.735+b[11]*.47))
		var roof:=Color("#ae4f30").lerp(Color("#ecab6a"),warmth) if b[0]!="receiving" else Color("#e2cc9c")
		var lit:bool=v.dot(Vector2(.61,.78))>0.
		var dark:=roof.darkened(.47)
		var edge:=PackedVector2Array([q-u-v,q+u-v,q+u+v,q-u+v,q-u-v])
		ink.draw_polyline(edge,Color("#452914"),1.8,true)
		ink.draw_colored_polygon(PackedVector2Array([t-u-v,t+u-v,t+u+v,t-u+v]),Color("#190e09aa"))
		if zoom>.65:
			var drop:Vector2=Vector2(.48,1.06)*zoom
			for j in 4:
				var p:Vector2=edge[j]
				var r:Vector2=edge[j+1]
				if (r-p).cross(drop)>=0.:continue
				ink.draw_colored_polygon(PackedVector2Array([p,r,r+drop,p+drop]),Color("#c99564") if r.x<p.x else Color("#795338"))
				ink.draw_line(p+drop,r+drop,Color("#402a1c"),.85,true)
		ink.draw_colored_polygon(PackedVector2Array([q-u-v,q+u-v,q+u,q-u]),roof if lit else dark)
		ink.draw_colored_polygon(PackedVector2Array([q-u,q+u,q+u+v,q-u+v]),dark if lit else roof)
		if zoom>.8:
			for k in range(-5,6):
				var c:=q+u*(k/6.)
				ink.draw_line(c-v,c+v,Color("#4b261938"),.75,true)
			ink.draw_line(q-u-v,q+u-v,Color("#ffdaa6"),.7,true)
			ink.draw_line(q-u+v,q+u+v,Color("#441f13"),1.2,true)
			for sign_dir in [-1.,1.]:
				var peak:Vector2=q+u*sign_dir
				var hip:Vector2=peak-u*sign_dir*.29
				ink.draw_colored_polygon(PackedVector2Array([peak-v,peak+v,hip]),roof.darkened(.28 if u.x*sign_dir>0 else .09))
				ink.draw_line(peak-v,hip,Color("#ffd197b3"),.65,true)
				ink.draw_line(peak+v,hip,Color("#3c1f14b3"),.85,true)
			var chimney:=q+u*.58+v*.25
			ink.draw_rect(Rect2(chimney,Vector2.ONE*zoom*1.05),Color("#603526"))
			ink.draw_line(chimney,chimney+Vector2.RIGHT*zoom,Color("#f4ce95"),.65)
		ink.draw_line(q-u*.71,q+u*.71,Color("#ffd89a"),1.05,true)

func paint_harbor(occupied:Dictionary):
	if not game:return
	var area:=Rect2(cached_focus-paper_size/(2.*zoom),paper_size/zoom).grow(400.)
	for id in atlas.ports.size():
		var location:Vector2=atlas.world.near_to(atlas.ports[id].p,cached_focus)
		if not area.has_point(location):continue
		draw_town(id)
		var port=game.ocean.harbors.get(id)
		var shapes:Array=port.dock_shapes if is_instance_valid(port) else Survey.fixed_docks(atlas.ports[id].city,id)
		for shape in shapes:
			var poly:=PackedVector2Array()
			for point in shape.points:poly.append(on_sheet(atlas.world.near_to(atlas.at(id,point),cached_focus)))
			var extent:=Rect2(poly[0],Vector2.ZERO)
			for point in poly:extent=extent.expand(point)
			reserve_label(occupied,extent.grow(4.))
			var shadow:=PackedVector2Array()
			for point in poly:shadow.append(point+Vector2(1.3,2.2))
			ink.draw_colored_polygon(shadow,Color("#071c2490"))
			ink.draw_colored_polygon(poly,Color("#885434"))
			if poly.size()==4 and zoom>.48:
				var k:=0 if poly[0].distance_to(poly[1])>poly[1].distance_to(poly[2]) else 1
				var n:=clampi(roundi(poly[k].distance_to(poly[k+1])/3.),2,130)
				for j in range(1,n):
					var u:=poly[k].lerp(poly[k+1],float(j)/n)
					var v:=poly[(k+3)%4].lerp(poly[(k+2)%4],float(j)/n)
					ink.draw_line(u,v,Color("#4c2d1cc9"),.8,true)
					if j%4==0:
						for end in [u,v]:ink.draw_circle(end,1.65,Color("#3e2719"));ink.draw_circle(end-Vector2(.3,.3),1.,Color("#fee0a0"))
			poly.append(poly[0]);ink.draw_polyline(poly,Color("#f0bf73"),1.4,true)
	# Only mark modeled rocks at water level, from the same seeded transforms as the coast.
	var stands=game.ocean.stands
	for key in stands.cells:
		var groups:Dictionary=stands.cells[key][2]
		for pose in groups.get("Rock",[]):
			var at:Vector2=Vector2(key)*stands.CELL+Vector2(pose.origin.x,pose.origin.z)
			var q:=on_sheet(atlas.world.near_to(at,cached_focus))
			if not Rect2(Vector2.ZERO,paper_size).has_point(q) or atlas.height_at(at)>.35:continue
			reserve_label(occupied,Rect2(q-Vector2.ONE*7.,Vector2.ONE*14.))
			ink.draw_circle(q,4.,Color("#162437"))
			for a in [Vector2(2.5,2.5),Vector2(-2.5,2.5)]:ink.draw_line(q-a,q+a,GOLD,1.3,true)

# Contour labels are sparse and cached with the sheet. Bracket each crossing
# against the game floor, including the wet side of a steep coast. Reject
# discontinuities instead of attaching a number to an unverified gradient.
func contour_labels(occupied:Dictionary):
	const LEVELS:=[2.,5.,10.,20.]
	var stride:float=36./zoom
	var first:Vector2=((cached_focus-paper_size*.5/zoom)/stride).ceil()*stride
	var across:=ceili(paper_size.x/36.)+1
	var above:=PackedFloat32Array()
	above.resize(across)
	var spaced:Dictionary={}
	for y in ceili(paper_size.y/36.)+1:
		var left:=0.
		for x in across:
			var at:=first+Vector2(x,y)*stride
			var d:=Survey.depth(atlas,at)
			var up:=above[x];above[x]=d
			if x>0 and absf(d-left)>.025:label_crossing(at,d,at-Vector2(stride,0),left,LEVELS,occupied,spaced)
			if y>0 and absf(d-up)>.025:label_crossing(at,d,at-Vector2(0,stride),up,LEVELS,occupied,spaced)
			left=d

func label_crossing(a:Vector2,da:float,b:Vector2,db:float,levels:Array,occupied:Dictionary,spaced:Dictionary):
	for level:float in levels:
		if minf(da,db)>level or maxf(da,db)<=level:continue
		var q:=on_sheet(a.lerp(b,(level-da)/(db-da)))
		if not label_clear(spaced,Rect2(q-Vector2(65,43),Vector2(130,86))):continue
		var low:=a if da<db else b
		var high:=b if da<db else a
		var mid:=low;var depth:=0.
		for i in 10:
			mid=(low+high)*.5;depth=Survey.depth(atlas,mid)
			if absf(depth-level)<.006:break
			if depth<level:low=mid
			else:high=mid
		if absf(depth-level)>.035:continue
		q=on_sheet(mid)
		var box:=Rect2(q-Vector2(22,10),Vector2(44,20))
		if not Rect2(Vector2.ONE*(BLEED+3.),size-Vector2.ONE*6.).encloses(box):continue
		if not clear_of_course(q) or not label_clear(occupied,box.grow(4.)) or not label_clear(spaced,box.grow(29.)):continue
		var tint:=Color("#ffdea1") if level==2. else Color("#bce9df")
		ink.draw_rect(box,Color("#04202fef"));ink.draw_rect(box,tint,false,1.,true)
		ink.draw_string(C.display(),box.position+Vector2(0,15),"%d m"%level,HORIZONTAL_ALIGNMENT_CENTER,44,14,tint)
		reserve_label(occupied,box.grow(8.));reserve_label(spaced,box.grow(68.))
		break

func paint_soundings(occupied:Dictionary):
	# Allow for cached panning under the fixed compass and scale.
	var scale_width:float=nice_scale(95./zoom)*zoom+41.
	reserve_label(occupied,Rect2(Vector2(0,paper_size.y-46.-2.*BLEED),Vector2(scale_width+2.*BLEED,46.+2.*BLEED)))
	reserve_label(occupied,Rect2(Vector2(paper_size.x-108.-2.*BLEED,0),Vector2.ONE*(108.+2.*BLEED)))
	index_legs()
	contour_labels(occupied)
	var step:=nice_scale(82./zoom)
	var top:Vector2=cached_focus-paper_size*.5/zoom
	var first:Vector2=(top/step).ceil()*step
	for y in ceili(paper_size.y/(step*zoom)):
		for x in ceili(paper_size.x/(step*zoom)):
			var at:=first+Vector2(x,y)*step
			var q:=on_sheet(at)
			var d:=Survey.depth(atlas,at)
			if d<.05 or d>99.:continue
			# Thin repeated offshore readings on a world-anchored grid.
			var cell:=Vector2i((at/step).round())
			if d>5. and posmod(cell.x+2*cell.y,4 if d>=10. else 3)!=0:continue
			var r:=Rect2(q-Vector2(21,10),Vector2(42,20))
			if not label_clear(occupied,r) or not clear_of_course(q) or q.distance_to(on_sheet(atlas.world.near_to(vessel,cached_focus)))<30.:continue
			var txt:="%.1f"%d
			ink.draw_string_outline(C.Face,q+Vector2(-20,6),txt,HORIZONTAL_ALIGNMENT_CENTER,40,16,4,Color("#04212bf5"))
			ink.draw_string(C.Face,q+Vector2(-20,6),txt,HORIZONTAL_ALIGNMENT_CENTER,40,16,GOLD if d<=.6 else Color("#f1fff2"))
			reserve_label(occupied,r)

static func nice_scale(value:float)->float:
	var unit:=pow(10.,floor(log(value)/log(10.)))
	return unit*(1. if value/unit<1.5 else 2. if value/unit<3.5 else 5. if value/unit<7.5 else 10.)

func furniture():
	var pt:=Vector2(size.x-56,57)
	draw_circle(pt,49,Color("#081728c8"))
	draw_arc(pt,47,0,TAU,96,GOLD,1.2,true)
	draw_arc(pt,24,0,TAU,64,Color("#f7d88583"),.85,true)
	draw_arc(pt,35,0,TAU,64,Color("#dbb578b8"),1.,true)
	for i in 32:
		var d:=Vector2.UP.rotated(i*TAU/32.)
		draw_line(pt+d*31.,pt+d*(25. if i%4==0 else 29.),GOLD,1.,true)
	for i in 8:
		var d:=Vector2.UP.rotated(i*TAU/8.)
		var side:=d.orthogonal()*3.
		var tip:=pt+d*(20. if i%2==0 else 12.)
		draw_colored_polygon(PackedVector2Array([pt,pt+side,tip]),GOLD)
		draw_colored_polygon(PackedVector2Array([pt,pt-side,tip]),Color("#927548"))
	draw_circle(pt,3.,Color("#082030"));draw_arc(pt,3.,0,TAU,16,GOLD,1.,true)
	for i in 4:
		var loc:=pt+Vector2.UP.rotated(i*PI*.5)*40.+Vector2(-8.,5.)
		draw_string(C.Face,loc,["N","E","S","W"][i],HORIZONTAL_ALIGNMENT_CENTER,16,13,GOLD if i==0 else PAPER)
	var length:=nice_scale(95./zoom)
	var span:float=length*zoom
	var s:=Vector2(25,size.y-16)
	draw_rect(Rect2(s-Vector2(11,25),Vector2(span+22,35)),Color("#081728db"))
	draw_line(s,s+Vector2(span,0),GOLD,2.)
	for x in [0.,span*.5,span]:draw_line(s+Vector2(x,-3),s+Vector2(x,3),GOLD,1.3)
	draw_string(C.Face,s+Vector2(-7,-7),("%.1f NM"%(length/1852.)) if length>=1852 else "%d m"%roundi(length),HORIZONTAL_ALIGNMENT_CENTER,span+14,12,PAPER)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#c8a367"),false,2.)

func _draw():
	if atlas==null:return
	paper_size=size+Vector2.ONE*2.*BLEED
	var density:=get_viewport().get_final_transform().get_scale()*get_global_transform().get_scale()
	var pixels:=Vector2i((paper_size*density.max(Vector2.ONE)).ceil())
	# Supersample the cached sheet only. Bound texture cost on large displays.
	var ratio:=minf(1.32, minf(3100./pixels.x,2000./pixels.y))
	if ratio>1.:pixels=Vector2i((Vector2(pixels)*ratio).ceil())
	var harbor_key:=0
	if game and zoom>=Survey.MIN_ZOOM:
		for id in game.ocean.harbors:harbor_key=hash([harbor_key,id,game.ocean.harbors[id].dock_shapes.size()])
	if game and zoom>=Survey.MIN_ZOOM:harbor_key=hash([harbor_key,game.ocean.stands.position_cell])
	var key=[atlas,paper_size,pixels,zoom,home,destination,discovered.size(),harbor_key]
	update_reading()
	var shift:Vector2=(cached_focus-focus_point)*zoom
	# Ignore travel along the first leg. Reprint ink once after editing a
	# waypoint, without rebuilding the depth texture or panning the sheet.
	var course:int=hash(marks) if zoom>=Survey.MIN_ZOOM and moving_mark<0 else printed_course
	if key!=cached_key or maxf(absf(shift.x),absf(shift.y))>=BLEED:
		cached_key=key;cached_focus=focus_point;shift=Vector2.ZERO;printed_course=course
		sheet.size=pixels;ink.scale=Vector2(pixels)/paper_size
		ink.queue_redraw();base_ink.scale=ink.scale;coast_ink.queue_redraw();base_ink.queue_redraw();sheet.render_target_update_mode=SubViewport.UPDATE_ONCE
	elif course!=printed_course:
		printed_course=course;ink.queue_redraw();sheet.render_target_update_mode=SubViewport.UPDATE_ONCE
	draw_texture_rect_region(sheet.get_texture(),Rect2(Vector2.ZERO,size),Rect2((Vector2.ONE*BLEED-shift)*ink.scale,size*ink.scale))
	for j in marks.size():
		var where:=project_mark(marks[j])
		draw_circle(where,6.5,Color("#0b192b"));draw_arc(where,5,0,TAU,24,GOLD,2,true)
		draw_string(C.Face,where+Vector2(7,-5),str(j+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,PAPER)
	for i in range(1,track.size()):
		for wrap_dx in [-720000.,0.,720000.]:
			var offset:=Vector2(wrap_dx,0.)
			var v:=project(track[i-1]+offset);var u:=project(track[i]+offset)
			if Rect2(Vector2.ZERO,size).intersects(Rect2(v,Vector2.ONE).expand(u)):
				draw_line(v,u,Color("#051c2bd0"),5.,true)
				if v.distance_to(u)<5000:draw_dashed_line(v,u,Color("#ffe19a"),2.5,8.)
				else:draw_line(v,u,GOLD,2.)
	var pos:=project(atlas.world.near_to(vessel,focus_point))
	# At harbor zoom a distant ship can project millions of pixels away.
	# Never triangulate sub-pixel offsets at that precision.
	if Rect2(Vector2.ZERO,size).grow(14.).has_point(pos):
		var arrow:=PackedVector2Array()
		for v in [Vector2(0,-9),Vector2(5,7),Vector2(0,4),Vector2(-5,7)]:arrow.append(pos+v.rotated(heading))
		draw_circle(pos,11.,Color("#071a2bd9"));draw_arc(pos,12.,0,TAU,40,GOLD,1.5,true)
		draw_colored_polygon(arrow,GOLD)
	furniture()
