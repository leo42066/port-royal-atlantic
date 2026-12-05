float coastal_drop(vec3 eye,vec2 at){
 float d=distance(eye.xz,at);
 float beyond=max(0.,d-sqrt(254840.*max(1.,eye.y)));
 return beyond*beyond/254840.*smoothstep(1550.,3100.,d)+730.*smoothstep(8300.,9350.,d);
}
