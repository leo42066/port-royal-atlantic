uniform sampler2D passage_habitat : filter_linear,repeat_disable;
uniform sampler2D passage_gardens : filter_linear,repeat_disable;
uniform vec4 passage_frame;
uniform sampler2D passage_lanes : filter_linear,repeat_disable;
uniform sampler2D passage_setts : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
void passage_ground(vec3 world, inout vec3 colour){
	vec2 uv=(world.xz-vec2(-4470.,-4410.))/3072.;
	if(any(lessThan(uv,vec2(0.)))||any(greaterThanEqual(uv,vec2(1.))))return;
	vec3 field=texture(passage_habitat,uv).rgb;
	if(field.r<.006)return;
	vec2 q=world.xz-passage_frame.xy;
	vec2 town=vec2(dot(q,passage_frame.zw),dot(q,vec2(-passage_frame.w,passage_frame.z)));
	vec2 garden_uv=(town+vec2(340.,550.))/vec2(420.,720.);
	vec3 garden=vec3(0.);
	if(all(greaterThanEqual(garden_uv,vec2(0.)))&&all(lessThan(garden_uv,vec2(1.))))garden=texture(passage_gardens,garden_uv).rgb;
	vec3 litter=texture(royal_litter,world.xz*.52).rgb;
	float grit=dot(litter,vec3(.28,.54,.18));
	vec3 turf=texture(royal_turf,world.xz*.62).rgb;
	float macro=sin(world.x*.071+sin(world.z*.092)*1.8)*.5+.5;
	float wet=clamp((1.-smoothstep(.18,2.45,world.y))*(.32+.64*field.b)+field.g*.46,0.,1.);
	vec3 silt=mix(vec3(.088,.069,.042),vec3(.24,.192,.124),clamp(grit*1.65+macro*.17,0.,1.));
	vec3 loam=mix(vec3(.13,.102,.064),litter*vec3(.69,.64,.49),.61);
	vec3 dry=mix(colour*vec3(.82,.78,.67),loam,.22+.40*field.b);
	vec3 cover=mix(dry,silt,wet);
	float grass=smoothstep(.52,.84,field.b)*smoothstep(1.0,3.2,world.y);
	vec3 drygrass=mix(vec3(dot(turf,vec3(.3,.5,.2))),turf,.54)*vec3(.60,.70,.41);
	cover=mix(cover,mix(loam,drygrass,.52),grass*.72);
	float yard=garden.b*smoothstep(.025,.23,garden.r);
	float leafbed=clamp(.68*garden.g+.24*field.b+.08*macro,0.,1.);
	vec3 understory=mix(vec3(.075,.093,.038),vec3(.19,.224,.108),clamp(dot(turf,vec3(.3,.51,.19))*1.5+grit*.48,0.,1.));
	vec3 yard_soil=mix(loam,understory,smoothstep(.12,.76,leafbed)*.89);
	cover=mix(cover,yard_soil,yard*.97);
	colour=mix(colour,cover,field.r*(.80+.17*wet));
	if(garden.b>.012){
		vec2 lane=texture(passage_lanes,garden_uv).rg;
		float mottling=clamp((grit-.27)*.34+.05*sin(1.26*town.x+.74*town.y),-.10,.10);
		float earth=smoothstep(.025,.965,lane.r+mottling);
		float cobbles=smoothstep(.055,.94,lane.g+mottling*.8);
		vec3 track=mix(vec3(.195,.172,.135),vec3(.33,.292,.218),clamp(grit*1.2+macro*.24,0.,1.));
		vec3 stone=texture(passage_setts,town*.42).rgb*vec3(.73,.71,.63);
		colour=mix(colour,mix(track,stone,cobbles),max(earth,cobbles));
	}
}
