"""Share fixed daylight across exterior meshes in the static daylight review."""
from pathlib import Path
def fix(project):
    for s in project.rglob('district.gdshader'):
        s.write_text(s.read_text().replace('instance uniform','uniform').replace('float daylight=0.76','float daylight=0.42'))
    d=project/'district.gd'
    d.write_text(d.read_text().replace('\t\t\tmesh.set_instance_shader_parameter("daylight",.42)\n',''))
    for s in (project/'addons/waterfront_kit').rglob('*.tscn'):
        if s.parent.name in ('neighborhood','landmark'):
            s.write_text(s.read_text().replace('instance_shader_parameters/daylight = 0.42\n',''))
    r=project/'review.gd'
    r.write_text(r.read_text().replace('sky.sky_material=sky\n','sky.sky_material=sky_mat\n').replace('\n\tload_city(0)','\n\tload_city(1)'))
if __name__=='__main__':
    import sys
    fix(Path(sys.argv[1]))
