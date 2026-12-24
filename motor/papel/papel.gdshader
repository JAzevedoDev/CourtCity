shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Cartolina: cor lisa, manchas suaves e grão. Um só material para o jogo todo;
// a cor e a semente mudam por peça.

instance uniform vec4 cor : source_color = vec4(1.0);
instance uniform float semente = 0.0;
uniform float manchas = 0.10;
uniform float grao = 0.05;

varying vec3 local;

void vertex() {
	local = VERTEX + vec3(semente * 3.7, semente * 1.9, 0.0);
}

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

void fragment() {
	vec2 p = local.xy + local.zz * 0.7 + 100.0;
	float m = ruido(p * 2.2) * 0.55 + ruido(p * 5.0) * 0.30 + ruido(p * 11.0) * 0.15;
	float g = ruido(p * 55.0) * 0.6 + ruido(p * 110.0) * 0.4;
	ALBEDO = cor.rgb * (1.0 + (m - 0.5) * 2.0 * manchas + (g - 0.5) * 2.0 * grao);
	ROUGHNESS = 1.0;
}
