shader_type canvas_item;

uniform float scroll_speed : hint_range(-0.15, 0.15) = 0.012;
uniform float repeat_x : hint_range(0.5, 4.0) = 1.5;
uniform vec4 cloud_tint : source_color = vec4(1.0, 0.86, 0.72, 0.42);

void fragment() {
	vec2 scrolled_uv = vec2(fract(UV.x * repeat_x + TIME * scroll_speed), UV.y);
	vec4 tex_col = texture(TEXTURE, scrolled_uv);
	COLOR = vec4(tex_col.rgb * cloud_tint.rgb, tex_col.a * cloud_tint.a);
}
