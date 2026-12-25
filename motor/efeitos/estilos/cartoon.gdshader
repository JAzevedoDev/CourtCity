// Desenho animado: cores lisas e vivas, contorno a tinta.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float espessura : hint_range(0.5, 4.0) = 1.3;
uniform float tinta : hint_range(0.0, 1.0) = 0.95;
uniform float vivacidade : hint_range(0.5, 2.0) = 1.35;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 / SCREEN_PIXEL_SIZE.y / 1080.0);
	vec3 c = pincel(ecra, SCREEN_UV, px * 0.9);
	float l = luz(c);
	float n = l * 6.0;
	float degrau = (floor(n) + smoothstep(0.42, 0.58, fract(n))) / 6.0;
	c *= mix(1.0, (degrau + 0.03) / max(l, 0.02), 0.6);
	c = saturar(c, vivacidade) * vec3(1.06, 1.06, 1.10);
	// O que já era escuro (letras, pupilas) fica nítido.
	vec3 o = textureLod(ecra, SCREEN_UV, 0.0).rgb;
	c = mix(o, c, smoothstep(0.18, 0.32, luz(o)));
	float k = contorno(ecra, SCREEN_UV, px * espessura, 0.4);
	COLOR = vec4(mix(c, vec3(0.09, 0.05, 0.08), smoothstep(0.42, 0.80, k) * tinta), 1.0);
}
