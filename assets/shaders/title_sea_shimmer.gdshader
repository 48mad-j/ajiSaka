shader_type canvas_item;

uniform float pixel_rows : hint_range(24.0, 180.0) = 64.0;
uniform float aspect_ratio : hint_range(1.0, 8.0) = 4.8;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 grid = vec2(max(1.0, floor(pixel_rows * aspect_ratio)), pixel_rows);
	vec2 cell = floor(UV * grid);
	vec2 p_uv = (cell + 0.5) / grid;

	// Deep twilight ocean gradient
	vec3 sea_top = vec3(0.082, 0.245, 0.365); // #153e5d horizon water
	vec3 sea_mid = vec3(0.062, 0.185, 0.295); // #102f4b mid ocean
	vec3 sea_bot = vec3(0.039, 0.114, 0.200); // #0a1d33 deep foreground
	vec3 col = p_uv.y < 0.45
		? mix(sea_top, sea_mid, p_uv.y / 0.45)
		: mix(sea_mid, sea_bot, (p_uv.y - 0.45) / 0.55);

	// Subtle horizontal pixel sea ripples
	float row_wave = sin(cell.y * 0.65 - TIME * 1.7 + sin(cell.x * 0.08) * 1.4);
	float ripple_mask = step(0.76, row_wave) * (0.28 + 0.55 * (1.0 - p_uv.y));
	col += vec3(0.035, 0.075, 0.115) * ripple_mask;

	// Perspective-widening animated golden-orange sun reflection on water
	float dx = (p_uv.x - 0.5) * aspect_ratio;
	float sway = sin(TIME * 2.1 + cell.y * 0.55) * (0.045 + p_uv.y * 0.085);
	float shimmer_dx = abs(dx + sway);

	// Base reflection trapezoid width widens slightly toward bottom
	float half_width = mix(0.26, 0.68, pow(p_uv.y, 0.85));
	float row_pulse = sin(TIME * 2.7 + cell.y * 0.92 + cos(cell.y * 0.37) * 2.0);
	float bar_noise = hash12(vec2(floor(cell.x * 0.35 + TIME * 1.4), cell.y));
	float bar_noise_b = hash12(vec2(floor(cell.x * 0.22 - TIME * 0.9), cell.y + 19.0));

	if (shimmer_dx < half_width) {
		float center_factor = 1.0 - (shimmer_dx / half_width);
		float threshold = mix(0.22, 0.72, 1.0 - center_factor) + p_uv.y * 0.16;
		float wave_val = bar_noise * 0.62 + bar_noise_b * 0.38 + row_pulse * 0.14;
		if (wave_val > threshold) {
			vec3 refl_hot = vec3(1.000, 0.890, 0.490);   // bright gold near horizon
			vec3 refl_mid = vec3(0.955, 0.575, 0.220);   // vibrant sunset orange
			vec3 refl_deep = vec3(0.780, 0.355, 0.165);  // warm amber lower water
			vec3 refl = p_uv.y < 0.38
				? mix(refl_hot, refl_mid, p_uv.y / 0.38)
				: mix(refl_mid, refl_deep, (p_uv.y - 0.38) / 0.62);
			// Hot bright core right near top center
			if (center_factor > 0.62 && p_uv.y < 0.32 && wave_val > threshold + 0.14) {
				refl = mix(refl, vec3(1.0, 0.97, 0.76), 0.7);
			}
			col = mix(col, refl, 0.92);
		}
	}

	// Crisp subtle golden horizon glint line at very top of sea
	if (cell.y < 1.5) {
		float h_glint = smoothstep(0.9, 0.0, abs(dx));
		col = mix(col, vec3(1.0, 0.86, 0.48), h_glint * 0.48);
	}

	COLOR = vec4(col, 1.0);
}
