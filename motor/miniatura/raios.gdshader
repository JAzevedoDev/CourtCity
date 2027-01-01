shader_type canvas_item;
// Raios de luz a abrir de um ponto, mais fracos ao longe.

uniform vec2 centro = vec2(0.5);
uniform vec4 cor : source_color = vec4(1.0, 1.0, 1.0, 0.25);
uniform float quantos = 14.0;

void fragment() {
	vec2 p = (UV - centro) * vec2(16.0 / 9.0, 1.0);
	float raio = smoothstep(-0.15, 0.15, sin(atan(p.y, p.x) * quantos));
	COLOR = vec4(cor.rgb, cor.a * raio * (1.0 - smoothstep(0.1, 1.1, length(p))));
}
