extends SceneTree
const Response=preload("res://sail_response.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true
	var count:=0;var failures:=0
	for hull in 7:
		g.new_game(10,0,hull);await process_frame
		g.set_process(false);g.set_physics_process(false)
		var e=g.econ
		var rated:float=g.Fleet.SLOTS[hull]*30.
		for load_case in ["empty","half-even","half-side","full-even","full-side"]:
			e.packages.clear();e.lots.clear();g.stow.sync()
			var fill_ratio:=0. if load_case=="empty" else (.5 if load_case.begins_with("half") else 1.)
			if fill_ratio>0.:
				var bid:Dictionary=e.board[0];bid.qty=4;bid.lb=rated*fill_ratio/(4.*.453592);bid.service=true;bid.barrels=0;bid.bonus=0
				e.accept(0)
				for box in e.packages.values():
					e.move_piece(box,"hold")
					var n:int=box.serial
					box.at=Vector3(g.Fleet.BEAM[hull]*(.20 if load_case.ends_with("side") else (-.20 if n%2==0 else .20)),.48,(n/2-.5)*2.)
			g.stow.sync();g.stow.list_angle=0.;g.stow.step(4.)
			var fill:float=g.stow.mass_fraction
			if absf(fill-fill_ratio)>.10:failures+=1
			if load_case.ends_with("side") and absf(g.stow.list_angle)<.01:failures+=1
			for wind in [1.5,6.3,12.]:
				for deg in [20.,45.,90.,135.,175.]:
					var speed:=0.;var early:=0.;var angle:=deg_to_rad(deg)
					for tick in 180:
						var inflow:=Vector2(sin(angle)*float(wind),cos(angle)*float(wind)+speed)
						var app:=absf(atan2(inflow.x,inflow.y))
						speed=Response.speed_step(hull,speed,wind,Response.drive(hull==0,app,angle),1.,1.,fill,.5)
						if tick==19:early=speed
					var yaw_rate:=Response.rudder(hull,speed,fill)
					print("PHYSICS,",hull,",",load_case,",",wind,",",deg,",",snappedf(early*1.94384,.01),",",snappedf(speed*1.94384,.01),",",snappedf(speed/yaw_rate,.01),",",snappedf(g.stow.draft_change,.001),",",snappedf(g.stow.list_angle,.001))
					if not is_finite(speed) or speed<0. or early>speed+.02:failures+=1
					count+=1
	print("HULLTRIALS ",count," cases; failures=",failures)
	g.free();await process_frame;quit(int(failures>0))
