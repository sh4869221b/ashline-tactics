shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D surface : filter_nearest, repeat_disable;
uniform vec2 footprint = vec2(32.8,28.7);
varying float ring;
varying float age;
varying float opacity;
varying vec2 shape;

void vertex() {
	vec2 corner = UV;
	vec2 anchor = VERTEX.xz;
	shape = corner;
	// Each quad pair shares an impact point, phase and terminal speed.
	ring = VERTEX.y;
	float phase = fract(UV2.x + TIME*(1.07 + 0.59*UV2.y));
	float elapsed = clamp(phase/0.83,0.0,1.0);
	vec2 where = anchor/footprint+vec2(0.5);
	vec4 ground = textureLod(surface,where,0.0);
	if (min(where.x,where.y)<0.0 || max(where.x,where.y)>1.0) {
		ground = vec4(0.0);
	}
	float y = ground.r*7.0 - 1.345;
	opacity = (1.0-ground.g)*(0.36+UV2.y*0.54);
	vec3 p = vec3(anchor.x,y,anchor.y);
	float distance_to_eye = length(CAMERA_POSITION_WORLD-p);
	float apparent_width = clamp(distance_to_eye*0.00035,0.0045,0.023);
	age = clamp((phase-0.83)/0.17,0.0,1.0);
	if (ring>0.5) {
		p.xz += corner*(0.035 + 0.14*age);
		p.y += 0.028;
		opacity *= step(0.83,phase)*(1.0-age)*0.42;
	} else {
		float height = (1.0-elapsed)*10.2+(corner.y+1.0)*(0.093+0.093*UV2.y);
		p += vec3(-0.22,1.0,0.072)*height;
		p += INV_VIEW_MATRIX[0].xyz * corner.x * apparent_width;
		opacity *= (1.0-step(0.83,phase))*smoothstep(0.0,0.16,phase)*0.34;
	}
	VERTEX = p;
}
void fragment() {
	float ink;
	if (ring>0.5) {
		float r = length(shape);
		float ripple = 1.0-smoothstep(0.035,0.20,abs(r-0.71));
		ink = ripple+max(0.0,1.0-r*1.98)*(1.0-age);
	} else {
		ink = (1.0-abs(shape.x))*(1.0-smoothstep(0.34,1.0,shape.y));
	}
	ALBEDO = vec3(0.74,0.90,0.99);
	ALPHA = ink*opacity;
}
