@tool
class_name Fumo
extends MeshInstance3D
## Um fio de fumo que sai de um ponto e sobe sempre a direito, mesmo que a peça rode.
## Escreve-se como qualquer peça, num boneco, num adereço ou num cenário:
## {"efeito": "fumo", "em": [x, y], "tamanho": [largura, altura], "forca": 0 a 1, "cor": "#rrggbb"}

const SHADER := preload("fumo.gdshader")

var _x := NAN
var _vento := 0.0


func preparar(d: Dictionary, cor: Color) -> void:
	var t: Array = d.get("tamanho", [90, 240])
	var q := QuadMesh.new()
	q.size = Vector2(t[0], t[1]) * Recorte.ESCALA
	q.center_offset = Vector3(0, q.size.y * 0.5, 0)
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("cor", cor)
	m.set_shader_parameter("forca", float(d.get("forca", 1.0)))
	m.set_shader_parameter("proporcao", q.size.y / q.size.x)
	material_override = m


func _process(delta: float) -> void:
	var pai := get_parent_node_3d()
	if pai == null or delta <= 0.0:
		return
	global_basis = Basis.from_scale(Vector3.ONE * pai.global_basis.y.length())
	# Quem anda deixa o fumo para trás.
	var x := global_position.x
	var alvo := 0.0 if is_nan(_x) else clampf((_x - x) / delta * 0.35, -0.8, 0.8)
	_x = x
	_vento = lerpf(_vento, alvo, 1.0 - exp(-4.0 * delta))
	(material_override as ShaderMaterial).set_shader_parameter("vento", _vento)
