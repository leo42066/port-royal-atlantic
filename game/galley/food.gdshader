shader_type spatial;
uniform vec4 raw : source_color;
uniform float done=0.;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 float grain=sin(26.*p.x+5.*sin(15.*p.z))*.5+.5;
 float marks=pow(.5+.5*cos((p.x+p.z*.18)*40.),7.);
 vec3 roast=mix(vec3(.38,.185,.055),vec3(.115,.050,.017),marks*.72);
 ALBEDO=mix(raw.rgb*(.83+.25*grain),roast*(.78+.28*grain),smoothstep(0.,1.,done));ROUGHNESS=.49+.26*done;
}
