extends RefCounted
# Mean interval 3,130 seconds of active passage. The distribution deliberately
# has no regular appointments or guaranteed encounter count.
static func interval(rng:RandomNumberGenerator)->float:
	return 160.+2970.*exp(.48*rng.randfn()-.1152)

static func reward(rng:RandomNumberGenerator)->Dictionary:
	var roll:=rng.randf()
	if roll<.12:return {"item":"empty","amount":0}
	if roll<.39:return {"item":"food","amount":rng.randi_range(1,3)}
	if roll<.69:return {"item":"water","amount":rng.randi_range(2,6)}
	if roll<.90:return {"item":"bait","amount":rng.randi_range(2,6)}
	# Truncated geometric tail, each integer from 1 to 100 possible.
	var a:=.958
	var coins:=clampi(1+floori(log(1.-rng.randf()*(1.-pow(a,100)))/log(a)),1,100)
	return {"item":"silver","amount":coins}
