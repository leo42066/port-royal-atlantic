extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var dest:=OS.get_environment("WATCH_DIR")
	if dest!="":RenderingServer.render_loop_enabled=false
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.voyage_music.engaged=true
	g.new_game(12,0,2)
	g.set_process(false);g.set_physics_process(false);g.muted=true
	g.below=true;g.ashore=false;g.helm=false;g.roll=true
	g.below_at=Vector2(1.05,.1);g.pitch=-.32;g.yaw=-.05
	g._process(.016)
	var lot={"id":919,"good":"Sailmaker’s canvas","lb":85,"qty":3,"barrels":0,"origin":12,"dest":0,"done":0,"private":false,"staged":0,"hand":0,"aboard":0}
	g.econ.lots.append(lot)
	for i in 3:
		var box:Dictionary=g.econ.create_piece(lot,i,"staged")
		box.at=Vector3(.95,(.5+i)*g.stow.size_of(box).y+.015*i,-1.9)
		g.econ.move_piece(box,"hold")
		g.stow.sync()
		for n in 65:await physics_frame
		print("STAGE ",i," ",g.stow.bodies[box.uid].position," ", g.stow.bodies[box.uid].rotation," support ",g.stow.bodies["919/0"].position)
	# This is a transform probe, not a fishing action below decks. Keep the
	# real fitted pole in its hand pose independently of inventory selection.
	var setup:Dictionary=g.angling.Gear.setup("LightPole",true)
	var rod=g.angling.View.new()
	g.angling.add_child(rod)
	rod.paint(g,setup,null,g.clock,true)
	var failure:=false
	if dest!="":
		for ui in g.find_children("*","CanvasLayer",true,false):ui.hide()
	for moving in [false,true]:
		g.tied=not moving
		var refs:={}
		var mx:={}
		for n in 300:
			await physics_frame
			g.clock+=1./60.
			if moving:
				g.heading+=.002
				g.p+=Vector2(.042,.03)
				g.heel=.09*sin(float(n)*.05)
			g.stow.step(1./60.)
			g._process(1./60.)
			rod.paint(g,setup,null,g.clock,true)
			if n<120:continue
			if dest!="" and moving and n<192:
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_png(dest.path_join("hold-%02d.png"%(n-120)))
			var pts:={"rod_tip":g.eye.to_local(rod.joint(rod.parts.rod,"LineOut")),"boards":g.eye.to_local(g.interior.to_global(Vector3(.65,0,0)))}
			for uid in g.stow.bodies:
				pts["physical"+str(uid)]=g.stow.bodies[uid].position
				pts["visible"+str(uid)]=g.eye.to_local(g.stow.visuals[uid].global_position)
			if refs.is_empty():refs=pts
			for k in pts:mx[k]=maxf(mx.get(k,0.),pts[k].distance_to(refs[k])*1000.)
		print("MID ",g.stow.bodies["919/2"].position, " lean ",g.stow.list_angle)
		print("HOLD moving=",moving," chart=",g.p," max excursion (mm) ",mx)
		if mx.size()!=8:failure=true
		for v in mx.values():if v>1.:failure=true
	for key in g.stow.bodies:print("POSITION ",g.stow.bodies[key].position)
	var top:RigidBody3D=g.stow.bodies["919/2"]
	var y:=top.position.y
	g.stow.grab(g.econ.packages["919/0"])
	for n in 90:
		await physics_frame
		g.stow.step(1./60.)
	var drop:=y-top.position.y
	print("SUPPORT REMOVED upper crate dropped ",drop," m")
	if drop<.2:failure=true
	print("HOLD WATCH failures=",int(failure))
	g.free();quit(int(failure))
