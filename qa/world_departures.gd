extends SceneTree
func _initialize():call_deferred("run")
func run():
	var atlas=load("res://atlas.gd").new()
	atlas.setup()
	var failures:=0
	var passages:=0
	for start in ["Chicago","Toronto","St. Petersburg","Honolulu","Nagasaki","Port Morant","London","Detroit"]:
		var index:int=atlas.ports.find_custom(func(port):return port.name==start)
		if index<0:failures+=1;continue
		for target in range(atlas.ports.size()):
			if target==index:continue
			var points:PackedVector2Array=atlas.route(index,target)
			var clear:=points.size()>=2
			for j in range(1,points.size()):
				if not atlas.world.small_clear(points[j-1],points[j],atlas):
					clear=false;break
			if not clear:print("ROUTE FAILED ",start," to ",atlas.ports[target].name);failures+=1
			passages+=1
		print("DEPARTURE ",start," surveyed")
	print("DEPARTURES routes=",passages," failures=",failures)
	quit(int(failures>0))
