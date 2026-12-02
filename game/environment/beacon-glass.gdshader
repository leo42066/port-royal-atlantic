shader_type spatial;
render_mode blend_mix, cull_disabled;
global uniform float harbor_dusk;
varying vec3 here;
void vertex(){here=VERTEX;}
void fragment(){
	float gallery=step(14.95,here.y)*step(here.y,17.04);
	float transmission=gallery*harbor_dusk;
	float angle=atan(here.z,here.x);
	float candles=.78+.22*cos(10.*angle);
	float offset=(here.y-15.98)/.58;
	float band=exp(-offset*offset);
	ALBEDO=vec3(.18,.21,.20);
	EMISSION=vec3(1.1,.48,.115)*transmission*band*candles;
	ROUGHNESS=.21;
	ALPHA=.19+transmission*band*.55;
}
