shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled,depth_draw_never;
global uniform vec3 chart_origin;
#include "res://shaders/rain_surface.gdshaderinc"

uniform vec3 motion;
uniform vec3 fall_axis=vec3(0.,-1.,0.);
uniform float fall;
uniform float daylight=1.;
varying float opacity;
varying float shade;

void vertex(){
	vec3 eye=INV_VIEW_MATRIX[3].xyz;
	vec3 box=vec3(42.,24.,42.);
	vec3 offset=mod(INSTANCE_CUSTOM.xyz*box+motion-mod(chart_origin,box)-eye+box*.5,box)-box*.5;
	vec3 center=eye+offset;
	float distance_to_eye=length(offset);
	vec3 direction=normalize(fall_axis);
	vec3 across=cross(normalize(-offset+vec3(.0001)),direction);
	vec3 side=across/max(.15,length(across));
	float width=(.008+.00095*distance_to_eye)*mix(.78,1.20,INSTANCE_CUSTOM.w);
	float length_m=mix(.10,.28,INSTANCE_CUSTOM.w)*mix(.8,1.34,fall);
	vec3 pos=center+side*VERTEX.x*width+direction*VERTEX.y*length_m;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
	opacity=smoothstep(.68,2.,distance_to_eye)*(1.-smoothstep(16.,21.,length(offset.xz)))
		*(1.-smoothstep(9.,12.,abs(offset.y)))*sky_exposure(center.xz+chart_origin.xz);
	shade=INSTANCE_CUSTOM.w;
}
void fragment(){
	float line=1.-smoothstep(.15,.50,abs(UV.x-.5));
	float taper=smoothstep(0.,.19,UV.y)*(1.-smoothstep(.57,1.,UV.y));
	ALBEDO=mix(vec3(.13,.19,.23),vec3(.73,.82,.87),shade)*mix(.23,1.,daylight);
	ALPHA=opacity*line*taper*mix(.48,.87,fall);
}
