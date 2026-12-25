shader_type canvas_item;
// Aspecto que fica enquanto dura uma cena: memória ou televisão antiga.
uniform sampler2D ecra : hint_screen_texture, filter_linear_mipmap;
uniform int modo = 0; // 1 memoria, 2 preto_e_branco

void fragment() {
	vec2 q = UV - 0.5;
	float borda = smoothstep(0.32, 0.72, length(q * vec2(1.05, 1.15)));
	vec3 c = texture(ecra, UV).rgb;
	if (modo == 1) {
		vec3 mole = textureLod(ecra, UV, 3.0).rgb;
		c = mix(c, max(c, mole), 0.45);
		c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(1.12, 1.0, 0.8), 0.28);
		c = mix(c, vec3(1.0, 0.98, 0.92), borda * 0.92);
	} else {
		float g = dot(c, vec3(0.3, 0.59, 0.11));
		g = (g - 0.5) * 1.15 + 0.5 + 0.03 * sin(UV.y * 900.0) + 0.04 * sin(UV.y * 5.0 - TIME * 6.0);
		c = mix(vec3(g), vec3(0.04), borda * 0.8);
	}
	COLOR = vec4(c, 1.0);
}
