shader_type sky;

uniform sampler2D columns : filter_linear, repeat_disable;
uniform vec3 sun_dir=vec3(0.2,0.65,-0.73);
uniform vec3 moon_dir=vec3(-0.3,-0.8,0.5);
uniform mat3 world_to_equator;
#include "res://addons/atmosphere_forge/render/night_sky.gdshaderinc"
uniform float altitude_km=0.01;
uniform float aerosol=1.0;
uniform float sky_gain=1.0;
uniform float storm_envelope=1.;
uniform float maritime_sunset=0.0;
uniform sampler2D radiance_shape : filter_linear,repeat_disable;
uniform vec2 cloud_origin;
uniform vec3 solar_color;
uniform float cloud_base;
uniform float cloud_fraction=0.4;
uniform bool host_sky=false;
uniform bool fallback_clouds=false;
uniform vec4 cell_shape;
uniform vec2 cell_energy;
uniform vec4 flash_lobe;
uniform float auroral_pole=1.;
uniform vec3 night_event=vec3(-1.,0.,0.);
uniform float lunar_flux=0.;
uniform float port_glow=0.;
const float R=6371.0;
const vec3 BR=vec3(.0058,.0135,.0331);
const vec3 BO=vec3(.00065,.00188,.000085);
float upper(float r,float mu){
	return -r*mu+sqrt(max(0.,r*r*mu*mu+(6471.-r)*(6471.+r)));
}
float ground_mu(float r){return -sqrt(max(0.,1.-R*R/(r*r)));}
vec3 solar_trans(float r,float mu,vec3 bm){
	float h=max(0.,r-R);
	vec2 uv=vec2((clamp(mu,-1.,1.)*.5+.5)*255.+.5,sqrt(clamp(h/100.,0.,1.))*95.+.5)/vec2(256.,96.);
	vec3 od=exp(texture(columns,uv).rgb*7.378384)-1.;
	return exp(-BR*od.x-bm*od.y-BO*od.z)*smoothstep(ground_mu(r)-.0047,ground_mu(r)+.0047,mu);
}
float atlas(vec3 p){
	vec3 uv=fract(p)*48.;float z=floor(uv.z),next=mod(z+1.,48.);
	vec2 texel=clamp(uv.xy,vec2(.5),vec2(47.5));
	vec2 a=(vec2(mod(z,8.),floor(z/8.))*48.+texel)/vec2(384.,288.);
	vec2 b=(vec2(mod(next,8.),floor(next/8.))*48.+texel)/vec2(384.,288.);
	return mix(texture(radiance_shape,a).r,texture(radiance_shape,b).r,fract(uv.z));
}
void sky(){
	vec3 rd=normalize(EYEDIR);
	float r0=R+clamp(altitude_km,.002,80.);
	float mu=rd.y;
	float distance_km=upper(r0,mu);
	if(mu<ground_mu(r0)){distance_km=min(distance_km,-r0*mu-sqrt(max(0.,r0*r0*mu*mu-(r0-R)*(r0+R))));}
	vec3 bm=vec3(.0039)*aerosol;
	vec3 tr=vec3(1.);
	vec3 light=vec3(0.);
	float angle=dot(rd,sun_dir);
	float phase_r=.059683*(1.+angle*angle);
	float phase_m=.07958*(1.-.76*.76)/pow(max(.035,1.+.76*.76-1.52*angle),1.5);
	// When the complete view ray is inside Earth's night shadow, its only
	// contribution is extinction. Reuse the integrated optical-column table.
	bool deep_night=mu>.03 && sun_dir.y<-.25-distance_km/r0;
	if(deep_night)tr=solar_trans(r0,mu,bm);
	else for(int i=0;i<20;i++){
		float a=float(i)/20.;float b=float(i+1)/20.;
		float ds=distance_km*(b*b-a*a);
		float s=distance_km*.5*(a*a+b*b);
		vec3 xyz=vec3(0.,r0,0.)+rd*s;
		float radius=length(xyz);
		float h=max(0.,radius-R);
		float dr=exp(-h/8.);float dm=exp(-h/1.2);
		vec3 ext=BR*dr+bm*dm+BO*max(0.,1.-abs(h-25.)/15.);
		float sm=dot(xyz/radius,sun_dir);
		vec3 tl=solar_trans(radius,sm,bm);
		float indirect=.105*smoothstep(-.23,.26,sm)*exp(-h/45.);
		vec3 source=tl*(BR*dr*phase_r+bm*dm*phase_m*.9)+indirect*BR*dr*vec3(.48,.68,1.);
		vec3 step_tr=exp(-ext*ds);
		light+=tr*source*(1.-step_tr)/max(ext,vec3(.000001));
		tr*=step_tr;
	}
	vec3 color=light*15.;
	float disc=smoothstep(cos(.0053),cos(.0042),angle);
	color+=tr*disc*22.*smoothstep(ground_mu(r0)-.005,ground_mu(r0)+.005,mu);
	float pixel_angle=max(length(dFdx(rd)),length(dFdy(rd)));
	float md=dot(rd,moon_dir);
	color+=tr*lunar_disc(rd,moon_dir,sun_dir,pixel_angle)*smoothstep(ground_mu(r0)-.001,ground_mu(r0)+.001,mu);
	float night=1.-smoothstep(-.22,-.055,sun_dir.y);
	vec3 eq=normalize(world_to_equator*rd);
	float dark=night*exp(-3.1*lunar_flux-4.2*port_glow)*smoothstep(.002,.14,mu);
	if(night>.001 && mu>0. && (md<=0. || length(cross(rd,moon_dir))>lunar_sine_radius)){
		color+=tr*dark*(catalogue_light(eq,pixel_angle)+diffuse_galaxy(eq,pixel_angle)+vec3(.0004,.00062,.00086));
	}
	if(host_sky && night>.001){
		color+=port_glow*vec3(.021,.015,.011)*night*exp(-max(0.,mu)*5.);
		if(night_event.x>=0. && night_event.x<.65){
			float clock=night_event.x/.65;
			vec3 a=normalize(vec3(.2,.45,-1.)),b=normalize(vec3(-.25,.18,-1.));
			vec3 v=b-a;
			float along=clamp(dot(rd-a,v)/dot(v,v),max(0.,clock-.24),clock);
			float d=length(rd-normalize(a+along*v));
			color+=dark*exp(-d*830.)*(1.-clock)*vec3(.67,.76,.95);
			if(night_event.z>.5){
				vec3 r2=normalize(rd+vec3(.22,-.04,.05));
				float s2=clamp(dot(r2-a,v)/dot(v,v),max(0.,clock-.18),clock);
				color+=dark*.72*exp(-length(r2-normalize(a+s2*v))*700.)*(1.-clock);
			}
		}
		if(night_event.y>0.)color+=tr*dark*night_event.y*polar_curtains(vec3(rd.x,rd.y,rd.z*auroral_pole),curtain_clock);
	}
	if(AT_CUBEMAP_PASS || fallback_clouds){
		if(rd.y>.012 && cloud_fraction>.05){
			float trans=1.;
			for(int i=0;i<7;i++){
				float h=cloud_base+float(i)*.31;
				float t=(h-altitude_km)/rd.y;
				if(t>0. && t<80.){
					vec2 pos=cloud_origin+rd.xz*t;
					float n=atlas(vec3(pos.x,h,pos.y)*.112);
					float den=max(0.,(n-mix(.86,.30,cloud_fraction))*2.7);
					trans*=exp(-den*.72/max(.10,rd.y));
				}
			}
			vec3 scatter=(solar_color*.57+vec3(.12,.17,.23))*smoothstep(-.12,.23,sun_dir.y)+.001;
			color=mix(scatter,color,trans);
		}
	}
	if(host_sky && fallback_clouds && rd.y>-.008 && cell_energy.x>0.){
		vec2 line=rd.xz/max(.024,rd.y);
		float base=length((line*1.2-cell_shape.xy)/max(cell_shape.zw,vec2(.1)));
		float tower=length((line*4.8-cell_shape.xy)/max(cell_shape.zw,vec2(.1)));
		float rag=atlas(vec3(line*.054,.37));
		float coverage=(1.-smoothstep(.62,1.25,min(base,tower)+.29*(rag-.5)))*cell_energy.x;
		vec3 bank=(.17+.55*rag)*mix(vec3(.012,.015,.025),vec3(.47,.53,.60),smoothstep(-.12,.29,sun_dir.y));
		color=mix(color,bank,coverage*.94);
		float rain=cell_energy.y*(1.-smoothstep(.55,1.16,length((line*.38-cell_shape.xy)/max(cell_shape.zw,vec2(.1)))));
		color=mix(color,bank*.78,rain*cell_energy.x*.62);
		color+=flash_lobe.w*pow(max(0.,dot(rd,flash_lobe.xyz)),34.)*coverage*vec3(.70,.73,.82);
	}
	// Forward-scattered low sunlight is filtered again by the humid boundary
	// layer. The angular term leaves the anti-solar sky blue at the same time.
	float near_horizon=(1.-smoothstep(.035,.23,sun_dir.y))*smoothstep(-.085,-.008,sun_dir.y);
	float facing=pow(max(0.,angle),2.5);
	float airmass=1./max(.035,sun_dir.y+.040);
	vec3 boundary_trans=exp(-vec3(.003,.038,.099)*airmass);
	float marine=storm_envelope*min(1.,maritime_sunset)*near_horizon*facing;
	if(maritime_sunset>1.5){
		float low=smoothstep(-.035,.04,sun_dir.y)*(1.-smoothstep(.17,.35,sun_dir.y));
		vec3 warm_trans=exp(-vec3(.33,1.12,2.04)*max(.0,.55+.45*facing));
		low*=storm_envelope;
		color=mix(color,color*warm_trans,low);
		color+=vec3(.105,.036,.008)*pow(max(0.,angle),10.)*low*exp(-abs(rd.y-sun_dir.y)*4.);
	}
	vec3 aureole=vec3(1.05,.205,.022)*exp(-abs(rd.y-sun_dir.y)*5.)*pow(max(.0,angle),8.);
	color=mix(color,color*boundary_trans+aureole,marine);
	COLOR=max(vec3(0.),color*sky_gain);
}
