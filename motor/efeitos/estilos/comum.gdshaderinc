// Funções partilhadas pelos estilos de ecrã do CourtCity.

float luz(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 saturar(vec3 c, float s) {
	return mix(vec3(luz(c)), c, s);
}

float acaso(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x),
			mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0, 1.0)), f.x), f.y);
}

float nuvem(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 17.0;
		a *= 0.5;
	}
	return v / 0.9375;
}

// Um dos quatro cantos à volta do ponto: cor média (rgb) e quanto ela varia (a).
vec4 canto(sampler2D t, vec2 uv, vec2 passo) {
	vec3 m = vec3(0.0);
	vec3 m2 = vec3(0.0);
	for (int i = 0; i < 25; i++) {
		vec3 c = textureLod(t, uv + vec2(float(i % 5), float(i / 5)) * passo, 0.0).rgb;
		m += c;
		m2 += c * c;
	}
	m /= 25.0;
	vec3 v = abs(m2 / 25.0 - m * m);
	return vec4(m, v.r + v.g + v.b);
}

// Pincelada (filtro de Kuwahara): alisa as superfícies e mantém os recortes.
vec3 pincel(sampler2D t, vec2 uv, vec2 passo) {
	vec4 a = canto(t, uv, passo * vec2(-1.0, -1.0));
	vec4 b = canto(t, uv, passo * vec2(1.0, -1.0));
	vec4 c = canto(t, uv, passo * vec2(-1.0, 1.0));
	vec4 d = canto(t, uv, passo);
	a = mix(a, b, step(b.a, a.a));
	c = mix(c, d, step(d.a, c.a));
	return mix(a, c, step(c.a, a.a)).rgb;
}

// Força do contorno, pela mudança de cor (Sobel sobre a imagem suavizada).
float contorno(sampler2D t, vec2 uv, vec2 e, float lod) {
	vec3 a = textureLod(t, uv + e * vec2(-1.0, -1.0), lod).rgb;
	vec3 b = textureLod(t, uv + e * vec2(0.0, -1.0), lod).rgb;
	vec3 c = textureLod(t, uv + e * vec2(1.0, -1.0), lod).rgb;
	vec3 d = textureLod(t, uv + e * vec2(-1.0, 0.0), lod).rgb;
	vec3 f = textureLod(t, uv + e * vec2(1.0, 0.0), lod).rgb;
	vec3 g = textureLod(t, uv + e * vec2(-1.0, 1.0), lod).rgb;
	vec3 h = textureLod(t, uv + e * vec2(0.0, 1.0), lod).rgb;
	vec3 i = textureLod(t, uv + e * vec2(1.0, 1.0), lod).rgb;
	vec3 gx = (c + 2.0 * f + i) - (a + 2.0 * d + g);
	vec3 gy = (g + 2.0 * h + i) - (a + 2.0 * b + c);
	return sqrt(dot(gx, gx) + dot(gy, gy));
}

// Desfoque redondo barato, em espiral.
vec3 desfocar(sampler2D t, vec2 uv, vec2 raio, float lod) {
	vec3 s = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		float a = float(i) * 2.39996;
		float r = sqrt((float(i) + 0.5) / 24.0);
		s += textureLod(t, uv + vec2(cos(a), sin(a)) * r * raio, lod).rgb;
	}
	return s / 24.0;
}

vec3 brilho(sampler2D t, vec2 uv, vec2 raio, float limiar) {
	vec3 s = vec3(0.0);
	for (int i = 0; i < 32; i++) {
		float a = float(i) * 2.39996;
		float r = sqrt((float(i) + 0.5) / 32.0);
		s += max(textureLod(t, uv + vec2(cos(a), sin(a)) * r * raio, 3.0).rgb - limiar, 0.0);
	}
	return s / 32.0 / (1.0 - limiar);
}
