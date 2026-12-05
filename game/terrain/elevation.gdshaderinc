uniform sampler2D globe:filter_linear,repeat_disable;
uniform sampler2D town_patch:filter_linear,repeat_disable;
uniform vec2 town_location;
vec2 global_cell(vec2 p){
 return vec2(mod(p.x+207684.,720000.),p.y+270540.)/96.;
}
uniform sampler2D atlantic_field : filter_linear,repeat_disable;
uniform sampler2D fort_field : filter_linear,repeat_disable;
uniform vec2 atlas_origin;
uniform vec2 page_origin;
uniform vec2 atlas_cells;
uniform sampler2D coast_page : filter_linear,repeat_disable;
float grid_tri(sampler2D tex, vec2 p){
	ivec2 maximum=textureSize(tex,0)-ivec2(1);
	vec2 q=clamp(p,vec2(0.),vec2(maximum));
	ivec2 i=min(ivec2(floor(q)),maximum-ivec2(1)); vec2 f=q-vec2(i);
	float b=texelFetch(tex,i+ivec2(1,0),0).r, c=texelFetch(tex,i+ivec2(0,1),0).r;
	if(f.x+f.y<=1.){
		float a=texelFetch(tex,i,0).r;
		return a+(b-a)*f.x+(c-a)*f.y;
	}
	float d=texelFetch(tex,i+ivec2(1),0).r;
	return d+(c-d)*(1.-f.x)+(b-d)*(1.-f.y);
}
float natural_elevation(vec2 p){
	vec2 offset=(p-town_location)/12.;
	if(max(abs(offset.x),abs(offset.y))<64.)return grid_tri(town_patch,offset+64.);
	if(any(lessThan(p,atlas_origin))||any(greaterThan(p,atlas_origin+atlas_cells*12.)))return grid_tri(globe,global_cell(p));
	vec2 local=p+vec2(4476.,4416.);
	float edge=min(min(local.x,local.y),3072.-max(local.x,local.y));
	if(edge>=96.)return grid_tri(fort_field,local/3.);
	vec2 point=clamp(p,atlas_origin,atlas_origin+atlas_cells*12.);
	vec2 relative=(point-page_origin)/12.;
	float margin=min(min(relative.x,relative.y),1536.-max(relative.x,relative.y));
	float h;
	if(margin>=16.)h=grid_tri(coast_page,relative);
	else{
		h=grid_tri(atlantic_field,(point-atlas_origin)/48.);
		if(margin>0.)h=mix(h,grid_tri(coast_page,relative),smoothstep(0.,16.,margin));
	}
	if(edge<=0.)return h;
	return mix(h,grid_tri(fort_field,local/3.),smoothstep(0.,96.,edge));
}

float original_normal(vec2 p){
	vec2 offset=(p-town_location)/12.;
	if(max(abs(offset.x),abs(offset.y))<64.)return textureLod(town_patch,(offset+64.5)/129.,0.).r;
	if(any(lessThan(p,atlas_origin))||any(greaterThan(p,atlas_origin+atlas_cells*12.)))return textureLod(globe,(global_cell(p)+.5)/vec2(7501.,5251.),0.).r;
	vec2 local=(p+vec2(4476.,4416.))/3.;
	float near_edge=min(min(local.x,local.y),1024.-max(local.x,local.y));
	if(near_edge>=32.)return textureLod(fort_field,(local+.5)/1025.,0.).r;
	vec2 point=clamp(p,atlas_origin,atlas_origin+atlas_cells*12.);
	vec2 q=(point-page_origin)/12.;
	float margin=min(min(q.x,q.y),1536.-max(q.x,q.y));
	float h=margin>=0.?textureLod(coast_page,(q+.5)/1537.,0.).r:textureLod(atlantic_field,((point-atlas_origin)/48.+.5)/vec2(textureSize(atlantic_field,0)),0.).r;
	if(near_edge<=0.)return h;
	return mix(h,textureLod(fort_field,(local+.5)/1025.,0.).r,smoothstep(0.,32.,near_edge));
}

uniform sampler2D district_grade:filter_linear,repeat_disable;
uniform vec4 district_frame;
uniform float district_pier=-1.;
float staged_ground(vec2 p,float source){
	if(district_pier<0.)return source;
	vec2 q=p-district_frame.xy;
	float d=-dot(q,district_frame.zw)-district_pier;
	float v=abs(dot(q,vec2(-district_frame.w,district_frame.z)));
	float w=smoothstep(4.,11.,d)*(1.-smoothstep(207.,255.,d))*(1.-smoothstep(187.,234.,v));
	if(w<0.0001)return source;
	float z=dot(q,vec2(-district_frame.w,district_frame.z));
	return mix(source,textureLod(district_grade,(vec2(d,z+240.)*.5+.5)/vec2(129.,241.),0.).r,w);
}
float terrain_elevation(vec2 p){return staged_ground(p,natural_elevation(p));}
float normal_elevation(vec2 p){return staged_ground(p,original_normal(p));}
