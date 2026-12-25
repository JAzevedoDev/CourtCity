// Banda desenhada: pontos de impressão, tinta preta e registo desacertado.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float ponto : hint_range(4.0, 24.0) = 10.0;
uniform float desacerto : hint_range(0.0, 6.0) = 2.5;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec3 c = pincel(ecra, SCREEN_UV, px * 1.0);
	c.r = pincel(ecra, SCREEN_UV + px * vec2(desacerto, 0.0), px * 1.0).r;
	float l = luz(c);
	c = saturar(clamp(c * 1.22 + 0.03, 0.0, 1.0), 1.55);
	float n = luz(c);
	c *= mix(1.0, (floor(n * 5.0 + 0.5) / 5.0 + 0.02) / max(n, 0.03), 0.45);
	// Os pontos crescem com a sombra.
	vec2 g = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * FRAGCOORD.xy / (ponto * k);
	float d = length(fract(g) - 0.5);
	float raio = sqrt(clamp(0.78 - l, 0.0, 0.7)) * 0.62;
	float p = 1.0 - smoothstep(raio - 0.07, raio + 0.07, d);
	c = mix(c * 1.12, c * vec3(0.52, 0.42, 0.55), p * 0.85);
	c = mix(c, vec3(0.04, 0.03, 0.07), smoothstep(0.38, 0.70, contorno(ecra, SCREEN_UV, px * 1.4, 0.5)));
	COLOR = vec4(c * vec3(1.0, 0.98, 0.93), 1.0);
}
