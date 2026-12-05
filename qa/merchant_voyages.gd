extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g);g.set_process(false);g.set_physics_process(false)
	var t=g.traffic
	var failed:=0;var land:=0;var total:=0;var elapsed:=0.;var peak:=0.
	for key in t.services:
		var lane:Dictionary=t.services[key]
		var pair=key.split("/")[0].split("-")
		for j in 2:
			var dest=int(pair[j]);var origin=int(pair[1-j])
			var s={"type":int(key.split("/")[1]),"s":0.,"a":origin,"b":dest,"n":0,"pilot":2}
			t.claims.clear();t.prepare(s,lane)
			var wind:=Vector2.ZERO;var high:=-INF;var loc:=Vector2.ZERO;var got:=false
			for sec in range(0,int(2.*lane.length+2400.),2):
				if sec%24==0:wind=g.weather.conditions(s.at,sec).flow
				t.move_merchant(s,lane,0,wind,2.)
				peak=maxf(peak,s.speed*1.944)
				if sec%8==0:
					var h:float=g.atlas.height_at(s.at)
					if h>high:high=h;loc=s.at
				if s.phase=="berthed":
					got=true;elapsed+=sec;break
			if not got:failed+=1;print("STRANDED ",key," to ",dest," d ",s.distance,"/",lane.length)
			if high>=0.:land+=1;print("LAND ",key," to ",dest," height ",high," loc ",loc)
			total+=1
			if total%10==0:print("Progress ",total)
	print("VOYAGES ",total," failed ",failed," land ",land," elapsed hours ",elapsed/3600.," peak kn ",peak)
	g.queue_free();await process_frame;quit(int(land>0 or failed>0))
