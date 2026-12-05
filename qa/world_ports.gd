extends SceneTree
func _initialize():call_deferred("test")
func test():
	var a=load("res://atlas.gd").new()
	a.setup()
	var bad=0
	var samples=0
	for pair in a.world.mesh.traffic:
		var line:PackedVector2Array=a.route(int(pair[0]),int(pair[1]))
		if line.size()<2:quit(2);return
		var hit:=false
		for j in range(1,line.size()):
			var n:=maxi(1,ceili(line[j-1].distance_to(line[j])/28.))
			for k in n+1:
				var p:Vector2=a.world.wrap(line[j-1].lerp(line[j],float(k)/n))
				samples+=1
				if a.height_at(p)>-.64 and not hit:
					hit=true
					print("SHOAL ",pair," ",p," depth ",a.height_at(p))
		if hit:bad+=1
	print("SURVEY ports ",a.ports.size()," routes ",a.world.mesh.traffic.size()," samples ",samples," shoals ",bad)
	quit(int(bad>0))
