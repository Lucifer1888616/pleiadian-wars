// SPDX-License-Identifier: MIT
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen_tex, uv).rgb;
	// Composite-style horizontal bleed, then scanlines and a soft vignette.
	vec2 px = vec2(SCREEN_PIXEL_SIZE.x, 0.0);
	c = c * 0.7 + (texture(screen_tex, uv - px).rgb + texture(screen_tex, uv + px).rgb) * 0.15;
	float line = 0.82 + 0.18 * step(0.5, fract(uv.y * 224.0));
	float v = 1.0 - 0.35 * pow(length(uv - 0.5) * 1.35, 3.0);
	COLOR = vec4(c * line * v * 1.08, 1.0);
}
