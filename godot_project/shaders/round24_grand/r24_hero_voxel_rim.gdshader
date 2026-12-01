shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Round 24 Hero Voxel Rim + Soft 3-Band Toon Shader
// Matches Windbell palette_v5 StandardMaterial3D color fidelity (sky ambient enabled,
// energy-conserving 3-band toon wrap <= 1.0*LIGHT_COLOR/PI) while adding a crisp
// warm-golden Fresnel Rim Light (#FFE4A8) strictly along grazing silhouette edges.

uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float ao_strength : hint_range(0.0, 1.0) = 0.95;
uniform float sat_adjust : hint_range(0.6, 1.4) = 1.00;
uniform float val_adjust : hint_range(0.6, 1.4) = 1.00;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.88;
uniform float specular_val : hint_range(0.0, 0.4) = 0.14;

uniform float rim_strength : hint_range(0.0, 1.0) = 0.32;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform vec4 rim_color : source_color = vec4(1.0, 0.8941, 0.6588, 1.0); // #FFE4A8

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

vec3 adjust_sat_val(vec3 c, float sat, float val) {
	if (abs(sat - 1.0) < 0.001 && abs(val - 1.0) < 0.001) {
		return c;
	}
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 saturated = mix(vec3(luma), c, sat);
	return clamp(saturated * val, vec3(0.0), vec3(1.0));
}

void fragment() {
	vec3 tex_rgb = texture(albedo_texture, UV).rgb;
	vec3 cavity_ao = mix(vec3(1.0), COLOR.rgb, ao_strength);
	vec3 base = adjust_sat_val(tex_rgb * albedo_color.rgb, sat_adjust, val_adjust) * cavity_ao;
	vec3 final_albedo = mix(base, vec3(1.0, 0.88, 0.72), hit_flash * 0.65);

	// Grazing-edge-only golden rim lift so interior tavern corners stay separated without shifting front colors
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	float rim_band = smoothstep(0.32, 0.74, fresnel);
	float top_bias = clamp(NORMAL.y * 0.25 + 0.75, 0.45, 1.0);
	vec3 ambient_rim = rim_color.rgb * (rim_band * rim_strength * 0.14 * top_bias);

	ALBEDO = final_albedo;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = specular_val;
	EMISSION = ambient_rim + vec3(1.0, 0.75, 0.55) * (hit_flash * 0.45);
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	vec3 light_col = LIGHT_COLOR / PI;

	if (LIGHT_IS_DIRECTIONAL) {
		// Energy-conserving 3-band stylized toon wrap: total weight strictly <= 1.0 per directional light
		// so SunLight + SkyFillLight + GroundBounceLight preserve true chestnut-brown / palette_v5 hues.
		float band1 = smoothstep(-0.14, 0.10, ndotl) * 0.34;
		float band2 = smoothstep(0.16, 0.46, ndotl) * 0.44;
		float band3 = smoothstep(0.54, 0.84, ndotl) * 0.22;
		float toon_lambert = (band1 + band2 + band3) * ATTENUATION;
		// Subtle warm shadow-terminator lift ONLY for primary sunlight (never triple-added on fill/bounce)
		float is_primary_sun = smoothstep(0.35, 0.65, max(light_col.r, max(light_col.g, light_col.b)));
		float shadow_wrap = 0.06 * is_primary_sun;
		DIFFUSE_LIGHT += ALBEDO * light_col * (toon_lambert + shadow_wrap);

		// Grazing-edge golden Fresnel Rim Light on lit silhouettes
		float fresnel_raw = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
		float rim_band = smoothstep(0.30, 0.72, fresnel_raw);
		float lit_mask = smoothstep(-0.08, 0.28, ndotl) * ATTENUATION * is_primary_sun;
		SPECULAR_LIGHT += rim_color.rgb * (rim_band * rim_strength * 0.52 * lit_mask) * light_col;
	} else {
		// Cozy indoor tavern OmniLight3D / hearth fill
		float atten_band = smoothstep(-0.05, 0.42, ndotl) * ATTENUATION;
		DIFFUSE_LIGHT += ALBEDO * atten_band * light_col * 0.75;

		float fresnel_raw = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
		float rim_band = smoothstep(0.32, 0.74, fresnel_raw);
		SPECULAR_LIGHT += rim_color.rgb * (rim_band * rim_strength * 0.25 * atten_band) * light_col;
	}
}
