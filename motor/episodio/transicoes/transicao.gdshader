shader_type canvas_item;
// Passa da imagem antiga (fotografia do ecrã) para a nova (o que está por baixo).
uniform sampler2D ecra : hint_screen_texture, filter_linear;
uniform sampler2D antiga : filter_linear;
uniform int modo = 0; // 0 sonho, 1 rasgao, 2 folha, 3 mistura
uniform float t : hint_range(0.0, 1.0) = 0.0;
uniform vec3 cartao : source_color = vec3(0.76, 0.29, 0.21);

float acaso(float x) { return fract(sin(x * 91.7) * 4375.5); }
float ruido(float x) { float i = floor(x); return mix(acaso(i), acaso(i + 1.0), fract(x)); }

vec4 sonho(vec2 uv) {
	float forca = sin(t * PI);
	vec2 d = vec2(sin(uv.y * 24.0 + t * 26.0) * 0.045, cos(uv.x * 17.0 + t * 21.0) * 0.018) * forca;
	vec4 a = texture(antiga, uv + d);
	vec4 b = texture(ecra, uv + d);
	return mix(a, b, smoothstep(0.35, 0.65, t)) + vec4(vec3(0.28, 0.26, 0.2) * forca, 0.0);
}

vec4 rasgao(vec2 uv) {
	float s = t * t * 0.75;
	vec2 e = uv + vec2(s, -s * 0.12);
	vec2 d = uv - vec2(s, s * 0.12);
	float le = 0.5 + (0.5 - e.y) * 0.16 + (ruido(e.y * 34.0) - 0.5) * 0.05;
	float ld = 0.5 + (0.5 - d.y) * 0.16 + (ruido(d.y * 34.0) - 0.5) * 0.05;
	float papel = 0.012 + 0.012 * ruido(uv.y * 60.0);
	if (e.x < le) {
		return e.x > le - papel ? vec4(0.96, 0.94, 0.88, 1.0) : texture(antiga, e);
	}
	if (d.x > ld) {
		return d.x < ld + papel ? vec4(0.96, 0.94, 0.88, 1.0) : texture(antiga, d);
	}
	float sombra = min(smoothstep(0.0, 0.05, e.x - le), smoothstep(0.0, 0.05, ld - d.x));
	return texture(ecra, uv) * vec4(vec3(mix(0.55, 1.0, sombra)), 1.0);
}

vec4 folha(vec2 uv) {
	float dente = (ruido(uv.y * 26.0) - 0.5) * 0.02 + (uv.y - 0.5) * 0.12;
	float frente = mix(1.15, -1.45, t) + dente;
	float tras = frente + 1.3;
	if (uv.x > frente && uv.x < tras) {
		float grao = 0.95 + 0.1 * acaso(floor(uv.x * 420.0) + floor(uv.y * 240.0) * 37.0);
		float beira = min(uv.x - frente, tras - uv.x) < 0.008 ? 0.75 : 1.0;
		return vec4(cartao * grao * beira, 1.0);
	}
	if (uv.x <= frente) {
		return texture(antiga, uv) * vec4(vec3(mix(0.6, 1.0, smoothstep(0.0, 0.05, frente - uv.x))), 1.0);
	}
	return texture(ecra, uv);
}

void fragment() {
	vec4 c;
	if (modo == 0) { c = sonho(UV); }
	else if (modo == 1) { c = rasgao(UV); }
	else if (modo == 2) { c = folha(UV); }
	else { c = mix(texture(antiga, UV), texture(ecra, UV), t); }
	COLOR = vec4(c.rgb, 1.0);
}
