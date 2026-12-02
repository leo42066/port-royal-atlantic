shader_type spatial;
#include "res://shaders/rain_surface.gdshaderinc"
global uniform vec2 voyage_deck_film;
uniform sampler2D grain : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 timber : source_color=vec4(1.);
uniform float rough=.78;
uniform float metal=0.;
uniform float normal_strength=0.;
uniform bool after_cabin=false;
varying vec3 board;
varying float up;
void vertex(){
	board=VERTEX;
	up=NORMAL.y;
}
void fragment(){
	vec3 color=texture(grain,UV).rgb*timber.rgb;
	float open=after_cabin && board.z>=4.99 && board.y<3.8 ? 0. : 1.;
	float facing=smoothstep(.1,.88,up)*open;
	float wet=voyage_deck_film.y*facing;
	float pattern=ground_noise(board.xz*vec2(4.3,.85));
	float film=wet*(.51+.49*smoothstep(.18,.73,pattern));
	float pooling=smoothstep(.46,.95,wet)*smoothstep(.38,.74,pattern)*facing;
	ALBEDO=color*mix(1.,.49,film);
	ROUGHNESS=mix(rough,mix(.29,.14,pooling),film);
	METALLIC=metal;
	SPECULAR=mix(.48,.56,wet);
	NORMAL_MAP=texture(pores,UV).rgb;
	NORMAL_MAP_DEPTH=normal_strength*(1.-.53*film);
	if(wet>.13 && voyage_deck_film.x>.05){
		vec2 ripple=rain_slopes(board.xz,voyage_deck_film.x,length(VERTEX))*(.12+.53*pooling)*wet;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(ripple.x,0.,ripple.y));
	}
}
