shader_type spatial;
render_mode unshaded, cull_back, blend_mix, fog_disabled;

// Stage 3 Deep Canyon Abyss Mist Shader
// Blends seamlessly downward from the horizon panorama's misty valley floor (alpha feathered
// between Y=12..17.5m) into deep shadowed canyon indigo (#1E3A52) below the 7-arch viaduct.

uniform vec3 upper_rim_mist : source_color = vec3(0.431, 0.584, 0.702);  // #6E95B3
uniform vec3 mid_gorge_slate : source_color = vec3(0.220, 0.369, 0.471); // #385E78
uniform vec3 deep_abyss_navy : source_color = vec3(0.118, 0.227, 0.322); // #1E3A52

varying vec3 v_world_pos;
varying vec3 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_vert_col = COLOR.rgb;
}

void fragment() {
	float h_t = clamp((v_world_pos.y + 12.0) / 28.0, 0.0, 1.0);
	vec3 col = mix(deep_abyss_navy, mid_gorge_slate, smoothstep(0.05, 0.62, h_t));
	col = mix(col, upper_rim_mist, smoothstep(0.60, 1.0, h_t));

	// Faint cool canyon side-wall shadows flanking the central gorge behind arches
	float side_dist = abs(v_world_pos.x + 16.5);
	float side_cliff = smoothstep(5.5, 16.0, side_dist) * (1.0 - smoothstep(0.88, 1.0, h_t));
	col = mix(col, col * 0.74, side_cliff * 0.55);

	float rib = sin(v_world_pos.x * 0.28 + sin(v_world_pos.y * 0.10) * 1.2) * 0.06;
	float grain = (hash21(floor(v_world_pos.xy / 0.8)) - 0.5) * 0.025;
	col *= (1.0 + rib + grain);
	col = mix(col, v_vert_col, 0.16);

	// Smoothly feather top edge below the bridge deck so it never pokes above the bridge!
	float top_alpha = 1.0 - smoothstep(10.0, 17.2, v_world_pos.y);

	ALBEDO = clamp(col, vec3(0.02), vec3(0.82));
	ALPHA = clamp(top_alpha, 0.0, 1.0);
}
