// Gravura de jornal antigo: tudo em riscos de caneta sobre papel.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 tinta : source_color = vec3(0.13, 0.09, 0.08);
uniform vec3 papel : source_color = vec3(0.95, 0.90, 0.79);
uniform float distancia : hint_range(4.0, 16.0) = 7.0;

float risco(vec2 p, float ang, float forca) {
	float v = p.x * sin(ang) + p.y * cos(ang) + (ruido(p * 0.03) - 0.5) * 5.0;
	float d = abs(fract(v / distancia) - 0.5) * 2.0;
	return 1.0 - smoothstep(forca - 0.22, forca + 0.22, d);
}

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec2 p = FRAGCOORD.xy / k;
	float l = pow(luz(pincel(ecra, SCREEN_UV, px * 1.0)), 0.9);
	float t = 0.0;
	t = max(t, risco(p, 0.75, 0.75 * smoothstep(0.72, 0.30, l)) * step(l, 0.72));
	t = max(t, risco(p, -0.75, 0.75 * smoothstep(0.46, 0.14, l)) * step(l, 0.46));
	t = max(t, risco(p, 0.0, 0.85 * smoothstep(0.25, 0.05, l)) * step(l, 0.25));
	t = max(t, smoothstep(0.32, 0.68, contorno(ecra, SCREEN_UV, px * 1.2, 0.4)));
	vec3 f = papel * (0.94 + 0.09 * nuvem(p * 0.05));
	COLOR = vec4(mix(f, tinta, t * 0.93), 1.0);
}
