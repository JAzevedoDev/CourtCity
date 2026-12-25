shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Dois fios que se enrolam e se desfazem ao subir. Os contornos são marcados, como papel
// de seda recortado, e o movimento vai a 12 imagens por segundo, como os bonecos.

uniform vec4 cor : source_color = vec4(0.93, 0.92, 0.9, 1.0);
uniform float forca = 1.0;
uniform float proporcao = 2.6;
uniform float vento = 0.0;

float acaso(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x),
			mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fio(vec2 p, float t, float lado) {
	float alto = p.y;
	float curva = (ruido(vec2(alto * 3.2 - t * 0.9, 7.0 + lado * 11.0)) - 0.5) * 0.75 * smoothstep(0.02, 0.6, alto);
	curva += sin(alto * 9.0 - t * 2.4 + lado * 2.6) * 0.09 * smoothstep(0.05, 0.5, alto);
	curva += vento * alto * alto * 0.6;
	float grossura = mix(0.022, 0.13, smoothstep(0.0, 0.9, alto));
	grossura *= 0.55 + 0.9 * ruido(vec2(alto * 5.0 - t * 1.3, 31.0 + lado * 5.0));
	return 1.0 - smoothstep(grossura * 0.72, grossura, abs(p.x - curva));
}

void fragment() {
	float t = floor(TIME * 12.0) / 12.0;
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float a = max(fio(p, t, 0.0), fio(p, t + 3.7, 1.0) * 0.6);
	float buracos = smoothstep(0.30, 0.46, ruido(vec2(p.x * 7.0, p.y * proporcao * 4.0 - t * 1.6)) + (1.0 - p.y) * 0.45);
	a *= mix(1.0, buracos, smoothstep(0.25, 0.7, p.y));
	a *= smoothstep(1.0, 0.45, p.y) * smoothstep(0.5, 0.42, abs(p.x));
	ALBEDO = cor.rgb;
	ALPHA = a * 0.72 * forca;
}
