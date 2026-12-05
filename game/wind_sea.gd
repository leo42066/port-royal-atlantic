extends RefCounted

# Energy travelling east, west, south and north. Fixed wave axes avoid
# rotating the entire surface about the world origin when the wind veers.
var chop:=Vector4.ZERO
var swell:=Vector4.ZERO
var initialized:=false

func advance(dt:float,flow:Vector2):
	var speed:=flow.length()
	var dir:=flow.normalized()
	var weights:=Vector4(maxf(dir.x,0.),maxf(-dir.x,0.),maxf(dir.y,0.),maxf(-dir.y,0.))
	weights*=1./maxf(1.,weights.x+weights.y+weights.z+weights.w)
	var fetch_energy:=pow(clampf(speed/10.,0.,2.2),1.65)
	var target:=weights*fetch_energy
	if not initialized:
		chop=target;swell=target;initialized=true
	if dt<=0.:return
	for axis in 4:
		chop[axis]=lerpf(chop[axis],target[axis],1.-exp(-dt/(55. if target[axis]>chop[axis] else 90.)))
		swell[axis]=lerpf(swell[axis],chop[axis],1.-exp(-dt/(210. if chop[axis]>swell[axis] else 520.)))

func restore(record:Dictionary):
	initialized=record.get("chop") is Vector4 and record.get("swell") is Vector4
	chop=record.chop if initialized else Vector4.ZERO
	swell=record.swell if initialized else Vector4.ZERO

func snapshot()->Dictionary:
	return {"chop":chop,"swell":swell}

func displacement(p:Vector2,t:float)->float:
	var u:=sin(p.dot(Vector2(.023,-.019)))
	var v:=sin(p.dot(Vector2(.015,.027)))
	p+=Vector2(13.*u+7.*v,11.*v-6.*u)
	var a:=p.dot(Vector2(.095,.031))
	var b:=p.dot(Vector2(-.028,.112))
	var c:=p.dot(Vector2(.041,.012))
	var d:=p.dot(Vector2(-.016,.046))
	var short_wave:=Vector4(sin(a-t*.99),sin(a+t*.99+.4),sin(b-t*1.07),sin(b+t*1.07+.8))
	var long_wave:=Vector4(sin(c-t*.65),sin(c+t*.65+1.),sin(d-t*.69),sin(d+t*.69-.6))
	return .11*sin(c+t*.56)+.045*sin(b+t*.94)+.50*chop.dot(short_wave)+.79*swell.dot(long_wave)
