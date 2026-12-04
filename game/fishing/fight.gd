extends RefCounted
# Per-angler simulation. Commands and elapsed time enter here. Rendering never rolls
# fish behaviour or writes inventory. The full random/timer state lives in the save.
const STEP=1./60.
# run strength, burst seconds, recovery seconds, tendency to turn toward the boat
const FIGHTS={
	"Ballyhoo":[9.,1.1,2.6,.22], "Atlantic herring":[10.,.9,2.3,.31],
	"Atlantic chub mackerel":[17.,1.4,2.5,.27], "Atlantic mackerel":[20.,1.6,2.4,.24],
	"Lane snapper":[24.,1.6,3.6,.16], "Scup":[14.,1.0,2.2,.26],
	"Bar jack":[34.,2.4,4.2,.18], "Black sea bass":[36.,2.0,4.4,.14],
	"Mahi-mahi":[44.,2.4,4.5,.32]}
var rules:=ConfigFile.new()
var rng:=RandomNumberGenerator.new()
var low:float
var high:float
var critical:float
var limit:float
var slack_grace:float
var reaction:float
var pull_rate:float
var ease_rate:float
var retrieval_rate:float
var flight:float
var landing:float
var min_wait:float
var max_wait:float
var near_cast:float
var far_cast:float

func _init():
	rules.load("res://fishing/tuning.cfg")
	low=rules.get_value("tension","ideal_min",30.)
	high=rules.get_value("tension","high",76.)
	critical=rules.get_value("tension","critical",90.)
	limit=rules.get_value("tension","break_at",100.)
	slack_grace=rules.get_value("tension","slack_grace",4.3)
	reaction=rules.get_value("tension","reaction_grace",2.75)
	pull_rate=rules.get_value("tension","pull_rate",18.)
	ease_rate=rules.get_value("tension","release_rate",14.)
	retrieval_rate=rules.get_value("tension","retrieval_rate",12.5)
	flight=rules.get_value("cast","flight_seconds",.64)
	landing=rules.get_value("cast","landing_seconds",1.15)
	min_wait=rules.get_value("cast","min_wait",13.)
	max_wait=rules.get_value("cast","max_wait",48.)
	near_cast=rules.get_value("cast","near",5.)
	far_cast=rules.get_value("cast","far",13.)

func band(t:float) -> String:
	if t<low: return "Slack"
	if t<high: return "Steady"
	if t<critical: return "High"
	return "Ease off"

func begin(r:Dictionary):
	r.phase="fight"
	r.stroke=0.
	r.pattern="rest"
	r.cue="Settling"
	r.stamina=1.0
	r.tension=48.
	r.progress=0.
	r.slack=0.
	r.age=0.
	r.pulse=0.
	r.force=0.
	r.goal_force=0.
	r.remainder=0.

func advance(r:Dictionary,dt:float,pull:bool,roughness:float) -> String:
	var profile:Array=FIGHTS.get(r.get("species",""),[12.,1.4,2.8,.24])
	r.remainder+=dt
	rng.state=r.random_state
	while r.remainder+0.00000001>=STEP:
		r.remainder-=STEP
		r.age+=STEP
		r.pulse-=STEP
		if r.pulse<=0.:
			var state:String=r.get("pattern","rest")
			if state=="warning":
				var run:bool=r.get("run_out",true)
				r.pattern="run"
				r.cue="Running out" if run else "Turning in"
				r.pulse=profile[1]*rng.randf_range(.7,1.18)
				r.goal_force=(float(profile[0]) if run else -float(profile[0])*.75)*r.power*lerpf(.48,1.,r.get("stamina",1.))
			elif state=="run" or r.age<reaction:
				r.pattern="rest";r.cue="Tiring" if r.progress>65. else "Settling"
				r.pulse=profile[2]*rng.randf_range(.65,1.45)
				r.goal_force=rng.randf_range(-4.,5.)*r.power
			else:
				r.pattern="warning";r.run_out=rng.randf()>float(profile[3])
				r.cue="Turning away…" if r.run_out else "Turning toward you…"
				r.pulse=rng.randf_range(.72,1.15);r.goal_force=2.
			r.random_state=rng.state
		r.force=lerpf(r.force,r.goal_force,1.-exp(-STEP*3.))
		var outward:bool=r.get("pattern","")=="run" and r.get("run_out",false)
		var resistance:float=r.force*(1. if pull or r.force<0. else .50)
		var rate:float=(pull_rate if pull else -ease_rate)+resistance+sin(r.age*2.5)*clampf(roughness,0.,1.)*2.7
		r.stroke=minf(.45,float(r.get("stroke",0.))+STEP) if pull else 0.
		r.stamina=maxf(.15,float(r.get("stamina",1.))-STEP*(.022 if r.get("pattern")=="run" else .003))

		if not pull and r.age<reaction: rate*=.26
		r.tension=clampf(r.tension+rate*STEP,0.,limit)
		if r.tension>=limit: return "break"
		if r.tension<low:
			r.slack+=STEP*(.35+.65*(1.-r.tension/low))
			if r.slack>=slack_grace: return "escape"
		else:
			r.slack=maxf(0.,r.slack-STEP*1.7)
		var gained:=0.
		if pull:
			var efficiency:=1. if r.tension>=low and r.tension<high else .23 if r.tension<critical else .025
			gained=retrieval_rate*efficiency*smoothstep(.12,.42,r.stroke)/r.power
		if outward:
			gained=gained*.22-maxf(0.,r.force)*.15
		elif r.tension<low:
			gained-=1.3
		r.progress=clampf(r.progress+STEP*gained,0.,100.)
		if r.progress>=100.: return "land"
	return ""
