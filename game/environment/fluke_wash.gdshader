shader_type spatial;
render_mode cull_disabled,depth_draw_never;
uniform float age=0.;
uniform float strength=0.;
void fragment(){
 vec2 q=UV-.5;
 float r=length(q)+.011*sin(q.x*43.+q.y*22.)+.009*cos(q.y*57.);
 float k=.13+.32*age;
 float ring=exp(-pow(abs((r-k)*54.),2.));
 float grain=.58+.42*sin(q.x*173.+sin(q.y*97.))*cos(q.y*77.);
 ALBEDO=vec3(.73,.84,.86);
 ALPHA=ring*grain*strength*(1.-age);
}
