extends SceneTree
const Drive=preload("res://sail_response.gd")
func _initialize():call_deferred("run")
func run():
	var a=load("res://atlas.gd").new();a.setup()
	var e=load("res://freight_book.gd").new();e.initialize(a)
	var traffic=load("res://traffic.gd").new();root.add_child(traffic);traffic.setup(a,e)
	var count:=0;var errors:=0;var max_diff:=0.
	for hull in 7:
		for wind in [0.,2.,7.,12.]:
			for fill in [0.,.5,1.]:
				var s:Dictionary=traffic.catalog[0].duplicate();s.type=hull;s.uid=999;s.n=0;s.s=a.length_between(s.a,s.b)*.5
				var lane:Dictionary=traffic.track(s);traffic.prepare(s,lane)
				s.speed=1.2;s.load_kg=e.Fleet.SLOTS[hull]*30.*fill
				var initial:float=s.speed
				var forward:=Vector2.from_angle(s.bow);var air:=forward.orthogonal()*float(wind)
				var wind_angle:=absf(forward.angle_to(-air+initial*forward));var true_angle:=absf(forward.angle_to(-air.normalized()))
				s.trim=clampf((wind_angle-.48)/2.58,0.,1.)
				traffic.move_merchant(s,lane,999,air,.05)
				forward=Vector2.from_angle(s.bow);wind_angle=absf(forward.angle_to(-air+initial*forward));true_angle=absf(forward.angle_to(-air.normalized()))
				var efficiency:=maxf(.06,1.-1.55*absf(s.trim-clampf((wind_angle-.48)/2.58,0.,1.)))
				var player:=Drive.speed_step(hull,initial,wind,Drive.drive(hull==0,wind_angle,true_angle),s.canvas,efficiency,fill,.05)
				max_diff=maxf(max_diff,absf(player-s.speed))
				if absf(player-s.speed)>.0001:errors+=1
				count+=1
	print("PARITY ",count," combinations · max m/s difference ",max_diff," · failures ",errors)
	quit(int(errors>0))
