shader_type spatial;
render_mode cull_disabled;

uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec3 grass_color : source_color = vec3(0.18, 0.44, 0.14);
uniform vec3 overgrowth_color : source_color = vec3(0.24, 0.52, 0.16);
uniform vec3 soil_color : source_color = vec3(0.18, 0.12, 0.07);
uniform vec3 scalp_color : source_color = vec3(0.42, 0.31, 0.16);
uniform vec3 concrete_color : source_color = vec3(0.68, 0.69, 0.67);
uniform vec3 scuff_color : source_color = vec3(0.88, 0.88, 0.85);

void fragment() {
	// UV.x runs along the spline length [0..1]
	// UV.y runs across the border strip: 0.0 = concrete side, 0.5 = curb seam, 1.0 = lawn side
	vec4 m = texture(mask_tex, vec2(UV.x, 0.5));
	float overgrowth = m.r;
	float trench = m.g;
	float scalp = m.b;
	float scuff = m.a;

	// Base split between concrete (v < 0.46) and lawn (v > 0.54)
	float seam_mix = smoothstep(0.45, 0.55, UV.y);
	vec3 base_col = mix(concrete_color, grass_color, seam_mix);

	// Overhanging grass creeps onto the concrete edge when uncut
	float overhang_reach = mix(0.48, 0.24, overgrowth);
	float overhang_mask = smoothstep(overhang_reach, overhang_reach + 0.12, UV.y) * overgrowth;
	base_col = mix(base_col, overgrowth_color, overhang_mask * (1.0 - seam_mix) * 0.92);

	// Carved crisp dark soil trench centered along UV.y ~ 0.50
	float trench_band = 1.0 - smoothstep(0.035, 0.095, abs(UV.y - 0.51));
	float trench_strength = trench_band * trench;
	base_col = mix(base_col, soil_color, trench_strength * 0.96);

	// Turf scalping on lawn side (UV.y > 0.60)
	float scalp_band = smoothstep(0.58, 0.72, UV.y) * scalp;
	base_col = mix(base_col, scalp_color, scalp_band * 0.85);

	// Concrete scrape / spark scuff marks on concrete side (UV.y < 0.44)
	float scuff_band = (1.0 - smoothstep(0.18, 0.44, UV.y)) * scuff;
	base_col = mix(base_col, scuff_color, scuff_band * 0.75);

	ALBEDO = base_col;
	ROUGHNESS = mix(0.82, 0.95, seam_mix);
	// Subtle darkening inside carved trench for visual depth
	AO = 1.0 - trench_strength * 0.45;
}
