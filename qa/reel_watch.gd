extends SceneTree
func _initialize():
	var sim=load("res://fishing/fight.gd").new()
	var gains:Array[float]=[]
	var stalled:=0
	for seed_value in range(1,65):
		var rng:=RandomNumberGenerator.new();rng.seed=seed_value
		var r:={"species":"Mahi-mahi","power":1.48,"random_state":rng.state}
		sim.begin(r)
		# A fish already engaged in a run, after the initial bite grace period.
		r.age=5.;r.tension=30.;r.progress=25.;r.pulse=.01
		r.pattern="warning";r.run_out=true
		for tick in 900:
			var prev:float=r.progress
			sim.advance(r,1./60.,true,.25)
			if r.progress<=prev:stalled+=1
			if r.tension>=70.:break
		if r.tension<70.:quit(2);return
		gains.append(r.progress-25.)
	gains.sort()
	print("64 runs from 30 to 70. Net min / median / max ",gains.front()," / ",gains[32]," / ",gains.back()," stalled ticks ",stalled)
	quit(int(stalled>0))
