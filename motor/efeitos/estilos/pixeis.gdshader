// Jogo antigo: pixéis grandes, poucas cores e tramado.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float altura : hint_range(90.0, 360.0) = 216.0;
uniform float niveis : hint_range(2.0, 16.0) = 8.0;

void fragment() {
	vec2 n = vec2(round(altura * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x), altura);
	vec2 id = floor(SCREEN_UV * n);
	vec3 c = textureLod(ecra, (id + 0.5) / n, 0.8).rgb;
	c = saturar(clamp((c - 0.5) * 1.2 + 0.54, 0.0, 1.0), 1.4);
	ivec2 b = ivec2(mod(id, 4.0));
	const float M[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};
	float t = (M[b.y * 4 + b.x] + 0.5) / 16.0;
	c = floor(c * (niveis - 1.0) + mix(0.5, t, 0.55)) / (niveis - 1.0);
	COLOR = vec4(c, 1.0);
}
