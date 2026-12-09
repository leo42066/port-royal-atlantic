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
void fragment(){
	vec2 p=center+(uv_chart-.5)*span;
	float d=-floor_height(p);
	float width=max(.001,fwidth(d));
	float slope=clamp((dFdx(d)+dFdy(d))/max(.001,length(fwidth(p))),-.4,.4);
	vec3 land=mix(vec3(.78,.66,.42),vec3(.27,.36,.24),smoothstep(0.,4.,-d));
	land=mix(land,vec3(.16,.27,.22),smoothstep(4.,42.,-d));
	land*=1.+slope*.65;
	vec3 sea=mix(vec3(.14,.58,.55),vec3(.045,.31,.39),smoothstep(.6,6.,d));
	sea=mix(sea,vec3(.026,.125,.22),smoothstep(5.,22.,d));
	sea=mix(sea,vec3(.016,.077,.16),smoothstep(24.,120.,d));
	float lines=max(max(line_at(d,width,2.),line_at(d,width,5.)),max(line_at(d,width,10.),line_at(d,width,20.)));
	sea=mix(sea,vec3(.44,.83,.78),.48*lines);
	float hatch=step(.53,fract((FRAGCOORD.x+FRAGCOORD.y)/10.));
	if(d<=.60)sea=mix(vec3(.68,.30,.19),vec3(1.,.70,.34),hatch*.78);
	else if(d<2.)sea=mix(sea,vec3(.87,.93,.69),.22*hatch);
	vec3 c=d>0.?sea:land;
	c=mix(c,vec3(.99,.85,.59),.83*line_at(d,width,0.));
	COLOR=vec4(c,1.);
}
