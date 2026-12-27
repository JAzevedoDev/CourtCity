shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Flocos redondos que descem devagar e balançam, a 12 imagens por segundo, como os bonecos.

uniform float forca = 0.0;
uniform float tamanho = 1.0;
uniform vec4 cor : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec3 mundo;

float acaso(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float flocos(vec2 p, float t, float camada) {
	p /= tamanho;
	p.x += t * 0.35 + camada * 3.1;
	float coluna = floor(p.x / 0.62);
	float n = acaso(vec2(coluna, 3.0 + camada));
	float y = p.y + t * (0.75 + 0.5 * n) + n * 40.0;
	float linha = floor(y / 0.8);
	vec2 casa = vec2(coluna + camada * 17.0, linha);
	if (acaso(casa) > forca) {
		return 0.0;
	}
	vec2 q = vec2(fract(p.x / 0.62) * 0.62, fract(y / 0.8) * 0.8) - vec2(0.31, 0.4);
	q.x -= (acaso(casa + 5.0) - 0.5) * 0.26 + sin(t * 1.7 + n * 20.0) * 0.07;
	q.y -= (acaso(casa + 9.0) - 0.5) * 0.4;
	float raio = 0.026 + 0.03 * acaso(casa + 2.0);
	return 1.0 - smoothstep(raio * 0.8, raio, length(q));
}

void fragment() {
	float t = floor(TIME * 12.0) / 12.0;
	ALBEDO = cor.rgb;
	ALPHA = max(flocos(mundo.xy, t, 0.0), flocos(mundo.xy, t, 1.0)) * 0.92;
}
