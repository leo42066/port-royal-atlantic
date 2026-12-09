shader_type canvas_item;
render_mode unshaded;
// The same four half-float samples and diagonal as HeightField.sample_tri.
// Charts do not use bilinear interpolation across the two terrain triangles.
uniform sampler2D globe:filter_nearest,repeat_disable;
uniform sampler2D coast:filter_nearest,repeat_disable;
uniform sampler2D passage:filter_nearest,repeat_disable;
uniform sampler2D ports:filter_nearest,repeat_disable;
uniform sampler2D grades:filter_nearest,repeat_disable;
uniform vec4 atlas_rect;
uniform vec4 world;
uniform vec2 center;
uniform vec2 span;
uniform vec2 paper;
varying vec2 uv_chart;
void vertex(){uv_chart=VERTEX/paper;}
uniform vec2 patch_origin;
uniform vec4 harbors[12];
uniform vec4 district[12];
uniform vec4 grade_info[12];
uniform int port_count;
uniform int district_count;
float triangle(sampler2D f,vec2 p,ivec2 dim,int offset){
	vec2 q=clamp(p,vec2(0.),vec2(dim-1));
	ivec2 at=min(ivec2(floor(q)),dim-2);
	vec2 st=q-vec2(at);at.y+=offset;
	float b=texelFetch(f,at+ivec2(1,0),0).r;
	float c=texelFetch(f,at+ivec2(0,1),0).r;
	if(st.x+st.y<=1.){
		float a=texelFetch(f,at,0).r;
		return a+(b-a)*st.x+(c-a)*st.y;
	}
	float d=texelFetch(f,at+ivec2(1),0).r;
	return d+(c-d)*(1.-st.x)+(b-d)*(1.-st.y);
}
float field(vec2 p){
	int nearest=-1;
	float dist=769.;
	for(int k=0;k<port_count;k++){
		vec2 v=abs(p-harbors[k].xy);
		float r=max(v.x,v.y);
		if(r<dist){dist=r;nearest=k;}
	}
	if(nearest>=0){
		vec4 h=harbors[nearest];
		return triangle(ports,(p-h.xy)/12.+64.,ivec2(129),int(h.z));
	}
	if(p.x<world.x||p.x>=world.x+world.z) p.x=world.x+mod(p.x-world.x,world.z);
	if(any(lessThan(p,atlas_rect.xy))||any(greaterThanEqual(p,atlas_rect.xy+atlas_rect.zw)))
		return triangle(globe,(p-world.xy)/96.,textureSize(globe,0),0);
	vec2 rel=p+vec2(4476.,4416.);
	float edge=min(min(rel.x,rel.y),3072.-max(rel.x,rel.y));
	if(edge>=96.)return triangle(passage,rel/3.,ivec2(1025),0);
	float h=triangle(coast,(p-patch_origin)/12.,textureSize(coast,0),0);
	if(edge>0.)h=mix(h,triangle(passage,rel/3.,ivec2(1025),0),smoothstep(0.,96.,edge));
	return h;
}
float floor_height(vec2 p){
	float h=field(p);
	for(int i=0;i<district_count;i++){
		vec4 a=district[i];
		vec2 r=p-a.xy;
		float u=-dot(r,a.zw)-grade_info[i].x;
		float v=dot(r,vec2(-a.w,a.z));
		float w=smoothstep(4.,11.,u)*(1.-smoothstep(207.,255.,u))*(1.-smoothstep(187.,234.,abs(v)));
		if(w>0.)return mix(h,triangle(grades,vec2(u*.5,120.+v*.5),ivec2(129,241),int(grade_info[i].y)),w);
	}
	return h;
}
float line_at(float d,float step_size,float level){
	return 1.-smoothstep(step_size*.28,step_size*1.7,abs(d-level));
}
uniform bool distant=false;
uniform sampler2D horizon:filter_linear,repeat_disable;
uniform sampler2D cover:filter_linear,repeat_disable;
float regional_height(vec2 p){
	p.x=world.x+mod(p.x-world.x,world.z);
	vec2 local=(p-atlas_rect.xy)/atlas_rect.zw;
	if(all(greaterThanEqual(local,vec2(0.))) && all(lessThan(local,vec2(1.))))
		return texture(horizon,((p-atlas_rect.xy)/48.+.5)/vec2(textureSize(horizon,0))).r;
	return triangle(globe,(p-world.xy)/96.,textureSize(globe,0),0);
}
float hash21(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p){
	vec2 i=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),u.x),mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.)),u.x),u.y);
}
void fragment(){
	vec2 p=center+(uv_chart-.5)*span;
	float d=distant ? -regional_height(p) : -floor_height(p);
	float width=max(.001,fwidth(d));
	float pixel=max(.01,length(dFdx(p)));
	vec2 grad=vec2(dFdx(d),dFdy(d))/pixel;
	// Wider relief in the overview. Only colors are filtered, never the sounding.
	if(distant && d<0.){
		float r=pixel*2.15;
		vec2 gx=vec2(r,0.),gy=vec2(0.,r);
		vec2 ridge=vec2(regional_height(p-gx)-regional_height(p+gx),regional_height(p-gy)-regional_height(p+gy))/(2.*r);
		grad=mix(grad,ridge,.35);
	}
	float sun=dot(normalize(vec3(grad*(distant?8.5:3.1),1.)),normalize(vec3(-.58,-.72,.71)));
	vec2 uv=(p-world.xy)/world.zw;uv.x=fract(uv.x);
	vec3 biome=texture(cover,uv).rgb;
	vec2 q=p/max(.37,pixel*1.08);
	float n=grain(q*.68)*.47+grain(q*.185)*.31+grain(q*.036)*.22;
	float tooth=hash21(floor(q))-.5;
	float shade=clamp(.74+.52*sun+.65*(n-.5)+tooth*.18,.39,1.38);
	vec3 sand=vec3(.89,.75,.49);
	vec3 forest=mix(vec3(.064,.176,.099),vec3(.595,.586,.243),smoothstep(.24,.82,n));
	forest=mix(forest,vec3(.68,.53,.30),biome.r*.88);
	forest=mix(forest,vec3(.83,.87,.83),biome.g);
	vec3 land=mix(sand,forest,smoothstep(.08,distant?2.6:1.7,-d));
	land=mix(land,vec3(.45,.385,.277),.7*smoothstep(38.,145.,-d));
	land=mix(land,vec3(.835,.81,.718),smoothstep(245.,545.,-d)*.68);
	float canopy=grain(q*.29+vec2(8.,19.));
	float fringe=grain(q*.29+vec2(7.68,18.67));
	land*=shade+.39*(canopy-fringe)*smoothstep(.8,4.,-d);
	land=mix(land,vec3(.16,.12,.06),.31*line_at(d,width,-.43));
	vec3 sea=mix(vec3(.51,.94,.79),vec3(.012,.588,.566),smoothstep(.5,5.,d));
	sea=mix(sea,vec3(.004,.225,.365),smoothstep(3.2,12.,d));
	sea=mix(sea,vec3(.012,.093,.174),smoothstep(9.,27.,d));
	sea=mix(sea,vec3(.004,.052,.122),smoothstep(27.,135.,d));
	// The two relief grids use different floors offshore. Saturate distant
	// deep-water ink before that storage boundary, retaining true soundings.
	if(distant)sea=mix(sea,vec3(.009,.108,.177),smoothstep(5.5,13.5,d));
	float highlight=distant?1.-smoothstep(9.,13.5,d):1.;
	sea*=.98+.39*(n-.5)+tooth*.049+.14*(sun-.57)*highlight;
	float lines=max(max(line_at(d,width,2.),line_at(d,width,5.)),max(line_at(d,width,10.),line_at(d,width,20.)));
	if(!distant){
		float halo=max(max(line_at(d,width*2.1,2.),line_at(d,width*2.1,5.)),max(line_at(d,width*2.1,10.),line_at(d,width*2.1,20.)));
		sea=mix(sea,vec3(.005,.096,.16),halo*.51);
		sea=mix(sea,d<2.25?vec3(1.,.85,.55):vec3(.66,.958,.91),.88*lines);
	}else sea=mix(sea,vec3(.57,.90,.86),.198*lines*highlight);
	float hatch=step(.53,fract((FRAGCOORD.x+FRAGCOORD.y)/10.));
	if(!distant && d<=.60)sea=mix(vec3(.68,.30,.19),vec3(1.,.70,.34),hatch*.78);
	else if(!distant && d<2.)sea=mix(sea,vec3(.87,.93,.69),.22*hatch);
	vec3 c=d>0.?sea:land;
	c=mix(c,vec3(.99,.89,.67),.89*line_at(d,width*.83,0.));
	if(uv.y<0. || uv.y>1.) c=vec3(.016,.041,.078);
	COLOR=vec4(c,1.);
}
