// Cinema: contraste, sombras frias, luzes quentes, brilho, cantos escuros e grão.
shader_type canvas_item;
render_mode unshaded;
#include "comum.gdshaderinc"

uniform sampler2D ecra : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float forca : hint_range(0.0, 1.0) = 1.0;
uniform float cantos : hint_range(0.0, 1.0) = 0.62;
uniform float grao : hint_range(0.0, 0.2) = 0.045;

void fragment() {
	float k = 1.0 / SCREEN_PIXEL_SIZE.y / 1080.0;
	vec2 px = SCREEN_PIXEL_SIZE * k;
	vec3 orig = textureLod(ecra, SCREEN_UV, 0.0).rgb;
	vec2 q = SCREEN_UV - vec2(0.5, 0.47);
	float r = dot(q, q);
	// Os cantos perdem foco.
	vec3 c = orig;
	if (r > 0.13) {
		c = mix(orig, desfocar(ecra, SCREEN_UV, px * 9.0, 1.5), smoothstep(0.13, 0.36, r));
	}
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.75);
	float l = luz(c);
	c *= mix(vec3(0.78, 0.94, 1.20), vec3(1.07, 1.0, 0.95), smoothstep(0.08, 0.62, l));
	c = saturar(c, 1.04);
	c += brilho(ecra, SCREEN_UV, px * 70.0, 0.62) * vec3(1.0, 0.82, 0.66) * 0.30;
	c *= 1.0 - cantos * smoothstep(0.06, 0.46, r);
	c += (acaso(FRAGCOORD.xy + floor(TIME * 24.0) * 7.0) - 0.5) * grao;
	COLOR = vec4(mix(orig, c, forca), 1.0);
}
