extends RefCounted
# Per-angler simulation. Commands and elapsed time enter here. Rendering never rolls
# fish behaviour or writes inventory. The full random/timer state lives in the save.
const STEP=1./60.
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
	r.tension=48.
	r.progress=0.
	r.slack=0.
	r.age=0.
	r.pulse=0.
	r.force=0.
	r.goal_force=0.
	r.remainder=0.

func advance(r:Dictionary,dt:float,pull:bool,roughness:float) -> String:
	r.remainder+=dt
	rng.state=r.random_state
	while r.remainder+0.00000001>=STEP:
		r.remainder-=STEP
		r.age+=STEP
		r.pulse-=STEP
		if r.pulse<=0.:
			r.pulse=rng.randf_range(.75,2.3)
			r.goal_force=rng.randf_range(-6.,11.)*r.power
			r.random_state=rng.state
		r.force=lerpf(r.force,r.goal_force,1.-exp(-STEP*3.))
		var rate:float=(pull_rate if pull else -ease_rate)+r.force+sin(r.age*2.5)*clampf(roughness,0.,1.)*2.7
		if not pull and r.age<reaction: rate*=.26
		r.tension=clampf(r.tension+rate*STEP,0.,limit)
		if r.tension>=limit: return "break"
		if r.tension<low:
			r.slack+=STEP*(.35+.65*(1.-r.tension/low))
			if r.slack>=slack_grace: return "escape"
		else:
			r.slack=maxf(0.,r.slack-STEP*1.7)
		if pull:
			var efficiency:=1.0 if r.tension>=low and r.tension<high else .23 if r.tension<critical else .025
			r.progress=minf(100.,r.progress+STEP*retrieval_rate*efficiency/r.power)
		elif r.tension<low:
			r.progress=maxf(0.,r.progress-STEP*1.3)
		if r.progress>=100.: return "land"
	return ""
