layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) readonly buffer Settings {
	mat4 inv_proj;
	mat4 camera;
	mat4 prev_clip;
	vec4 sun;       // direction, daylight flux
	vec4 moon;      // direction, moon flux
	vec4 solar_rgb; // transmitted sunlight, cloud extinction
	vec4 ambient;   // diffuse sky colour, aerosol
	vec4 wind;      // integrated drift km, near wind m/s
	vec4 layers;    // base/thickness (km), secondary base/thickness
	vec4 quality;   // viewing steps, light steps, max km, history
	vec4 climate;   // genus, near fog, frame phase, offset revision
	vec4 flash;     // local km, intensity
	vec4 shadow;    // cache origin xz, width km, observer terrain elevation km
	vec4 origin;    // wrapped origin xz km, vertical offset km, weather scale
	vec4 shape;     // coverage offset, erosion, fog multiplier, humidity
	vec4 upper;     // secondary genus, cover, density, primary cover factor
	vec4 wind_delta;// displacement since previous frame km, low/high ratio
	vec4 channel_nodes[4]; // three connected luminous segments, local kilometres
	vec4 channel_meta;     // number of sampled centres, event kind, local precipitation
	vec4 storm; // absolute horizontal storm centre in km, isolated-volume flag
    vec4 receiver; // near width, strength, material mode, local fog datum (km)
    vec4 transition;
} s;
bool background=false;
vec4 layers(){
    return background?vec4(s.transition.yz,max(5.4,s.transition.y+s.transition.z+.48),1.05):s.layers;
}
vec4 storm(){
    return background?vec4(0.,0.,0.,s.transition.w):s.storm;
}
layout(set=0,binding=1) uniform sampler3D volume;
layout(set=0,binding=2) uniform sampler2D weather;
layout(set=0,binding=3) uniform sampler2D depth_tex;
layout(set=0,binding=4) uniform sampler2D blue;
layout(set=0,binding=10) uniform sampler3D cloud_families;
layout(set=0,binding=11) uniform sampler3D thunderhead;
vec3 camera_km(){return s.camera[3].xyz*.001;}
// Reconstruct directions before adding the camera translation. Subtracting
// two world positions at the near plane quantizes rays far from the origin.
vec3 camera_ray(vec2 uv){
	vec4 h=s.inv_proj*vec4(uv*2.-1.,1.,1.);
	return normalize(mat3(s.camera)*(h.xyz/h.w));
}
vec3 world_point(vec2 uv,float depth){
	vec4 v=s.inv_proj*vec4(uv*2.-1.,depth,1.);
	return (s.camera*vec4(v.xyz/v.w,1.)).xyz*.001;
}
vec4 field(vec2 xz){return textureLod(weather,((xz+s.origin.xy)*s.origin.w)/192.+vec2(.5/24.),0.);}
float hg(float cosine,float g){return (1.-g*g)/pow(max(.035,1.+g*g-2.*g*cosine),1.5);}
// The volume stores a signed water boundary in km and diffuse sky transmission.
vec3 thermal_uv(vec3 p,float h,int genus){
    vec2 g=p.xz+s.origin.xy-s.wind.xy*(1.+.075*layers().x);
    g=mat2(.91,.415,-.415,.91)*g;
    float period=genus==9?34.:(genus==3?14.:(genus==7?10.:22.));
    // A height-dependent shear and slow updraft change the crown profile as it drifts.
    float life=dot(s.wind.xy,vec2(.31,.19));
    g+=vec2(.78,-.36)*h*h+vec2(.33*sin(life),.22*sin(.71*life))*h;
    h=clamp(h*(1.+.071*sin(life+dot(g,vec2(.21,.16)))),0.,1.);
    vec2 warp=textureLod(volume,vec3(g.x*.015,.42,g.y*.015),0.).rg-.5;
    return vec3((g.x+warp.x*3.5)/period+.17,clamp(h,.002,.998),(g.y+warp.y*3.5)/period+.41);
}
float thermal_density(vec3 p,float h,int genus,float coverage,float convection,float erosion){
    vec3 uv=thermal_uv(p,h,genus);
    float boundary=textureLod(cloud_families,uv,0.).r*2.-.75;
    vec2 world=p.xz+s.origin.xy-s.wind.xy*(1.+.075*layers().x);
    vec3 q=vec3(world.x,p.y+s.origin.z,world.y);
    vec4 large=textureLod(volume,q*.134,0.);
    float regional=clamp((coverage-.54)*1.62+.45*(large.r-.50),-.70,.77);
    if(genus==9)regional+=.04+.16*convection;
    boundary+=regional;
    if(boundary<-.40)return 0.;
    vec3 entrainment=vec3(s.wind.x*.071,.18*sin(dot(s.wind.xy,vec2(.15,.11))),s.wind.y*.071);
    vec4 eddies=textureLod(volume,(q-entrainment)*.63+.16*large.gbr,0.);
    vec4 wisps=textureLod(volume,q*1.73+.24*eddies.rgb,0.);
    float clefts=textureLod(volume,q*.34+.27*large.grb,0.).g;
    float shift=(clefts-.48)*.32+(eddies.g-.47)*.42+(wisps.b-.48)*.18-erosion*(1.-eddies.b)*.24;
    float liquid=smoothstep(-.12,.24,boundary+shift);
    float water=mix(.64,1.43,clamp(.68*large.r+.73*eddies.r-.17,0.,1.));
    float base=smoothstep(.0,.050+.032*large.r,h);
    float top=1.-smoothstep(.931,1.,h);
    return liquid*base*top*water*smoothstep(.085,.42,coverage)*(genus==7?.52:1.25);
}
float density_layer(vec3 p,float base,float thick,int genus,float coverage,float conv,float erosion){
	float h=(p.y+s.origin.z-base)/thick;
	if(h<=0. || h>=1. || coverage<.09)return 0.;
	if(genus==0 || genus==3 || genus==7 || genus==9)
        return thermal_density(p,h,genus,coverage,conv,erosion);
        if(genus==5 || genus==6){
        vec2 w=p.xz+s.origin.xy-s.wind.xy*(1.+base*.075);
        vec2 flow=mat2(.91,-.415,.415,.91)*w;
        vec4 warp=textureLod(volume,vec3(flow.x*.027,h*.14,flow.y*.031),0.);
        flow.y+=2.3*warp.r+1.75*h*h;
        vec4 veil=textureLod(volume,vec3(flow.x*.055,h*.23,flow.y*.185),0.);
        float strands=textureLod(volume,vec3(flow.x*.14,flow.y*.88+.63*veil.r,h*.41),0.).r;
        float pad=veil.r+.14*warp.g+.22*strands-(.86-.33*coverage);
        float sheet=smoothstep(.02,.27,h)*(1.-smoothstep(.53,1.,h));
        return max(0.,pad)*sheet*(genus==6?.89:.53);
    }
vec2 xz=p.xz+s.origin.xy;
	float drift_scale=1.+.075*base;
	xz-=s.wind.xy*drift_scale;
	float g=float(genus);
	// Vertical shearing and broad domain warp break the shape lattice's axial symmetry.
	xz+=vec2(.23,-.12)*h*(1.+conv*3.);
	vec3 pos=vec3(xz.x,p.y+s.origin.z,xz.y);
	vec3 macro=textureLod(volume,vec3(xz*.009,g*.097+1.7),0.).rgb;
	pos.xz+=4.0*(macro.rg-.5);
	vec3 f=vec3(.104,.138,.112);
	float head=.94;
	float floor_shape=.08;
	float scale=1.;
	if(genus==1){f=vec3(.16,.11,.16);head=.83;}
	if(genus==2 || genus==4 || genus==8){f=vec3(.066,.14,.078);head=.93;floor_shape=.13;}
	vec4 n=textureLod(volume,pos*f+vec3(g*.271,.17,g*.101),0.);
	// A separate, rotated octave moves the cloud top and breaks periodic alignment.
	vec2 rot=mat2(.819,.574,-.574,.819)*pos.xz;
	vec4 m=textureLod(volume,vec3(rot.x*.038,h*.16,rot.y*.042)+vec3(.37,.53,.17),0.);
	float height_scale=(genus==2 || genus==4 || genus==8)?1.:clamp(.48+.78*m.r+.19*n.g,.48,1.14);
	float normalized_h=h/height_scale;
	float envelope=smoothstep(0.,floor_shape,h)*(1.-smoothstep(head-.25,1.,normalized_h));
	float threshold=mix(.79,.29,clamp(coverage,0.,1.));
	float body=(n.r+.16*(n.g-.48)+.38*(m.r-.52)+.36*(macro.r-.5)-threshold)*3.7;
	if(genus==2 || genus==4 || genus==8)body+=coverage*.09;
	if(body<-.035)return 0.;
	vec3 q=pos*vec3(.59,.55,.63)+n.g*.24;
	vec3 fine=textureLod(volume,q,0.).gba;
	float erosion_field=(.52*fine.x+.32*fine.y+.16*fine.z);
	float lace=textureLod(volume,vec3(rot.x,pos.y,rot.y)*1.64+fine*.18,0.).a;
	float structure=(erosion_field-.45)*.48+(lace-.48)*.17;
    if(genus==1 || genus==2 || genus==4 || genus==8){
        vec3 roll_pos=vec3(rot.x*.092,h*.49,rot.y*.22)+.25*macro.rgb;
        float cells=textureLod(volume,roll_pos,0.).g;
        body+=(cells-.50)*(.92-.44*coverage);
        structure+=(fine.y-.50)*.19;
    }
	return max(0.,(body+structure)*envelope-erosion*(1.-erosion_field)*(.55+.55*(1.-clamp(body,0.,1.))))*scale;
}
vec3 storm_local(vec3 p){
	vec2 h=p.xz+s.origin.xy-storm().xy-s.wind.xy*.38;
	return vec3(h.x,p.y+s.origin.z-layers().x,h.y);
}
vec3 storm_uv(vec3 local){
	return vec3(local.x/32.+.5,local.y/layers().y,local.z/18.+.5);
}
float storm_density(vec3 p){
	vec3 local=storm_local(p),uv=storm_uv(local);
	if(any(lessThan(uv,vec3(0.)))||any(greaterThan(uv,vec3(1.))))return 0.;
	float d=textureLod(thunderhead,uv,0.).r;
	if(d<.003)return 0.;
	float edge=4.*d*(1.-d);
	vec3 noise_pos=local*vec3(.81,1.11,.88)-vec3(s.wind.x,0.,s.wind.y)*.045;
	float rough=textureLod(volume,noise_pos,0.).b-.5;
	float small=textureLod(volume,noise_pos*2.61,0.).a-.5;
	float growth=s.wind_delta.w>.5?smoothstep(.025,.60,s.wind_delta.z):1.;
	return growth*max(0.,d + edge*(1.38*rough+.48*small)*(.48+s.shape.y)+s.shape.x*.27)*1.34;
}
// Fractus below the precipitating deck. Wind shear stretches the coarse
// rolls while the finer scales erode their sides and lift their bases.
float scud(vec3 p,float cover){
    float h=(p.y-layers().x)/layers().y;
    if(h<=0. || h>=1.)return 0.;
    vec2 wind_dir=normalize(s.wind.zw+vec2(.0001,0.));
    vec2 q=p.xz-s.wind.xy*1.045;
    vec2 axes=vec2(dot(q,wind_dir),dot(q,vec2(-wind_dir.y,wind_dir.x)));
    vec3 warp=textureLod(volume,vec3(axes*.061,.34),0.).rgb;
    vec3 w=vec3(axes.x*.25,axes.y*.44,h*.31)+vec3(.37,.15,.28);
    w.xy+=.48*(warp.rg-.5)+vec2(.045,-.014)*h;
    vec4 cell=textureLod(volume,w,0.);
    vec4 shred=textureLod(volume,w*3.57+.31*cell.grb,0.);
    vec4 fold=textureLod(volume,vec3(w.xy*2.36,h*.245)+.38*shred.rgb,0.);
    float roll=cell.r+.31*(cell.g-.5)+.34*(shred.g-.5)+.24*(warp.b-.50)+.30*(fold.r-.5);
    float mass=smoothstep(.35,.72,roll);
    float base=mix(.56,.035,mass)+.20*(shred.r-.5)+.18*(fold.g-.50);
    float cap=mix(.52,.995,mass);
    float envelope=smoothstep(base,base+.11,h)*(1.-smoothstep(cap-.22,cap,h));
    float cut=roll-mix(.65,.45,cover)+.10*(shred.a-.50);
    return max(0.,cut)*8.9*envelope;
}
float cloud(vec3 p){
	if(storm().z>.5)return storm_density(p);
	vec4 w=field(p.xz);
	float cov=clamp(w.r*s.upper.w+s.shape.x,0.,1.);
	float storminess=max(0.,-storm().w);
	float a=0.;
	if(storminess<.995)a=(1.-storminess)*density_layer(p,layers().x,layers().y,int((background?0.:s.climate.x)+.5),cov,w.b,s.shape.y);
	if(storminess>.005)a+=storminess*scud(p,cov);
	float upper_coverage=clamp(w.r*(.38+s.upper.y)+s.shape.x*.65,0.,1.);
	float b=0.;
	if(p.y+s.origin.z>layers().z && p.y+s.origin.z<layers().z+layers().w){
		float blend=clamp(-storm().w,0.,1.);
		if(blend<1.)b+=(1.-blend)*density_layer(p,layers().z,layers().w,int(s.upper.x+.5),upper_coverage,w.b,s.shape.y*.8);
		if(blend>0.)b+=blend*density_layer(p,layers().z,layers().w,2,upper_coverage,w.b,s.shape.y*.8);
	}
	return a+b*s.upper.z;
}
float solar_depth(vec3 p,int samples){
	if(storm().z>.5){
		float tau=0.;
		for(int j=0;j<12;j++){
			if(j>=samples)break;
			float a=float(j)/float(samples),b=float(j+1)/float(samples);
			float near=.016*(exp(a*6.75)-1.),far=.016*(exp(b*6.75)-1.);
			tau+=(far-near)*cloud(p+s.sun.xyz*mix(near,far,.48));
		}
		return tau*s.solar_rgb.w;
	}
    float optical=0.;
    float y=p.y+s.origin.z;
    float sun_y=max(.065,s.sun.y);
    for(int layer=0;layer<2;layer++){
        float base=layer==0?layers().x:layers().z, top=base+(layer==0?layers().y:layers().w);
        float begin=max(0.,(base-y)/sun_y),end=min(35.,(top-y)/sun_y);
        if(end<=begin)continue;
        int count=begin>.02?3:max(3,samples);
        for(int j=0;j<12;j++){
            if(j>=count)break;
            float a=float(j)/float(count),b=float(j+1)/float(count);
            float ds=(b*b-a*a)*(end-begin);
            optical+=cloud(p+s.sun.xyz*(begin+a*a*(end-begin)+.48*ds))*ds;
            if(optical*s.solar_rgb.w>13.)return optical*s.solar_rgb.w;
        }
    }
    return optical*s.solar_rgb.w;
}
