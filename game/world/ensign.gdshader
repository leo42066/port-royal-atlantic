shader_type spatial;
render_mode cull_disabled;
uniform sampler2D flag:source_color,filter_linear_mipmap;
uniform float phase=0.;
uniform float lift=0.;
uniform float span=1.;
varying vec2 cloth;
void vertex(){
 float u=clamp(VERTEX.x/span,0.,1.);
 cloth=vec2(u,UV.y);
 float angle=1.41*(1.-lift);
 VERTEX.x=VERTEX.x*cos(angle)+span*.045*u*sin(8.*UV.y)*(1.-lift);
 VERTEX.y*=1.-.44*u*(1.-lift);
 VERTEX.y-=u*span*sin(angle);
 VERTEX.z+=span*u*(.044*sin(u*14.-phase)*lift+.026*sin(phase*.5-u*8.+UV.y)*lift+.032*sin(UV.y*15.)*(1.-lift));
}
void fragment(){ALBEDO=texture(flag,cloth).rgb;ROUGHNESS=.93;}
