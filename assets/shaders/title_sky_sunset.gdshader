shader_type canvas_item;

uniform float pixel_rows : hint_range(24.0, 240.0) = 96.0;
uniform float aspect_ratio : hint_range(0.5, 4.0) = 2.75;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 grid = vec2(max(1.0, floor(pixel_rows * aspect_ratio)), pixel_rows);
	vec2 cell = floor(UV * grid);
	vec2 p_uv = (cell + 0.5) / grid;

	// Subtle 2x2 Bayer dither for authentic pixel-art sky gradient
	vec2 m = mod(cell, 2.0);
	float bayer = (m.x * 0.5 + m.y * 0.25) - 0.375;
	float t = clamp(p_uv.y + bayer * 0.018, 0.0, 1.0);

	// Twilight sunset palette starting from boot splash color #18132b
	vec3 c0 = vec3(0.094, 0.075, 0.169); // #18132b deep twilight zenith
	vec3 c1 = vec3(0.205, 0.118, 0.290); // #341e4a dusk purple
	vec3 c2 = vec3(0.510, 0.196, 0.310); // #82324f sunset crimson
	vec3 c3 = vec3(0.885, 0.445, 0.200); // #e27133 warm sunset orange
	vec3 c4 = vec3(1.000, 0.835, 0.380); // #ffd561 golden horizon

	vec3 col = c0;
	if (t < 0.28) {
		col = mix(c0, c1, t / 0.28);
	} else if (t < 0.56) {
		col = mix(c1, c2, (t - 0.28) / 0.28);
	} else if (t < 0.82) {
		col = mix(c2, c3, (t - 0.56) / 0.26);
	} else {
		col = mix(c3, c4, (t - 0.82) / 0.18);
	}

	// Subtle horizon warmth glow centered near setting sun
	float sun_dist = length(vec2((p_uv.x - 0.5) * aspect_ratio, (p_uv.y - 0.96) * 1.6));
	float horizon_glow = smoothstep(0.85, 0.0, sun_dist) * 0.22;
	col += vec3(1.0, 0.72, 0.30) * horizon_glow;

	// Twinkling twilight pixel stars in the upper dark-purple sky
	if (p_uv.y < 0.40) {
		float h = hash21(cell);
		if (h > 0.992) {
			float phase = fract(h * 97.3) * 6.28318;
			float twinkle = 0.42 + 0.58 * sin(TIME * (1.8 + fract(h * 31.7) * 2.4) + phase);
			float fade = smoothstep(0.40, 0.08, p_uv.y);
			col = mix(col, vec3(1.0, 0.96, 0.84), twinkle * fade * 0.85);
		}
	}

	COLOR = vec4(col, 1.0);
}
