shader_type sky;
uniform sampler2D fair : source_color, filter_linear, repeat_enable;
uniform sampler2D storm : source_color, filter_linear, repeat_enable;
uniform bool volume_sky=false;
uniform float weather;
uniform vec2 front_dir=vec2(1.,0.);
uniform float bank_strength=0.;
uniform float daylight=1.;
uniform vec3 sun_dir=vec3(0.,1.,0.);
uniform vec3 flash_direction=vec3(0.,1.,0.);
uniform float lightning=0.;
void sky(){
 vec3 a=min(texture(fair,SKY_COORDS).rgb,vec3(1.15));
 vec3 b=min(texture(storm,SKY_COORDS).rgb,vec3(1.15));
 float bank=smoothstep(-.68,.86,dot(EYEDIR.xz,front_dir)-EYEDIR.y*.6);
 float blend=smoothstep(.01,.98,weather*(.42+1.03*bank)+.10*bank);
 blend=max(blend,.73*bank_strength*bank*(1.-smoothstep(.04,.36,EYEDIR.y)));
 blend=mix(blend,1.,smoothstep(.32,.69,weather)*.97);
 vec3 color=mix(a*.86,b*.43,blend)*mix(vec3(.19,.24,.36),vec3(1.),daylight);
 vec3 haze=mix(vec3(.49,.61,.70),vec3(.21,.26,.32),blend)*mix(.2,1.,daylight);
 color=mix(haze,color,smoothstep(-.012,.095,EYEDIR.y));
 if(volume_sky){
  vec3 zenith=mix(vec3(.085,.23,.49),vec3(.19,.24,.29),blend);
  vec3 clear_sky=mix(haze,zenith*mix(.05,1.,daylight),smoothstep(.02,.82,EYEDIR.y));
  color=mix(color,clear_sky,smoothstep(.012,.22,EYEDIR.y)*mix(.24,.82,weather));
 }
 float night=1.-smoothstep(.05,.58,daylight);
 float luminance=dot(color,vec3(.2126,.7152,.0722));
 vec3 moonlit=vec3(.008,.013,.024)+vec3(.13,.18,.27)*sqrt(max(0.,min(luminance,.90)));
 color=mix(color,moonlit,night*.92);
 float solar_dot=clamp(dot(EYEDIR,sun_dir),-1.,1.);
 float twilight=(1.-smoothstep(.0,.23,abs(sun_dir.y)))*smoothstep(-.13,-.015,sun_dir.y);
 float solar_glow=pow(max(0.,solar_dot),5.)*exp(-abs(EYEDIR.y)*8.);
 color=mix(color,vec3(.78,.33,.145),.58*twilight*solar_glow*(1.-blend));
 float disc=smoothstep(.999958,.99999,solar_dot)*smoothstep(-.008,.008,sun_dir.y);
 color+=vec3(1.4,1.19,.91)*disc*(1.-smoothstep(.24,.84,blend));
 float halo=pow(max(0.,dot(EYEDIR,flash_direction)),12.);
 COLOR=color+vec3(.75,.84,1.)*lightning*(.03+.68*halo);
}
