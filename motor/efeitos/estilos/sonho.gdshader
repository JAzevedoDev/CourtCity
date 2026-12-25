// Sonho: imagem a ondular, halo claro e cores de algodão-doce.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float quanto : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec2 q = SCREEN_UV - 0.5;
	float r = dot(q, q);
	float onda = quanto * (0.35 + 2.2 * smoothstep(0.02, 0.3, r));
	vec2 uv = SCREEN_UV + vec2(sin(SCREEN_UV.y * 13.0 + TIME * 2.2), cos(SCREEN_UV.x * 11.0 + TIME * 1.7)) * 0.0075 * onda;
	vec2 ab = q * 0.018 * quanto;
	vec3 c = vec3(textureLod(ecra, uv + ab, 0.0).r, textureLod(ecra, uv, 0.0).g, textureLod(ecra, uv - ab, 0.0).b);
	vec3 mole = desfocar(ecra, uv, px * 42.0, 3.0);
	vec3 s = mix(c, 1.0 - (1.0 - c) * (1.0 - mole * 0.72), 0.75 * quanto);
	float ang = SCREEN_UV.x * 1.4 + SCREEN_UV.y + 0.15 * sin(TIME * 0.6);
	vec3 doce = 0.5 + 0.5 * cos(6.2832 * (ang * 0.55 + vec3(0.0, 0.36, 0.62)));
	s = mix(s, 1.0 - (1.0 - s) * (1.0 - doce * 0.55), 0.42 * quanto);
	float nevoa = smoothstep(0.10, 0.34, r + (nuvem(SCREEN_UV * 5.0 + TIME * 0.12) - 0.5) * 0.16);
	s = mix(s, vec3(1.0, 0.965, 0.985), nevoa * 0.92 * quanto);
	vec2 g = SCREEN_UV * vec2(16.0, 9.0) + vec2(0.0, TIME * 0.25);
	vec2 id = floor(g);
	vec2 d = abs(fract(g) - 0.5);
	float pisca = pow(max(0.0, sin(TIME * 2.0 + acaso(id) * 40.0)), 3.0) * step(0.80, acaso(id + 9.0));
	s += pisca * quanto * 0.009 / (d.x * d.y * 60.0 + 0.012 + dot(d, d) * 0.6) * smoothstep(0.35, 0.0, length(d));
	COLOR = vec4(s, 1.0);
}
