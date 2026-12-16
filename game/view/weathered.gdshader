shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
uniform float rain : hint_range(0.0,1.0) = 0.45;
uniform bool paving = false;
uniform bool tailored = false;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 st = wp.xz + wp.y * vec2(0.241, 0.93);
	vec3 n = normalize(wn);
	if(abs(n.y) < 0.54) {
		st = vec2(wp.x * 0.94 + wp.z * 0.63, wp.y);
	}
	float fine = texture(grit,st*1.98).r;
	float grain = texture(grit,st*0.43).r;
	float patch = texture(grit,st*0.079).r;
	float stain = texture(grit,st*vec2(0.51,0.048)).r;
	float finish = COLOR.a;
	vec3 base = COLOR.rgb;
	if(!OUTPUT_IS_SRGB) {
		base = pow(base,vec3(2.2));
	}
	float dust = (fine-0.5)*0.24 + (grain-0.5)*0.22 + (patch-0.5)*0.20;
	if(!tailored) {
		dust += (stain-0.56) * 0.26;
	}
	float wet = smoothstep(0.33,0.69,patch*0.73+grain*0.27)*rain*max(0.0,n.y);
	float rough = clamp(finish,0.23,0.84);
	if(paving && n.y>0.75) {
		// Narrow tar seams, mineral flecks and low pools along the street.
		vec2 seam = abs(fract((wp.xz+vec2(0.002,0.001))/2.05)-vec2(0.5));
		float edge = max(seam.x,seam.y);
		dust -= smoothstep(0.479,0.5,edge)*0.19;
		dust += (fine-0.5)*0.24+(patch-0.5)*0.26;
		wet = smoothstep(0.44,0.56,0.78*patch+0.22*grain)*rain;
		base = mix(base,base*vec3(0.6,0.73,0.85),wet)*0.82;
		rough = mix(0.86,0.15,wet);
	} else {
		rough = mix(rough,rough*0.48,wet);
		base *= 0.88;
	}
	if(tailored) {
		dust *= 0.75;
		base *= 0.96;
	}
	ALBEDO = base * max(0.44,1.0+dust);
	METALLIC = finish < 0.45 ? 0.38 : 0.035;
	ROUGHNESS = clamp(rough+(grain-0.5)*0.12,0.07,1.0);
	SPECULAR = 0.43;
	if(finish < 0.07) {
		ALBEDO = base*0.52;
		EMISSION = base*1.5;
		ROUGHNESS = 0.28;
	}
}
