shader_type canvas_item;
// Contorno e brilho à volta de uma figura com fundo transparente. As medidas são em pontos da caixa.

uniform vec2 medida = vec2(640.0);
uniform float contorno = 0.0;
uniform vec4 cor_contorno : source_color = vec4(1.0);
uniform float brilho = 0.0;
uniform vec4 cor_brilho : source_color = vec4(1.0, 0.8, 0.4, 0.6);

float a(sampler2D t, vec2 uv) {
	vec2 dentro = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return texture(t, uv).a * dentro.x * dentro.y;
}

void fragment() {
	vec4 f = texture(TEXTURE, UV);
	// O SubViewport dá a cor já multiplicada pela transparência.
	f.rgb /= max(f.a, 0.001);
	float borda = 0.0;
	float luz = 0.0;
	for (int i = 0; i < 48; i++) {
		float t = float(i) * TAU / 48.0;
		vec2 d = vec2(cos(t), sin(t)) / medida;
		borda = max(borda, max(a(TEXTURE, UV + d * contorno), a(TEXTURE, UV + d * contorno * 0.5)));
		for (int k = 1; k <= 10; k++) {
			luz += a(TEXTURE, UV + d * (contorno + brilho * float(k) / 10.0));
		}
	}
	luz = smoothstep(0.0, 0.85, luz / 480.0) * cor_brilho.a * step(0.01, brilho);
	vec4 c = vec4(cor_brilho.rgb, luz);
	c = mix(c, vec4(cor_contorno.rgb, 1.0), borda * cor_contorno.a * step(0.01, contorno));
	COLOR = vec4(mix(c.rgb, f.rgb, f.a), max(c.a, f.a));
}
