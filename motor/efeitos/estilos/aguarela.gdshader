// Aguarela: tinta a fugir do risco, bordos carregados e papel com grão.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float tremor : hint_range(0.0, 8.0) = 4.0;
uniform float margem : hint_range(0.0, 0.1) = 0.035;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec2 p = FRAGCOORD.xy / k;
	vec2 uv = SCREEN_UV + (vec2(nuvem(p * 0.02), nuvem(p * 0.02 + 50.0)) - 0.5) * tremor * 3.0 * px;
	vec3 c = pincel(ecra, uv, px * 1.5);
	float mancha = nuvem(p * 0.006 + 9.0);
	float papel = nuvem(p * 0.16) * 0.6 + ruido(p * 0.55) * 0.4;
	c = pow(c, vec3(0.72));
	c = saturar(c, 1.25);
	// Diluir: onde a tinta tem mais água vê-se o papel.
	c = mix(c, vec3(0.985, 0.965, 0.92), 0.06 + 0.38 * smoothstep(0.38, 0.78, mancha));
	float borda = smoothstep(0.15, 0.9, contorno(ecra, uv, px * 1.8, 1.0));
	c *= 1.0 - borda * 0.42;
	c *= 0.90 + 0.17 * papel;
	vec2 m = min(SCREEN_UV, 1.0 - SCREEN_UV) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float b = min(m.x, m.y) + (nuvem(p * 0.012 + 4.0) - 0.5) * 0.07;
	float dentro = smoothstep(margem - 0.006, margem + 0.006, b);
	c *= 1.0 - 0.25 * dentro * (1.0 - smoothstep(margem, margem + 0.022, b));
	COLOR = vec4(mix(vec3(0.975, 0.955, 0.91) * (0.93 + 0.1 * papel), c, dentro), 1.0);
}
