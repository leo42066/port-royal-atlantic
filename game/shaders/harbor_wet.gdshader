shader_type spatial;
render_mode cull_disabled;
global uniform vec3 chart_origin;
#include "res://shaders/rain_surface.gdshaderinc"
uniform sampler2D base_map : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint : source_color = vec4(1.);
uniform float response=1.;
uniform bool grain=false;
varying vec3 ground_position;
varying vec3 world_up;
void vertex(){
	ground_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz+chart_origin.xyz;
	world_up=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	ALBEDO=texture(base_map,UV).rgb*tint.rgb;
	ROUGHNESS=.88;SPECULAR=.5;
	float pool=wet_ground(ground_position,normalize(world_up),response,(CAMERA_POSITION_WORLD+chart_origin),mat3(VIEW_MATRIX),ALBEDO,ROUGHNESS,SPECULAR,NORMAL);
	if(grain){NORMAL_MAP=texture(grain_map,UV).rgb;NORMAL_MAP_DEPTH=.8*(1.-pool);}
	else{NORMAL_MAP=vec3(.5,.5,1.);NORMAL_MAP_DEPTH=0.;}
}
