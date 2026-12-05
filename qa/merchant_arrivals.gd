extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	var t=g.traffic
	var fail:=0;var ports={};var cases:=0;var worst:=0.;var land:=0;var peak:=0.
	for key in t.services:
		var lane:Dictionary=t.services[key]
		var pair=key.split("/")[0].split("-")
		for j in 2:
			var dest=int(pair[j]);var origin=int(pair[1-j])
			var s={"type":int(key.split("/")[1]),"s":g.atlas.length_between(origin,dest)*(1.-180./lane.length),"a":origin,"b":dest,"n":0,"pilot":2}
			t.claims.clear();t.prepare(s,lane)
			var got:=false;var out:=false
			var prior:Vector2=s.at;var prev:float=s.bow;var high:=-INF
			var wind:=Vector2.ZERO
			for sec in 900:
				if sec%12==0:wind=g.weather.conditions(s.at,sec).flow
				t.move_merchant(s,lane,0,wind,1.)
				if s.phase=="berthed":
					if not got:ports[dest]=true
					got=true
				var step:Vector2=s.at-prior
				peak=maxf(peak,step.length()*1.944)
				worst=maxf(worst,absf(angle_difference(prev,s.bow)))
				high=maxf(high,g.atlas.height_at(s.at))
				prior=s.at;prev=s.bow
				if got and s.phase=="sea" and s.distance>110.:
					out=true;break
			if high>=-.45:land+=1;print("SHALLOW ",key," to ",dest," height ",high)
			if not out:
				print("FAIL ",key," to ",dest," arrived ",got," phase ",s.phase," remaining ",lane.length-s.distance," off ",s.offset," speed ",s.speed," at ",s.at)
				fail+=1
			cases+=1
	print("ARRIVALS ",cases," failed ",fail," ports ",ports.size()," shallow ",land," peak kn ",peak," max turn deg/s ",rad_to_deg(worst))
	quit(int(fail>0 or land>0 or ports.size()!=49 or peak>14.))
