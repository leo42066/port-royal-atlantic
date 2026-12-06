extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);await process_frame
	g.process_mode=Node.PROCESS_MODE_DISABLED
	for name_text in ["St. Augustine","Charleston","Boston","Port Morant"]:
		for id in g.atlas.ports.size():
			var town=g.atlas.ports[id]
			if town.name!=name_text and not (name_text=="Charleston" and town.name=="Charles Town"):continue
			g.ocean.stream_at(town.p+Vector2(4500,0))
			var times=[];var started=0
			for i in 1460:
				var dist=2450.-i*.83
				var t=Time.get_ticks_usec()
				if g.ocean.has_method("stream_ports"):g.ocean.stream_ports(town.p+Vector2(dist,0))
				else:
					if dist<1500 and not g.ocean.harbors.has(id):
						var h=load("res://harbor.gd").new();g.ocean.add_child(h);h.atlas=g.atlas;h.build(town,id,g.ocean.foliage);g.ocean.harbors[id]=h
				times.append((Time.get_ticks_usec()-t)*.001)
				if times.back()>15 and g.ocean.has_method("stream_ports") and g.ocean.pending_ports.has(id):print("STAGE ",g.ocean.pending_ports[id].stage, " ",times.back())
				if not started and g.ocean.harbors.has(id):started=int(dist)
				OS.delay_usec(4000);await process_frame
			if not started:quit(1);return
			times.sort();print(name_text," harbor build max %.3f p99 %.3f ms, available %d m"%[times.back(),times[1445],started])
			if name_text=="St. Augustine" and OS.has_environment("INSPECT"):
				var h=g.ocean.harbors[id]
				for ob in h.waterfront.models:
					print(ob.name)
					for m in ob.find_children("*","MeshInstance3D",true,false):print(m.name," ",m.mesh.get_aabb())
	quit()
