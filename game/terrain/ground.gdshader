shader_type spatial;
global uniform vec3 chart_origin;
#include "res://terrain/elevation.gdshaderinc"
uniform sampler2D shore_layers : filter_linear,repeat_disable;
uniform sampler2D sand : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D gravel : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D gravel_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D royal_litter : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D royal_turf : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D royal_cover : filter_linear,repeat_disable;
uniform vec2 royal_axis;
uniform bool town_has_streets=false;
uniform vec4 street_bounds;
uniform vec4 street_frame;
uniform sampler2D town_streets : filter_linear_mipmap, repeat_disable;
uniform sampler2D cover_map : filter_linear,repeat_disable;
uniform sampler2D region_palette : filter_linear,repeat_disable;
#include "res://art/passage/ground.gdshaderinc"
#include "res://shaders/rain_surface.gdshaderinc"
varying vec3 ground_position;
varying vec3 geom_up;
#include "res://terrain/curvature.gdshaderinc"
void vertex(){
	vec2 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz+chart_origin.xz;
	float h=terrain_elevation(p);
	float step_size=3.+9.*smoothstep(1000.,2350.,length(p+vec2(2940.,2880.)));
	vec2 d=vec2(step_size,0.);
	float dx=normal_elevation(p+d)-normal_elevation(p-d);
	float dz=normal_elevation(p+d.yx)-normal_elevation(p-d.yx);
	geom_up=normalize(vec3(-dx,step_size*2.,-dz));
	VERTEX.y+=h-coastal_drop(CAMERA_POSITION_WORLD+chart_origin,p);
	NORMAL=geom_up;
	ground_position=vec3(p.x,VERTEX.y,p.y)-chart_origin;
}
void fragment(){
	vec3 p=ground_position+chart_origin;vec2 q=p.xz;vec3 up=normalize(geom_up);
	float field=.68*ground_noise(q*.028)+.32*ground_noise(q*.083);
	float coarse=ground_noise(q*.0063);
	float escarpment=smoothstep(.15,.5,1.-up.y);
	float gravel_line=smoothstep(1.45,3.5,p.y+field*1.4+coarse*1.7);
	float soil=smoothstep(2.65,6.9,p.y+(field-.5)*4.+coarse*1.4);
	float tidal=1.-smoothstep(.03,.87,p.y+field*.41-.2);
	// Keep tiled texture derivatives near the player. Preserve world phase when recentering.
	vec2 detail=ground_position.xz;
	vec2 base=chart_origin.xz;
	mat2 turn=mat2(vec2(.798,.603),vec2(-.603,.798));
	vec2 alternate=turn*detail;
	vec2 altbase=turn*base;
	vec3 s=mix(texture(sand,detail*.29+fract(base*.29)).rgb,texture(sand,alternate*.231+fract(altbase*.231+17.9)).rgb,smoothstep(.23,.76,field));

	vec3 grit=mix(texture(gravel,detail*.38+fract(base*.38)).rgb,texture(gravel,alternate*.311+fract(altbase*.311+37.2)).rgb,smoothstep(.26,.74,coarse));
	float quartz=dot(grit,vec3(.29,.56,.15));
	grit=mix(grit,vec3(quartz),.26);
	vec3 litter=texture(royal_litter,detail*.42+fract(base*.42)).rgb;
	vec3 turf=texture(royal_turf,detail*.36+fract(base*.36)).rgb;
	vec3 stone=texture(rock,vec2(dot(detail,vec2(.81,.58)),p.y+detail.y*.14)*.21+fract(vec2(dot(base,vec2(.81,.58)),base.y*.14)*.21)).rgb;
	vec3 beach=mix(s*vec3(.91,.87,.81),grit*vec3(.85,.80,.70),gravel_line*(.26+.67*field));
	beach*=mix(1.,.59,tidal);
	vec3 upper=mix(litter*vec3(.76,.70,.58),turf*vec3(.66,.75,.56),smoothstep(.21,.77,.55*coarse+.45*field));
	ALBEDO=mix(mix(beach,upper,soil),stone,escarpment*.94)*mix(.88,1.10,coarse);
	vec3 region=texture(region_palette,(q-atlas_origin)/(vec2(5603.,6818.)*12.)).rgb;
	vec3 land_cover=texture(cover_map,global_cell(q)/vec2(7500.,5250.)).rgb;
	float far_chart=float(any(lessThan(q,atlas_origin))||any(greaterThan(q,atlas_origin+atlas_cells*12.)));
	region=mix(region,vec3(land_cover.r,0.,land_cover.b),far_chart);
	vec3 dry_sand=mix(grit*vec3(.88,.72,.48),stone*.83,.16+.22*coarse);
	float inland=smoothstep(2.1,6.4,p.y);
	float seep=region.g*(1.-smoothstep(1.4,5.5,p.y))*smoothstep(-.1,.9,p.y);
	ALBEDO=mix(ALBEDO,dry_sand,region.r*(.3+.50*inland)*(1.-escarpment));
	ALBEDO=mix(ALBEDO,mix(litter*vec3(.52,.50,.36),grit*vec3(.54,.49,.40),field),seep*.72);
	ALBEDO=mix(ALBEDO,vec3(.72,.79,.85)*(.82+.18*coarse),far_chart*land_cover.g*smoothstep(.1,1.3,p.y));
	float highland=smoothstep(32.,200.,p.y)*region.b;
	float canopy_break=ground_noise(q*.00094+vec2(9.2,14.6));
	ALBEDO*=mix(vec3(1.),mix(vec3(.53,.66,.54),vec3(.82,.89,.73),canopy_break),highland*(1.-escarpment));
	vec2 town=vec2(dot(q,royal_axis),dot(q,vec2(-royal_axis.y,royal_axis.x)));
	vec2 garden_uv=(town+vec2(550.,425.))/vec2(600.,850.);
	if(all(greaterThanEqual(garden_uv,vec2(0.)))&&all(lessThanEqual(garden_uv,vec2(1.)))){
		vec3 cover=texture(royal_cover,garden_uv).rgb;
		vec3 bed=mix(litter*vec3(.79,.70,.60),turf*vec3(.64,.72,.53),smoothstep(.10,.84,cover.g));
		ALBEDO=mix(ALBEDO,bed*mix(.74,1.11,cover.b),smoothstep(.09,.86,cover.r)*.94);
	}
	passage_ground(p,ALBEDO);
	float shore=smoothstep(.62,2.7,p.y)*(1.-smoothstep(3.1,6.,p.y));
	float pockets=smoothstep(.34,.75,field*.72+coarse*.28);
	ALBEDO=mix(ALBEDO,grit*vec3(.67,.59,.48),shore*pockets*.34);
	vec2 patch_uv=((q+vec2(4476.,4416.))/3.+.5)/1025.;
	if(all(greaterThan(patch_uv,vec2(0.)))&&all(lessThan(patch_uv,vec2(1.)))){
		vec4 layers=texture(shore_layers,patch_uv);
		vec3 moist=mix(grit*vec3(.48,.39,.30),litter*vec3(.53,.48,.40),.43);
		vec3 compacted=mix(grit*vec3(.71,.59,.44),litter*vec3(.71,.64,.47),.65);
		ALBEDO=mix(ALBEDO,moist,layers.a*layers.r*.78);
		ALBEDO=mix(ALBEDO,compacted,layers.a*layers.g*.88);
		ALBEDO=mix(ALBEDO,grit*vec3(.61,.51,.40),layers.a*layers.b*.70);
	}
	if(town_has_streets){
		vec2 offset=detail+(base-street_frame.xy);
		vec2 local=vec2(dot(offset,street_frame.zw),dot(offset,vec2(-street_frame.w,street_frame.z)));
		vec2 uv=(local-street_bounds.xy)/street_bounds.zw;
		if(all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)))){
			vec2 lane=texture(town_streets,uv).rg;
			vec3 earth=mix(grit*vec3(.81,.66,.49),litter*vec3(.66,.54,.41),.31+.23*field);
			vec3 setts=texture(passage_setts,local*.42).rgb*vec3(.91,.84,.72);
			ALBEDO=mix(ALBEDO,earth,smoothstep(.04,.95,lane.g)*.97);
			ALBEDO=mix(ALBEDO,setts,smoothstep(.05,.92,lane.r));
		}
	}
	ROUGHNESS=mix(.87,.53,tidal);SPECULAR=.28;
	vec2 relief=(texture(gravel_normal,detail*.38+fract(base*.38)).rg*2.-1.)*.17*gravel_line;
	NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(up+vec3(relief.x,0.,-relief.y)));
	wet_ground(p,up,mix(.29,.40,soil),(CAMERA_POSITION_WORLD+chart_origin),mat3(VIEW_MATRIX),ALBEDO,ROUGHNESS,SPECULAR,NORMAL);
}
