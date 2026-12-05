extends SceneTree
func _initialize():call_deferred("sail")
func sail():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.new_game(11,0,0);g.set_process(false);g.set_physics_process(false)
	g.tied=false;g.ashore=false;g.helm=true;g.muted=true;g.sail=1.;g.p=Vector2(-5800,-32600)
	g.set_dest(10);g.clock=14400.;g.heading=deg_to_rad(g.pilot_bearing)
	var t:=0.;var dist:=0.;var integrated:=0.;var turns:=0;var opening:float=g.remaining_nm;var side:=1.
	var tack:=0.;var worst:=0.;var resumed:=false
	while t<7200. and g.remaining_nm>.09:
		var dt:=.5
		g.closest=g.atlas.nearest(g.p)
		var desired:=deg_to_rad(float(g.pilot_bearing))
		if absf(angle_difference(desired,g.from))<.83:
			if tack<=0.:side=-side;turns+=1;tack=42.
			desired=g.from+side*.95
			tack-=dt
		g.heading=rotate_toward(g.heading,desired,.12*dt)
		g.trim=clampf((absf(g.apparent)-.48)/2.58,0,1)
		var old:Vector2=g.p
		g._physics_process(dt)
		dist+=g.p.distance_to(old);integrated+=absf(g.speed)*dt
		worst=maxf(worst,g.p.distance_to(g.ui.chart.track[0]))
		t+=dt
		if not resumed and t>600.:
			g.write_save();g.read_save();resumed=true
		if fposmod(t,120.)==0.:await process_frame
	print("HELM seconds ",t," start ",opening," remaining ",g.remaining_nm," traveled m ",dist," integrated m ",integrated," worst origin ",worst," tacks ",turns," resume ",resumed)
	var fail:bool=worst>.001 or g.remaining_nm<0 or g.remaining_nm>.09 or not resumed
	g.queue_free();await process_frame;quit(int(fail))
