// Cartaz serigrafado: quatro tintas chapadas e mais nada.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 escuro : source_color = vec3(0.10, 0.13, 0.24);
uniform vec3 forte : source_color = vec3(0.84, 0.20, 0.17);
uniform vec3 medio : source_color = vec3(0.93, 0.62, 0.25);
uniform vec3 claro : source_color = vec3(0.97, 0.91, 0.76);

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec2 p = FRAGCOORD.xy / k;
	float l = luz(pincel(ecra, SCREEN_UV, px * 1.1));
	// As passagens entre tintas fazem-se com linhas, como nos cartazes antigos.
	float trama = (abs(fract(p.y / 9.0) - 0.5) * 2.0 - 0.5) * 0.085;
	float v = l + trama;
	float aa = 0.012;
	vec3 c = mix(escuro, forte, smoothstep(0.27 - aa, 0.27 + aa, v));
	c = mix(c, medio, smoothstep(0.47 - aa, 0.47 + aa, v));
	c = mix(c, claro, smoothstep(0.66 - aa, 0.66 + aa, v));
	c = mix(c, escuro, smoothstep(0.42, 0.72, contorno(ecra, SCREEN_UV, px * 1.2, 0.4)));
	float falha = smoothstep(0.74, 0.80, nuvem(p * 0.12) * 0.7 + nuvem(p * 0.01) * 0.3);
	COLOR = vec4(mix(c, claro, falha * 0.7) * (0.97 + 0.05 * ruido(p * 0.6)), 1.0);
}
