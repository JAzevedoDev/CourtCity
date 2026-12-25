shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Uma imagem colada em cartolina. A cor multiplica a imagem: branco deixa-a como é.

uniform sampler2D imagem : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 tamanho = vec2(1.0);
uniform float grao = 0.05;
instance uniform vec4 cor : source_color = vec4(1.0);

varying vec3 local;

void vertex() {
	local = VERTEX;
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
	vec4 t = texture(imagem, vec2(local.x, -local.y) / tamanho + 0.5);
	if (t.a < 0.3) {
		discard;
	}
	float g = ruido((local.xy + 100.0) * 55.0) - 0.5;
	ALBEDO = t.rgb * cor.rgb * (1.0 + g * 2.0 * grao);
	ROUGHNESS = 1.0;
}
