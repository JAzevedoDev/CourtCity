// Maquete: foco só numa faixa, luz de fim de tarde a entrar e pó no ar.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float foco : hint_range(0.0, 1.0) = 0.42;
uniform float faixa : hint_range(0.0, 0.5) = 0.30;
uniform vec2 origem = vec2(1.08, -0.18);
uniform float raios : hint_range(0.0, 1.0) = 0.50;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	float fora = smoothstep(faixa, 0.66, abs(SCREEN_UV.y - foco));
	vec3 nitido = textureLod(ecra, SCREEN_UV, 0.0).rgb;
	nitido += (nitido - textureLod(ecra, SCREEN_UV, 2.0).rgb) * 0.7;
	vec3 c = mix(nitido, desfocar(ecra, SCREEN_UV, px * 13.0, 2.0), smoothstep(0.0, 0.35, fora));
	c = saturar(c, 1.12) * vec3(0.88, 0.86, 0.93);
	vec2 v = (SCREEN_UV - origem) * vec2(1.78, 1.0);
	float ang = atan(v.y, -v.x);
	float feixe = smoothstep(0.25, 0.5, ang) * smoothstep(1.12, 0.80, ang);
	feixe *= 0.55 + 0.45 * smoothstep(0.35, 0.65, ruido(vec2(ang * 16.0, TIME * 0.15)));
	feixe *= 1.0 - smoothstep(0.5, 2.3, length(v)) * 0.75;
	c = c * (1.0 + feixe * vec3(0.42, 0.32, 0.18)) + feixe * raios * vec3(0.42, 0.28, 0.15);
	// Pó a boiar dentro da luz.
	vec2 g = SCREEN_UV * vec2(1.78, 1.0) * 22.0 + vec2(TIME * 0.12, -TIME * 0.07);
	vec2 id = floor(g);
	vec2 o = vec2(acaso(id), acaso(id + 31.0)) * 0.7 + 0.15;
	float po = smoothstep(0.075, 0.0, length(fract(g) - o)) * step(0.55, acaso(id + 7.0));
	c += po * feixe * vec3(1.0, 0.85, 0.55) * 0.75;
	COLOR = vec4(c, 1.0);
}
