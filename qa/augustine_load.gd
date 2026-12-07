extends SceneTree
const KNOT:=.514444
class SevenKnots extends "res://weather/hosted_voyage.gd":
	var bearing:=deg_to_rad(81.)
	func conditions(_point:Vector2,_t:float)->Dictionary:
		return {"bearing":bearing,"speed_mps":7.*KNOT,"flow":Vector2(-sin(bearing),cos(bearing))*7.*KNOT}
func _initialize():call_deferred("run")
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true;g.muted=true
	var freeze:=SevenKnots.new()
	var old=g.weather
	for fill in [0,28,56]:
		g.weather=old;g.new_game(10,0,3);g.set_process(false);g.set_physics_process(false)
		if fill>0:
			var bid=g.econ.board[0];bid.qty=fill;bid.good="Sailmakers’ canvas";bid.lb=85;bid.dest=2;bid.service=true;bid.barrels=0;bid.bonus=0
			g.econ.accept(0)
			for box in g.econ.packages.values():
				g.econ.move_piece(box,"hold")
				var k:int=box.serial
				box.at=Vector3(((k%4)-1.5)*.70,.3+floori(k/40.)*.78,((k/4)%10-4.5)*.85)
			g.stow.sync();g.stow.step(1./60.)
		freeze.chart=old.chart;freeze.atlas=g.atlas;freeze.world=old.world;g.weather=freeze
		g.sail=1.;g.trim=.3
		var start:Vector2=g.p
		g.interact()
		for j in 300:g._physics_process(.1)
		print("DEPART packages ",fill," released ",not g.tied," travel30s ",snappedf(g.p.distance_to(start),.1)," speed kn ",snappedf(g.speed/KNOT,.01)," mass fraction ",snappedf(g.stow.mass_fraction,.001))
		var roadstead:Vector2=g.atlas.at(10,Vector2(4200,0))
		for angle in [35,60,90]:
			g.p=roadstead;g.push_off_velocity=Vector2.ZERO;g.speed=0.;g.heading=freeze.bearing+deg_to_rad(angle);g.turn=0.;g.sail=1.;g.helm=true;g.tied=false
			var early:=0.
			for j in 900:
				g.trim=clampf((absf(float(g.apparent))-.48)/2.58,0,1)
				g._physics_process(.1)
				if j==99:early=g.speed/KNOT
			print("POLAR packages ",fill," angle ",angle," 10s kn ",snappedf(early,.01)," 90s kn ",snappedf(g.speed/KNOT,.01)," mass kg ",snappedf(g.stow.mass_fraction*g.Fleet.SLOTS[3]*30.,.1))
	g.weather=old;g.free();await process_frame;quit()
