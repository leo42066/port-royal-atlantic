extends SceneTree
## Run with the built game pack and pass an output ZIP after --.
const TownEdge = preload("res://art/field/town_edge.gd")

func _initialize():
	var archive := ZIPPacker.new()
	if OS.get_cmdline_user_args().size()!=1 or archive.open(OS.get_cmdline_user_args()[0])!=OK:
		quit(1)
		return
	var plans:Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/cities.json"))
	var frames:Dictionary={}
	for id in range(2,plans.size()):
		var plan:Dictionary=plans[id]
		var edge=TownEdge.for_port(id,plan)
		var paths:Array=[]
		for road in plan.roads:
			var points=PackedVector2Array()
			for xy in road[3]:points.append(Vector2(xy[0],xy[1]))
			paths.append([points,float(road[1])*.5,int(road[2]) in [0,2]])
		for approach in edge.approaches:
			paths.append([PackedVector2Array(approach),.74,false])
		var bounds:=Rect2(paths[0][0][0],Vector2.ZERO)
		for path in paths:
			for point in path[0]:bounds=bounds.expand(point)
		bounds=bounds.grow(12.)
		var scale_factor:=minf(2.,2048./maxf(bounds.size.x,bounds.size.y))
		var size:=Vector2i((bounds.size*scale_factor).ceil())
		var img:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
		for path in paths:
			var radius:float=path[1]*scale_factor
			var pts:PackedVector2Array=path[0]
			for j in range(1,pts.size()):
				var a:Vector2=(pts[j-1]-bounds.position)*scale_factor
				var b:Vector2=(pts[j]-bounds.position)*scale_factor
				if a.is_equal_approx(b):continue
				var box:=Rect2(a,Vector2.ZERO).expand(b).grow(radius+1.)
				for y in range(maxi(0,floori(box.position.y)),mini(size.y,ceili(box.end.y))):
					for x in range(maxi(0,floori(box.position.x)),mini(size.x,ceili(box.end.x))):
						var p:=Vector2(x+.5,y+.5)
						var d:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
						var amount:=clampf(radius+.5-d,0.,1.)
						if amount<=0.:continue
						var c:=img.get_pixel(x,y)
						if path[2]:c.r=maxf(c.r,amount)
						else:c.g=maxf(c.g,amount)
						img.set_pixel(x,y,c)
		archive.start_file("%d.png"%id);archive.write_file(img.save_png_to_buffer());archive.close_file()
		frames[str(id)]=[bounds.position.x,bounds.position.y,size.x/scale_factor,size.y/scale_factor]
	archive.start_file("frames.json");archive.write_file(JSON.stringify(frames).to_utf8_buffer());archive.close_file()
	archive.close();quit()
