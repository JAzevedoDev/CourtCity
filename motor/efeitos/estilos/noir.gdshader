// Filme negro: preto e branco duro, luz de estores e só o vermelho sobrevive.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float estores : hint_range(0.0, 1.0) = 0.62;
uniform float vermelho : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec3 o = textureLod(ecra, SCREEN_UV, 0.0).rgb;
	float l = luz(o) + luz(brilho(ecra, SCREEN_UV, px * 50.0, 0.65)) * 0.30;
	l = smoothstep(0.10, 0.88, l);
	float y = SCREEN_UV.y + (SCREEN_UV.x - 0.5) * 0.28;
	float tira = smoothstep(0.26, 0.40, abs(fract(y * 9.0) - 0.5) * 1.0 + 0.10);
	float zona = smoothstep(0.02, 0.22, SCREEN_UV.x) * smoothstep(1.05, 0.75, SCREEN_UV.x);
	l *= mix(1.0, mix(0.34, 1.18, tira), estores * mix(0.45, 1.0, zona));
	vec2 q = SCREEN_UV - 0.5;
	l *= 1.0 - 0.75 * smoothstep(0.10, 0.48, dot(q, q));
	float so = smoothstep(0.30, 0.46, o.r - max(o.g, o.b) * 1.02) * smoothstep(0.17, 0.05, abs(o.g - o.b));
	vec3 c = mix(vec3(l) * vec3(0.96, 0.99, 1.04), vec3(0.95, 0.07, 0.08) * (0.25 + l * 1.5), so * vermelho);
	c += (acaso(FRAGCOORD.xy + floor(TIME * 24.0) * 5.0) - 0.5) * 0.085;
	COLOR = vec4(c, 1.0);
}
