shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Riscos de chuva numa folha em pé, ou salpicos numa folha deitada no chão ("chao").

uniform float forca = 0.0;
uniform float tamanho = 1.0;
uniform bool chao = false;
uniform vec4 cor : source_color = vec4(0.86, 0.93, 1.0, 1.0);

varying vec3 mundo;

float acaso(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float riscos(vec2 p, float t) {
	p.x += p.y * 0.16;
	p /= tamanho;
	float coluna = floor(p.x / 0.17);
	float veloc = 9.0 + 5.0 * acaso(vec2(coluna, 3.0));
	float y = p.y + t * veloc + acaso(vec2(coluna, 9.0)) * 40.0;
	float linha = floor(y / 1.7);
	vec2 q = vec2(fract(p.x / 0.17) - 0.5, fract(y / 1.7));
	if (acaso(vec2(coluna, linha)) > forca * 0.75) {
		return 0.0;
	}
	float desvio = (acaso(vec2(linha, coluna + 5.0)) - 0.5) * 0.6;
	float comprido = 0.16 + 0.2 * acaso(vec2(coluna + 2.0, linha));
	float ao_alto = step(0.1, q.y) * step(q.y, 0.1 + comprido);
	return ao_alto * (1.0 - smoothstep(0.055, 0.085, abs(q.x - desvio)));
}

float salpicos(vec2 p, float t) {
	vec2 casa = floor(p / 0.42);
	float n = acaso(casa);
	float ciclo = t * 2.4 + n * 7.0;
	float vez = floor(ciclo);
	if (acaso(casa + vez * 1.7) > forca * 0.8) {
		return 0.0;
	}
	vec2 c = (vec2(acaso(casa + vez), acaso(casa + vez + 4.0)) - 0.5) * 0.5;
	float r = length(fract(p / 0.42) - 0.5 - c);
	float raio = fract(ciclo) * 0.24;
	return (1.0 - smoothstep(0.02, 0.04, abs(r - raio))) * (1.0 - fract(ciclo));
}

void fragment() {
	float t = floor(TIME * 24.0) / 24.0;
	ALBEDO = cor.rgb;
	ALPHA = chao ? salpicos(mundo.xz, t) * 0.6 : riscos(mundo.xy, t) * 0.5;
}
