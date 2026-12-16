shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float age : hint_range(0.0,1.0) = 0.0;
uniform float density : hint_range(0.0,1.0) = 0.65;
uniform vec3 powder : source_color = vec3(0.63,0.58,0.53);
varying vec2 coord;
varying vec2 salt;
varying float life;

void vertex() {
	// A ring of sheets expands once and then drifts upwards in the wind.
	// Offsets are in local world-aligned space, with camera-facing edges.
	coord = UV;
	salt = UV2;
	float u = clamp((age-0.078*salt.y)*1.11,0.0,1.0);
	life = u;
	float spread = 1.0-(1.0-u)*(1.0-u)*(1.0-u);
	float size = (0.48+0.68*salt.x)*(0.41+spread*1.06);
	VERTEX.xz *= 0.47+spread*1.42;
	VERTEX.y += spread*salt.y*0.53+u*u*(0.69+0.87*salt.x);
	VERTEX.x -= u*u*0.93;
	VERTEX += size*(INV_VIEW_MATRIX[0].xyz*coord.x+INV_VIEW_MATRIX[1].xyz*coord.y);
}

void fragment() {
	vec2 p = coord;
	float envelope = smoothstep(0.0,0.09,life)*(1.0-smoothstep(0.22,1.0,life));
	vec2 uv = salt+p*(0.36-0.104*life)+vec2(0.026,0.078)*life;
	float a = texture(grit,uv).r;
	float b = texture(grit,uv*2.91+0.151*a-0.083*life).r;
	float grain = 0.66*a+0.34*b;
	float edge = 1.0-smoothstep(0.20,0.93,length(p)+0.61*(0.52-grain));
	vec3 shade = powder*(0.67+0.26*grain+0.13*p.y);
	float flare = (1.0-smoothstep(0.02,0.33,life))*max(0.0,0.93-length(p));
	ALBEDO = shade+vec3(0.81,0.38,0.087)*flare;
	ALPHA = min(0.74,envelope*edge*density*(0.31+grain));
}
