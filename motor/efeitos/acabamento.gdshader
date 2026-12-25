shader_type canvas_item;
// Último passo da imagem: brilho nas zonas claras, contraste, sombras frias e luzes quentes,
// cantos mais escuros e um grão muito leve.
uniform sampler2D ecra : hint_screen_texture, filter_linear_mipmap;
uniform float forca = 1.0;

float acaso(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec3 original = texture(ecra, UV).rgb;
	vec3 c = original;
	vec3 brilho = max(textureLod(ecra, UV, 4.0).rgb - 0.62, 0.0) + max(textureLod(ecra, UV, 5.5).rgb - 0.62, 0.0);
	c += brilho * 0.22;
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.42);
	float luz = dot(c, vec3(0.3, 0.59, 0.11));
	c *= mix(vec3(0.90, 0.97, 1.13), vec3(1.05, 1.0, 0.93), smoothstep(0.12, 0.72, luz));
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.1);
	vec2 q = (UV - 0.5) * vec2(1.0, 0.86);
	c *= 1.0 - 0.42 * smoothstep(0.30, 0.78, length(q));
	c += (acaso(FRAGCOORD.xy + floor(TIME * 12.0) * 17.0) - 0.5) * 0.018;
	COLOR = vec4(mix(original, c, forca), 1.0);
}
