// Cassete de vídeo: ecrã curvo, linhas, cores a fugir e faixa de interferência.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float estragos : hint_range(0.0, 1.0) = 0.7;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec2 q = SCREEN_UV - 0.5;
	vec2 uv = 0.5 + q * (0.97 + 0.16 * dot(q, q));
	float f = floor(TIME * 24.0);
	float linha = floor(uv.y * 270.0);
	float faixa = smoothstep(0.045, 0.0, abs(uv.y - fract(0.80 + TIME * 0.11)));
	float dx = (acaso(vec2(linha, f)) - 0.5) * (0.0016 + faixa * 0.05) * estragos;
	uv.x += dx + sin(uv.y * 9.0 + TIME * 2.0) * 0.0007;
	vec3 c;
	c.r = desfocar(ecra, uv + vec2(px.x * 6.0, 0.0) * estragos, px * vec2(5.0, 1.0), 1.0).r;
	c.g = desfocar(ecra, uv, px * vec2(3.0, 1.0), 0.5).g;
	c.b = desfocar(ecra, uv - vec2(px.x * 7.0, 0.0) * estragos, px * vec2(6.0, 1.0), 1.0).b;
	c = saturar(c, 1.25) * vec3(1.02, 0.98, 1.08) + 0.03;
	c += brilho(ecra, uv, px * 40.0, 0.6) * 0.2;
	c += (acaso(vec2(floor(uv.x * 480.0), linha) + f) - 0.5) * (0.09 + faixa * 0.7) * estragos;
	c *= 0.80 + 0.28 * sin(uv.y * 270.0 * 6.2832) * 0.6 + 0.10;
	vec2 m = smoothstep(vec2(0.0), vec2(0.012, 0.02), uv) * smoothstep(vec2(0.0), vec2(0.012, 0.02), 1.0 - uv);
	c *= m.x * m.y * (1.0 - 0.9 * dot(q, q));
	COLOR = vec4(c, 1.0);
}
