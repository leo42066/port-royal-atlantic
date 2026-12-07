extends ForgeStormListener
# The host listener can be much closer to a sea strike's lower channel than
# to its cloud origin. Keep Forge's event ID, weather and recording seed.
func poll(world:ForgeVoyageWeather,observer:Vector2,altitude:=3.)->Dictionary:
	var events:=super.poll(world,observer,altitude)
	for strike in events.strikes:
		if strike.kind!=0:continue
		var queued:=pending.find_custom(func(item):return item.id==strike.id)
		var sounds:Array=events.thunder
		var delivered:=sounds.find_custom(func(item):return item.id==strike.id)
		if queued<0 and delivered<0:continue
		var arrival:Dictionary=pending[queued] if queued>=0 else sounds[delivered]
		var upper:=ForgeVoyageMap.relative(Vector2(strike.source.x,strike.source.z),observer)
		var lower:=ForgeVoyageMap.relative(Vector2(strike.end.x,strike.end.z),observer)
		var a:=Vector3(upper.x,strike.source.y-altitude,upper.y)
		var b:=Vector3(lower.x,strike.end.y-altitude,lower.y)
		var segment:=b-a
		var fraction:=clampf(-a.dot(segment)/maxf(.001,segment.length_squared()),0.,1.)
		var local:=a+segment*fraction
		var nearest:=ForgeVoyageMap.travel(observer,Vector2(local.x,local.z))
		var sound_speed:float=331.3+.606*float(world.sample(observer,strike.time,altitude,false).temperature_c)
		arrival.source=Vector3(nearest.x,local.y+altitude,nearest.y)
		arrival.distance_m=local.length()
		arrival.arrival=float(strike.time)+local.length()/sound_speed
		arrival.gain_db=-20.*log(maxf(1000.,local.length())/1000.)/log(10.)
		if queued>=0 and arrival.arrival<=world.seconds:sounds.append(pending.pop_at(queued))
	events.thunder.sort_custom(func(a,b):return a.arrival<b.arrival)
	return events
