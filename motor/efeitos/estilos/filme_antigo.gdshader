// Filme mudo: sépia, riscos, pó, luz a tremer e moldura redonda.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float estragos : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	float f = floor(TIME * 14.0);
	vec2 uv = SCREEN_UV + vec2(acaso(vec2(f, 1.0)) - 0.5, acaso(vec2(f, 2.0)) - 0.5) * px * 5.0;
	float l = luz(desfocar(ecra, uv, px * 2.2, 0.5));
	l = mix(l, smoothstep(0.05, 0.85, l), 0.8) + luz(brilho(ecra, uv, px * 45.0, 0.6)) * 0.25;
	l *= 0.93 + 0.12 * acaso(vec2(f, 3.0));
	l += (nuvem(FRAGCOORD.xy / k * 0.35 + f * 13.0) - 0.5) * 0.17;
	for (int i = 0; i < 4; i++) {
		float x = acaso(vec2(floor(f / 3.0), float(i) + 10.0));
		float d = abs(SCREEN_UV.x - x - (ruido(vec2(SCREEN_UV.y * 6.0, f)) - 0.5) * 0.002) / px.x;
		l += estragos * 0.38 * (1.0 - smoothstep(0.4, 1.8, d)) * (acaso(vec2(f, float(i))) - 0.25);
	}
	vec2 g = SCREEN_UV * vec2(16.0, 9.0) + f * vec2(3.7, 1.3);
	vec2 id = floor(g);
	float po = length((fract(g) - 0.3 - 0.4 * acaso(id + 3.0)) * vec2(1.0, 0.6 + acaso(id + 5.0)));
	po = (1.0 - smoothstep(0.015, 0.05, po + ruido(g * 22.0) * 0.03)) * step(0.93, acaso(id));
	l = mix(l, 0.04, po * estragos);
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.0, 0.94);
	l *= 1.0 - smoothstep(0.20, 0.52, dot(q, q) + pow(abs(q.x * q.y), 1.2) * 0.9);
	COLOR = vec4(mix(vec3(0.07, 0.035, 0.02), vec3(1.0, 0.90, 0.70), clamp(l, 0.0, 1.0)), 1.0);
}
